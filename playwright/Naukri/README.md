# Naukri local Playwright flow

## What runs

- Manual runs use a visible browser. One external resume selects **login → View Profile → Update Resume → choose file → logout**; with no resume, the runner only checks login/dashboard/logout.
- LaunchAgents run at user login, daily at 8:00 AM, and after system wake. Automatic runs wait up to 120 seconds for internet connectivity; a 60-second guard suppresses duplicate triggers.
- CAPTCHA/OTP is completed by you. The flow does not bypass verification.
- Upload automation ends after selecting the file and logging out; it does not inspect the profile afterward. You confirmed Naukri showed the updated date.
- GitHub Actions runs offline tests only. It receives no Naukri credentials, makes no login, and uploads no artifacts.

## Setup and run

Keep credentials outside the repo at `~/career-radar-secrets/naukri.credentials.json` (or set `NAUKRI_CREDENTIALS_FILE`). The resolved path, including symlinks, must remain outside the repository:

```json
{"username":"your-email","password":"your-password"}
```

Put `.pdf`, `.doc`, or `.docx` resumes in `~/career-radar-secrets/naukri-resume/`. Hidden files are ignored. `Resume.pdf` is the default and wins even when other supported files exist (case-insensitive). If it is absent, the runner selects the sole supported file prefixed with `resume-`; failing that, it accepts a sole supported file. Any remaining ambiguity fails rather than guessing. A missing or empty folder selects login/logout only; a folder containing only unsupported visible files fails with a clear error.

```bash
./playwright/Naukri/run-naukri-smoke.command
./playwright/Naukri/run-naukri-smoke.command --install-schedule
./playwright/Naukri/run-naukri-smoke.command --status
./playwright/Naukri/run-naukri-smoke.command --uninstall-schedule
```

## Logs: keep vs disposable

Output is local under `test-results/`, ignored by Git, and created with owner-only permissions.

| File | Keep? | Purpose |
|---|---|---|
| `run-history.log` | Yes | Append-only outcomes: timestamp, trigger, flow, result, duration. |
| `run-summary.json` | Yes | Machine-readable latest-run status and exit code; overwritten each run. |
| `run-*.log` | Yes, 7 days | Detailed browser/network steps and errors; pruned on a later run. |
| `scheduler-events-*.log`, `wake-monitor-*.log` | Yes, 7 days | Trigger skips and evidence that wake detection started the runner. |
| `standard-error.log`, `wake-monitor-stderr.log` | Diagnostic | LaunchAgent-level failures that may happen before a run log exists. |
| `standard-out.log`, `wake-monitor-stdout.log` | Optional | LaunchAgent stdout capture; not used as the run history and mostly duplicates summaries. |
| `playwright-output/.last-run.json` | Disposable | Playwright retry state, not needed to read outcomes. |
| `playwright-report/` | Not used | Current list reporter does not generate reports; any old report is stale. |

The runner disables screenshots, traces, video, and HTML reports. `run-history.log` is the durable human record; `--status` shows loaded agents and retained detailed-run count. Old stdout files and generated report files can be removed if you do not need those diagnostics.

## Code and offline checks

- `run-naukri-smoke.command` selects the flow, writes logs, and manages LaunchAgents.
- `naukri-wake-monitor.swift` detects macOS wake and starts the same runner.
- `credentials.js`, `tests/helpers/naukri-session.js`, and `tests/helpers/resume-file.js` are shared helpers used by the runner/specs.
- `tests/naukri-login.spec.js` and `tests/naukri-resume-update.spec.js` are the two local browser flows. Both use the same session helpers.
- `playwright.config.js` disables browser artifacts; package files define dependencies and offline test commands.

No source file is currently unused. Generated `.last-run.json` and old report output are not source code and are not needed for run history.

```bash
cd playwright/Naukri
npm run test:credentials
npm run test:resume-file
npm test -- --list
```
