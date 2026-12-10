# Naukri Playwright test

This folder contains one browser smoke test. Playwright starts Chromium, opens `https://login.naukri.com/nLogin/Login.php`, finds the login fields, enters credentials, clicks **Login**, checks that an authenticated page appears, clicks **Logout**, and checks that the login page returns.

Run locally:

```bash
cd playwright/Naukri
npm ci
npx playwright install chromium
NAUKRI_USERNAME="your-login" NAUKRI_PASSWORD="your-password" npm test
```

For a visible local browser:

```bash
HEADLESS=false NAUKRI_USERNAME="your-login" NAUKRI_PASSWORD="your-password" npm test
```

The test reads the credentials only at runtime. It uses a normal desktop viewport, Indian locale/timezone, and browser language. It also records HTTP errors and failed requests in the Playwright report. It does not store credentials, session cookies, or browser state.

The GitHub Action caches `~/.cache/ms-playwright`, so later runs reuse the Chromium download when the lockfile is unchanged. The first run downloads the browser; cache-hit runs install only Linux browser libraries.

GitHub Actions do not run automatically from VS Code. For a local run, clone the repository, run the commands above, and provide the environment variables. To start the GitHub-hosted workflow from a terminal, use `gh workflow run naukri-playwright.yml --ref main`; or use the **Run workflow** button in the repository's **Actions** tab. A local VS Code run uses your local network; GitHub Actions uses a GitHub-hosted runner and may be denied by Naukri's edge protection.
