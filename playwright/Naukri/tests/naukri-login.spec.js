const { test } = require("@playwright/test");
const { loadCredentials } = require("../credentials");
const { loginToNaukri, logoutFromNaukri } = require("./helpers/naukri-session");

const credentials = loadCredentials();

test.skip(
  !credentials,
  "Set NAUKRI_CREDENTIALS_FILE or both NAUKRI_USERNAME and NAUKRI_PASSWORD to run the authenticated smoke test.",
);

test("Logs in, confirms the dashboard, and logs out", async ({ page }) => {
  if (process.env.NAUKRI_MANUAL_VERIFICATION === "true") {
    test.setTimeout(5 * 60 * 1000);
  }

  await loginToNaukri(page, credentials);
  await logoutFromNaukri(page);
});
