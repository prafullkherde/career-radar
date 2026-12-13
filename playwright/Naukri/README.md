# Naukri Playwright test

This folder contains a browser smoke test. Playwright starts Chromium, opens `https://login.naukri.com/nLogin/Login.php` (or `BASE_URL`), finds the login fields, enters credentials, clicks **Login**, checks that an authenticated page appears, clicks **Logout**, and checks that the login page returns. CAPTCHA, OTP, and anti-bot challenges are reported as failures and are not bypassed.

Create a JSON credentials file outside the repository, then set `NAUKRI_CREDENTIALS_FILE` to its path. The file must contain non-empty string fields named `username` and `password`:

```bash
cd playwright/Naukri
npm ci
npx playwright install chromium
NAUKRI_CREDENTIALS_FILE="$HOME/path/to/naukri.credentials.json" npm test
```

The credentials file takes precedence over `NAUKRI_USERNAME` and `NAUKRI_PASSWORD`. The environment variables remain supported for compatibility. Do not put credentials in the repository, command-line arguments, workflow inputs, or GitHub Actions. Playwright tracing, screenshots, video, and HTML reports are disabled so test artifacts cannot capture the login form or credentials. HTTP failures are reported with status, method, and origin only; URL paths, query strings, and request error text are omitted.

Run the credential-loader checks without real credentials or a browser:

```bash
npm run test:credentials
```

For a visible local browser, add `HEADLESS=false` to the authenticated command. Without credentials, `npm test` skips the authenticated smoke test. The browser test uses a normal desktop viewport, Indian locale/timezone, and browser language; it does not persist session cookies or browser state.

The manually dispatched GitHub Actions workflow runs only credential-loader checks; it never receives credentials and does not attempt a live Naukri login. An authenticated run must be performed locally using your external credentials file. Naukri may deny access from some runner environments.
