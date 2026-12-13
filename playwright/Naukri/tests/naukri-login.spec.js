const { test, expect } = require("@playwright/test");
const { loadCredentials } = require("../credentials");

const credentials = loadCredentials();
const loginUrl =
  process.env.BASE_URL || "https://login.naukri.com/nLogin/Login.php";

test.skip(
  !credentials,
  "Set NAUKRI_CREDENTIALS_FILE or both NAUKRI_USERNAME and NAUKRI_PASSWORD to run the authenticated smoke test.",
);

test("Starts browser and executes test: Website Login Page", async ({
  page,
}) => {
  page.on("response", (response) => {
    if (response.status() >= 400) {
      console.log(
        `HTTP ${response.status()} ${response.request().method()} ${response.url()}`,
      );
    }
  });
  page.on("requestfailed", (request) => {
    console.log(
      `REQUEST FAILED ${request.method()} ${request.url()} :: ${request.failure()?.errorText || "unknown error"}`,
    );
  });

  await page.goto(loginUrl);

  const pageTextBeforeLogin = await page.locator("body").innerText();
  if (/access denied|permission to access|errors\.edgesuite/i.test(pageTextBeforeLogin)) {
    throw new Error(
      `Naukri denied access to the login page. Runner environment: ${
        process.env.GITHUB_ACTIONS === "true"
          ? "GitHub Actions hosted runner"
          : "local/other runner"
      }.`,
    );
  }

  const usernameField = page
    .locator(
      'input[type="text"]:visible, input[type="email"]:visible, input[placeholder*="Email" i]:visible, input[placeholder*="Mobile" i]:visible, input[placeholder*="Username" i]:visible',
    )
    .first();
  const passwordField = page.locator('input[type="password"]:visible').first();

  await expect(usernameField, "Username/email field should be present").toBeVisible();
  await expect(passwordField, "Password field should be present").toBeVisible();

  await usernameField.fill(credentials.username);
  await passwordField.fill(credentials.password);

  const loginButton = page
    .getByRole("button", { name: /^Login$/i })
    .or(page.getByText("Login", { exact: true }))
    .first();
  await expect(loginButton, "Login control should be present").toBeVisible();
  await loginButton.click();
  await page.waitForLoadState("domcontentloaded");

  const pageText = await page.locator("body").innerText();
  if (
    /captcha|one[- ]time password|otp|unusual activity|verify you are human/i.test(
      pageText,
    )
  ) {
    throw new Error(
      "Naukri returned CAPTCHA, OTP, or anti-bot verification during login.",
    );
  }

  await expect(page).not.toHaveURL(/nlogin|login/i);
  await expect(
    page.getByText(/logout|my naukri|profile/i).first(),
    "Dashboard/authenticated state should be visible after login",
  ).toBeVisible();

  const logoutControl = page
    .getByRole("button", { name: /logout/i })
    .or(page.getByText("Logout", { exact: true }))
    .first();
  await expect(logoutControl, "Logout control should be present").toBeVisible();
  await logoutControl.click();
  await page.waitForLoadState("domcontentloaded");

  await expect(page).toHaveURL(/login|nlogin/i);
  await expect(
    page.getByText("Login", { exact: true }).first(),
    "Login control should be visible after logout",
  ).toBeVisible();
});
