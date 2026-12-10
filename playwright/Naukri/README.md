# Naukri Playwright test

This folder contains one browser smoke test. Playwright starts Chromium, opens `https://login.naukri.com/nLogin/Login.php`, finds the login fields, enters credentials, clicks **Login**, checks that an authenticated page appears, clicks **Logout**, and checks that the login page returns.

Run locally:

```bash
cd playwright/Naukri
npm ci
npx playwright install chromium
NAUKRI_USERNAME="your-login" NAUKRI_PASSWORD="your-password" npm test
```

The test reads the two environment variables only at runtime. It does not store them in files or commit them.
