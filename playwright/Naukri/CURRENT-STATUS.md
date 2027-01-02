# Naukri runner: current status

**Updated:** 2027-01-02 08:53 (local Mac, Asia/Kolkata)

**Audience:** human operator and future coding agents. This is a dated operational snapshot; inspect the live `test-results/` before acting.

## Current state

- PR [#16](https://github.com/prafullkherde/career-radar/pull/16) merged into `main` on 2026-12-14.
- Both macOS LaunchAgents are currently loaded: daily/login runner and wake monitor.
- Credential file is present and readable; its contents have not been opened or logged.
- **Selection fix and live browser flow succeeded locally.** The watched folder has two supported PDFs; the selector now prioritizes `Resume.pdf` over all other supported files.
- At 08:53, the manual run passed with `flow=resume-upload`, duration 11 seconds. It logged in, opened View Profile → Update Resume, selected the chosen file in Naukri's native file chooser, and logged out. The Playwright flow does not verify the post-upload profile date, so check Naukri separately to confirm server-side persistence.
- Earlier manual, wake, and scheduled failures were due to ambiguous selection before login; those history records are retained and were not overwritten.

External setup instructions are beside the credential file in `~/career-radar-secrets/NAUKRI-CREDENTIALS-AND-RESUME.md`. Never add the credentials or resume to this repository.

## What the history shows

`run-history.log` has 75 recorded attempts. Resume upload flows passed repeatedly before the folder-selection failures began: 22 lid-wake uploads and 8 LaunchAgent uploads passed; later there were 9 lid-wake and 2 LaunchAgent browser-flow failures. Starting on 2026-12-24, selection failures were logged instead of browser tests; there are 12 earlier selection failures: 5 wake-triggered, 6 LaunchAgent, and 1 manual. The latest 08:53 manual resume-upload flow passed.

Most recent successful upload entries before these failures include lid wake on 2026-12-21 and scheduled login on 2026-12-22. Earlier, 2026-12-15 lid-wake passed and the owner confirmed Naukri showed the upload date. Automated tests intentionally do not inspect the post-upload profile; the pass means the browser completed the configured flow and logout.

The 08:00 and 08:33 failures were not network, credential, CAPTCHA, or Naukri selector failures: selection exited before the network preflight or Playwright started. The currently loaded schedule was not the blocker.

## Active behavior and code

1. `run-naukri-smoke.command` determines the trigger and flow, selects the default external resume (now `Resume.pdf` when present), waits for general internet on scheduled/wake runs, runs Playwright, and records the result.
2. With one resume, `naukri-resume-update.spec.js` logs in, opens Naukri homepage → View Profile → Update Resume, selects the resume through the native file chooser, and logs out. It does not inspect profile state afterward.
3. With no resume, `naukri-login.spec.js` performs login → dashboard → logout.
4. `naukri-wake-monitor.swift` listens for macOS wake and delegates to the same runner. LaunchAgents also cover user login and 8:00 AM.
5. GitHub Actions only runs credential-free unit/discovery checks; it receives no Naukri credentials and does not log in or upload artifacts.

Shared implementation: `credentials.js`, `tests/helpers/naukri-session.js`, `tests/helpers/resume-file.js`. Configuration and offline tests: `playwright.config.js`, `scripts/credentials.test.js`, and `scripts/resume-file.test.js`. No repository source file is identified as unused.

## Logs: what to keep

All local run output is in ignored `test-results/`.

| File | Why |
|---|---|
| `run-history.log` | Permanent, compact record of trigger, flow, result, and duration. Keep this. |
| `run-summary.json` | Latest machine-readable result only. Useful for monitoring; overwritten each run. |
| `run-*.log` | Detailed failure/network/login diagnostics; pruned after about 7 days on a subsequent run. Keep recent files while diagnosing. |
| `scheduler-events-*.log`, `wake-monitor-*.log` | Prove trigger detection, skipped duplicates, and wake-to-run handoff; pruned with detailed logs. |
| `standard-error.log`, `wake-monitor-stderr.log` | Useful when a LaunchAgent fails before it can create a per-run log. |
| `standard-out.log`, `wake-monitor-stdout.log` | Mostly duplicate summaries; optional unless debugging launch behavior. |
| `playwright-output/.last-run.json` | Playwright retry metadata, not the durable run history. Safe to discard. |
| `playwright-output/**/error-context.md` | Playwright may generate this after a test assertion failure; it can include locator/error context. Not needed for history; remove old files when no longer debugging. |
| `playwright-report/` | Stale output; current list reporter does not create HTML reports. Not needed. |

Current Playwright config disables screenshots, traces, video, and HTML reports. Playwright can still generate `error-context.md` when a test assertion fails; inspect locally and remove it when finished. Do not attach logs or artifacts containing profile information to issues or PRs.

## Verify a manual upload

```bash
./playwright/Naukri/run-naukri-smoke.command --status
./playwright/Naukri/run-naukri-smoke.command
tail -n 5 playwright/Naukri/test-results/run-history.log
cat playwright/Naukri/test-results/run-summary.json
```

The latest manual result is `trigger=manual`, `flow=resume-upload`, `result=passed`. Check the Naukri site separately for the displayed update date; Playwright does not assert server-side persistence.
