# Naukri login/logout smoke test

## Quick start

The local runner uses an external credentials file (never put credentials in this repo):

```bash
./playwright/Naukri/run-naukri-smoke.command
```

Default credentials path: `~/career-radar-secrets/naukri.credentials.json`. Set `NAUKRI_CREDENTIALS_FILE` to override it, but the resolved file must remain outside the repository (including symlinks). JSON shape:

```json
{"username":"your-email","password":"your-password"}
```

The visible browser checks **login → authenticated dashboard → logout**. If CAPTCHA/OTP appears, complete it yourself. The test does not bypass verification.

GitHub Actions runs credential-free unit tests and Playwright test discovery only. It does not receive Naukri credentials, attempt a live login, or upload artifacts. Run authenticated login and resume-upload flows locally with your external credential and resume files.

## Optional resume upload

Put the latest resume in `~/career-radar-secrets/naukri-resume/`. The folder must contain exactly one `.pdf`, `.doc`, or `.docx` resume; hidden files are ignored. Keep it outside the repository.

When one supported file is present, the same runner uses a separate flow: **login → open profile → attach and submit the resume → logout**. If the folder is missing or empty, it runs the regular login/logout smoke test. Multiple supported files or unsupported non-hidden files fail clearly rather than guessing.

The run log records each flow step but never prints the resume filename or contents. Upload success means the browser submitted the upload action; the flow does not download the resume again or inspect/compare the resulting profile. Naukri's server-side persistence is therefore not independently verified.

## Schedule and status

Install the Mac schedule once:

```bash
./playwright/Naukri/run-naukri-smoke.command --install-schedule
```

This installs two per-user LaunchAgents: an 8:00 AM and login trigger, plus a small wake listener for lid-open/system wake. Automatic runs wait up to 120 seconds for general internet connectivity (Google's `generate_204` endpoint) before starting Playwright; if it is unavailable, the run is recorded as failed with a network-timeout reason. Playwright's browser then checks Naukri itself, avoiding false failures from `curl` and Naukri's HTTP/2 handling. Manual runs start immediately. A 60-second guard avoids duplicate runs when wake and the missed 8:00 AM trigger happen together. After installation, nothing needs to be started manually.

```bash
./playwright/Naukri/run-naukri-smoke.command --status
./playwright/Naukri/run-naukri-smoke.command --uninstall-schedule
```

`--status` shows whether both agents are loaded and how many detailed run logs are retained.

## Results and logs

All local run output is kept in `playwright/Naukri/test-results/`:

| File | Meaning |
|---|---|
| `run-history.log` | Permanent, append-only one-line history: timestamp, trigger, flow, result, and duration. |
| `run-summary.json` | Latest local attempt only: status, trigger, flow, start/end time, duration, and exit code. It is overwritten each run. |
| `run-YYYYMMDD-*.log` | Detailed output for each local run (7 days). |
| `scheduler-events-*.log`, `wake-monitor-*.log` | Scheduler skips and macOS wake-listener events. |
| `playwright-output/` | Playwright's disposable output directory, including `.last-run.json` and any test artifacts. It is separate so Playwright can clear it without deleting the permanent logs. |

`run-history.log` is the permanent record; `run-summary.json` is a convenient machine-readable view of only the latest attempt. Playwright's `.last-run.json` is internal runner state used by Playwright features such as rerunning failed tests; it is not the run history.

```bash
cat playwright/Naukri/test-results/run-history.log
```

All these files are local and ignored by Git. Run logs are owner-only; the local runner disables Playwright reports, screenshots, traces, and video.

## What runs and how

- `tests/naukri-login.spec.js` performs the login, dashboard assertion, and logout check.
- `tests/naukri-resume-update.spec.js` performs the optional supplied-file upload between login and logout; `tests/helpers/resume-file.js` selects one external resume without reading its contents.
- `run-naukri-smoke.command` runs the test manually, installs/removes both LaunchAgents, records results, and prevents overlapping scheduled runs.
- `naukri-wake-monitor.swift` is compiled during schedule installation. It uses macOS `NSWorkspace.didWakeNotification` to detect wake, logs it, and asks the runner to start the same test. It is not a second login implementation.
- `playwright.config.js` always uses the list reporter and disables traces, screenshots, videos, and HTML reports so credentials and profile data cannot be captured in Playwright artifacts.

## Verify the triggers

1. Run `--status`; both agents should say **loaded**.
2. To check lid wake, put the Mac to sleep, wait, then open the lid. Look for `System wake detected` in `wake-monitor-*.log` and a `trigger=lid-wake` line in `run-history.log`.
3. To check user login, log out of macOS and sign back in; the run history should show `trigger=launchd`.

The 8:00 AM event is automatic. A Mac asleep at that time runs the missed event after waking. A real sleep/lid-open cycle is the one hardware check that cannot be verified without putting this Mac to sleep.

## Credentials and CI

The external file takes precedence over `NAUKRI_USERNAME` / `NAUKRI_PASSWORD`; both legacy variables remain supported. Run credential-loader tests without credentials or a browser:

```bash
cd playwright/Naukri
npm run test:credentials
```

GitHub Actions uses repository secrets and runs the same test. Naukri may reject GitHub-hosted runner IPs; the workflow can also target a configured self-hosted runner.
