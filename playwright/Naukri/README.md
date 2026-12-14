# Naukri login/logout smoke test

## Quick start

The local runner uses an external credentials file (never put credentials in this repo):

```bash
./playwright/Naukri/run-naukri-smoke.command
```

Default credentials path: `~/career-radar-secrets/naukri.credentials.json`. Set `NAUKRI_CREDENTIALS_FILE` to override it. JSON shape:

```json
{"username":"your-email","password":"your-password"}
```

The visible browser checks **login → authenticated dashboard → logout**. If CAPTCHA/OTP appears, complete it yourself. The test does not bypass verification.

## Schedule and status

Install the Mac schedule once:

```bash
./playwright/Naukri/run-naukri-smoke.command --install-schedule
```

This installs two per-user LaunchAgents: an 8:00 AM and login trigger, plus a small wake listener for lid-open/system wake. A 60-second guard avoids duplicate runs when wake and the missed 8:00 AM trigger happen together. After installation, nothing needs to be started manually.

```bash
./playwright/Naukri/run-naukri-smoke.command --status
./playwright/Naukri/run-naukri-smoke.command --uninstall-schedule
```

`--status` shows whether both agents are loaded and how many detailed run logs are retained.

## Results and logs

The Playwright folder `playwright/Naukri/test-results/` contains:

| File | Meaning |
|---|---|
| `.last-run.json` | Playwright's own last-run status (`passed`/`failed` and failed tests). It does not record when or how the test ran. |
| `run-summary.json` | Latest local attempt: status, trigger (`manual`, `launchd`, or `lid-wake`), start/end time, duration, and exit code. |

`run-summary.json` is overwritten on every attempt. For the complete history, use the permanent `run-history.log` in `~/Library/Logs/career-radar-naukri-smoke/`:

```bash
cat ~/Library/Logs/career-radar-naukri-smoke/run-history.log
```

Detailed local logs are also in `~/Library/Logs/career-radar-naukri-smoke/`:

| File | Purpose | Retention |
|---|---|---|
| `run-history.log` | One readable line per completed attempt: time, trigger, pass/fail, duration. No credentials. | Permanent |
| `run-YYYYMMDD-*.log` | Detailed Playwright output for one attempt. | 7 days |
| `wake-monitor-YYYYMMDD.log` | Listener start and each macOS wake notification. | 7 days |
| `scheduler-events-YYYYMMDD.log` | Duplicate/overlap triggers that were skipped. | 7 days |

Logs are owner-only. The local runner disables Playwright reports, screenshots, traces, and video.

## What runs and how

- `tests/naukri-login.spec.js` performs the login, dashboard assertion, and logout check.
- `run-naukri-smoke.command` runs the test manually, installs/removes both LaunchAgents, records results, and prevents overlapping scheduled runs.
- `naukri-wake-monitor.swift` is compiled during schedule installation. It uses macOS `NSWorkspace.didWakeNotification` to detect wake, logs it, and asks the runner to start the same test. It is not a second login implementation.
- `playwright.config.js` keeps the standard CI config; `NAUKRI_LOCAL_RUN=true` disables local test artifacts.

## Verify the triggers

1. Run `--status`; both agents should say **loaded**.
2. To check lid wake, put the Mac to sleep, wait, then open the lid. Look for `System wake detected` in the dated wake-monitor log and a `trigger=lid-wake` line in `run-history.log`.
3. To check user login, log out of macOS and sign back in; the run history should show `trigger=launchd`.

The 8:00 AM event is automatic. A Mac asleep at that time runs the missed event after waking. A real sleep/lid-open cycle is the one hardware check that cannot be verified without putting this Mac to sleep.

## Credentials and CI

The external file takes precedence over `NAUKRI_USERNAME` / `NAUKRI_PASSWORD`; both legacy variables remain supported. Run credential-loader tests without credentials or a browser:

```bash
cd playwright/Naukri
npm run test:credentials
```

GitHub Actions uses repository secrets and runs the same test. Naukri may reject GitHub-hosted runner IPs; the workflow can also target a configured self-hosted runner.
