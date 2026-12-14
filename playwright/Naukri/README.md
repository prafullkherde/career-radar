# Naukri Playwright test

This folder contains a browser smoke test. Playwright starts Chromium, opens `https://login.naukri.com/nLogin/Login.php` (or `BASE_URL`), finds the login fields, enters credentials, clicks **Login**, checks that an authenticated page appears, clicks **Logout**, and checks that the login page returns. CAPTCHA, OTP, and anti-bot challenges are reported as failures and are not bypassed.

Create a JSON credentials file outside the repository, then set `NAUKRI_CREDENTIALS_FILE` to its path. The file must contain non-empty string fields named `username` and `password`:

```bash
cd playwright/Naukri
npm ci
npx playwright install chromium
NAUKRI_CREDENTIALS_FILE="$HOME/path/to/naukri.credentials.json" npm test
```

The credentials file takes precedence over `NAUKRI_USERNAME` and `NAUKRI_PASSWORD`. The environment variables remain supported for compatibility. Keep the credentials file outside the repository.

Run the credential-loader checks without real credentials or a browser:

```bash
npm run test:credentials
```

## Run manually and schedule on macOS

The same executable runs the existing login → dashboard → logout test manually and from a per-user macOS LaunchAgent. The default credentials file is `$HOME/career-radar-secrets/naukri.credentials.json`; keep it outside the repository.

Run manually by double-clicking `run-naukri-smoke.command`, or from Terminal:

```bash
./run-naukri-smoke.command
```

The manual run opens a visible browser and pauses for you to complete CAPTCHA/OTP if Naukri asks. After verification, resume Playwright; it checks the dashboard and logs out.

Install the daily 8:00 AM schedule:

```bash
./run-naukri-smoke.command --install-schedule
```

The LaunchAgent runs at user login and 8:00 AM local Mac time. A second per-user agent listens for macOS wake notifications and starts the same test after each lid-open/system wake. If the Mac is asleep at 8:00 AM, macOS also delivers the missed calendar event after wake; a 60-second overlap guard prevents simultaneous calendar and wake notifications from opening duplicate browsers without suppressing later wakes. The scheduled run opens a visible browser; if Naukri requires CAPTCHA/OTP, complete it yourself and the test continues to dashboard/logout checks. Verification is not automated.

Every actual test attempt creates a private detailed log under `~/Library/Logs/career-radar-naukri-smoke/run-YYYYMMDD-*.log`, including its start time, trigger (`manual`, `launchd`, or `lid-wake`), result, duration, and count of retained runs. On each run or `--status` check, detailed logs older than seven days are removed. A separate plain-text `run-history.log` keeps one credential-free summary line per completed run indefinitely; it is not pruned. Read it with `cat ~/Library/Logs/career-radar-naukri-smoke/run-history.log`. `./run-naukri-smoke.command --status` reports the detailed log count for the last seven days, lifetime completed-run count, and whether both LaunchAgents are loaded. Wake detections are recorded in dated `wake-monitor-*.log` files; overlapping triggers are recorded in dated `scheduler-events-*.log` files. The scheduled outcomes also produce a macOS notification. The local runner disables Playwright trace, screenshot, video, and HTML report capture so account data is not retained in test artifacts. Log directories/files use owner-only permissions.

To test the triggers:

1. Reinstall/reload both agents with `./run-naukri-smoke.command --install-schedule`, then verify `--status` reports the schedule and lid-wake monitor loaded.
2. Test the login trigger by logging out of macOS and signing back in. The `launchd` per-run log will show the start time and outcome.
3. Test lid wake by putting the Mac to sleep (Apple menu → Sleep), waiting until it is asleep, then opening the lid. Check the dated `wake-monitor-*.log` for “System wake detected” and the corresponding `run-*.log` for `trigger=lid-wake`. If 8:00 AM was missed while asleep, the calendar event and wake listener may coincide; the overlap guard records a skip rather than starting a second browser.

`launchctl kickstart -k "gui/$(id -u)/com.career-radar.naukri-smoke"` can test the calendar/login LaunchAgent immediately; it starts the authenticated browser flow, so use it only when you can complete any CAPTCHA/OTP. The scheduled outcomes also produce a macOS notification.

Without credentials, `npm test` skips the authenticated smoke test. The browser test uses a normal desktop viewport, Indian locale/timezone, and browser language; it does not persist session cookies or browser state.

The GitHub Actions workflow uses repository secrets and runs the same login, dashboard, and logout test. It defaults to a headed Chromium session under Xvfb, which is closer to the local run:

```bash
gh workflow run naukri-playwright.yml --ref main \
  -f headless=false \
  -f runner=ubuntu-latest
```

Naukri can deny login requests from GitHub-hosted runner IPs even when the login page itself loads. If that happens, dispatch the workflow on a configured self-hosted runner by passing its runner label:

```bash
gh workflow run naukri-playwright.yml --ref main \
  -f headless=false \
  -f runner=self-hosted
```

The test reports this as a runner/network rejection rather than treating it as a Playwright navigation timeout.
