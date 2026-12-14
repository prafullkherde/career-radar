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

The LaunchAgent runs once when your user session starts and at 8:00 AM local Mac time. Duplicate triggers on the same calendar day are suppressed. If the Mac is asleep at 8:00 AM, macOS runs the missed calendar event when it wakes; a closed lid can still keep the Mac asleep, so the job cannot run until wake. The scheduled run opens a visible browser; if Naukri requires CAPTCHA/OTP, complete it yourself and the test continues to dashboard/logout checks. Verification is not automated.

Check or remove the schedule with `./run-naukri-smoke.command --status` or `./run-naukri-smoke.command --uninstall-schedule`. Scheduler logs are written under `~/Library/Logs/career-radar-naukri-smoke/`; scheduled outcomes also produce a macOS notification. The local runner disables Playwright trace, screenshot, video, and HTML report capture so account data is not retained in test artifacts.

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
