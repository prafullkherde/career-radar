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
  if (process.env.NAUKRI_MANUAL_VERIFICATION === "true") {
    test.setTimeout(5 * 60 * 1000);
  }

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

  let loginResponseStatus;
  let loginRequestFailure;
  let resolveLoginNetworkOutcome;
  const loginNetworkOutcome = new Promise((resolve) => {
    resolveLoginNetworkOutcome = resolve;
  });
  page.on("response", (response) => {
    if (response.url().includes("/central-login-services/v1/login")) {
      loginResponseStatus = response.status();
      resolveLoginNetworkOutcome();
    }
  });
  page.on("requestfailed", (request) => {
    if (request.url().includes("/central-login-services/v1/login")) {
      loginRequestFailure = request.failure()?.errorText || "unknown error";
      resolveLoginNetworkOutcome();
    }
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
    .locator("form")
    .filter({ has: passwordField })
    .getByRole("button", { name: /^Login$/i });
  await expect(loginButton, "Login control should be present").toBeVisible();
  await loginButton.click();
  await Promise.race([loginNetworkOutcome, page.waitForTimeout(20_000)]);
  await page.waitForLoadState("domcontentloaded");

  if (loginResponseStatus >= 400 || loginRequestFailure) {
    const runnerMessage =
      process.env.GITHUB_ACTIONS === "true"
        ? "Use a self-hosted runner with an IP Naukri permits."
        : "Check the local browser and network before retrying.";
    throw new Error(
      `Naukri login request failed${
        loginResponseStatus ? ` with HTTP ${loginResponseStatus}` : ""
      }${
        loginRequestFailure ? ` (${loginRequestFailure})` : ""
      }. ${runnerMessage}`,
    );
  }

  const verificationPromptPattern =
    /captcha|one[- ]time password|enter (?:the )?otp|otp (?:sent|verification|code)|unusual activity|verify you are human/i;
  let pageText = await page.locator("body").innerText();
  let verificationPrompt = verificationPromptPattern.test(pageText);
  if (verificationPrompt) {
    if (process.env.NAUKRI_MANUAL_VERIFICATION === "true") {
      console.log(
        "Complete Naukri's verification in the browser; the test will continue after login.",
      );
      await page.waitForURL(
        (url) => !/nlogin|login/i.test(url.pathname),
        { timeout: 4 * 60 * 1000 },
      );
      pageText = await page.locator("body").innerText();
      verificationPrompt = verificationPromptPattern.test(pageText);
    }

    if (!verificationPrompt) {
      await page.waitForLoadState("domcontentloaded").catch(() => {});
    }
  }
  if (verificationPrompt) {
    throw new Error(
      "Naukri returned CAPTCHA, OTP, or anti-bot verification during login.",
    );
  }

  await expect(page).not.toHaveURL(/nlogin|login/i);
  await expect(
    page.locator("body"),
    "Dashboard/authenticated state should be visible after login",
  ).toContainText(/logout|my naukri|profile/i);

  const visibleControls = page.locator(
    'a:visible, button:visible, [role="button"]:visible, [role="menuitem"]:visible',
  );
  let logoutControl = visibleControls
    .filter({ hasText: /logout/i })
    .first();
  if (!(await logoutControl.count())) {
    const profileMenu = page.getByRole("button", { name: /profile/i }).first();
    if (await profileMenu.count()) {
      await profileMenu.click();
    }
    logoutControl = visibleControls.filter({ hasText: /logout/i }).first();
  }
  await expect(logoutControl, "Logout control should be present").toBeVisible();
  await logoutControl.click();
  await page.waitForLoadState("domcontentloaded");

  const loginControl = page
    .locator("a:visible, button:visible")
    .filter({ hasText: /^Login$/i })
    .first();
  await expect(
    loginControl,
    "Login control should be visible after logout",
  ).toBeVisible();
});
