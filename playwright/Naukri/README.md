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

For a visible local browser, run `HEADLESS=false NAUKRI_MANUAL_VERIFICATION=true NAUKRI_CREDENTIALS_FILE="$HOME/career-radar-secrets/naukri.credentials.json" npm test` from this folder. If Naukri presents CAPTCHA/OTP, complete it yourself in the browser and resume the Playwright test; it will then verify the dashboard and log out. Verification is never automated. Without credentials, `npm test` skips the authenticated smoke test. The browser test uses a normal desktop viewport, Indian locale/timezone, and browser language; it does not persist session cookies or browser state.

The GitHub Actions workflow uses repository secrets and runs the same login, dashboard, and logout test on a hosted runner. Dispatch it with `gh workflow run naukri-playwright.yml --ref main` or the **Run workflow** button. Naukri may deny access from some runner environments.
