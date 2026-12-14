const { defineConfig } = require("@playwright/test");

const localRunner = process.env.NAUKRI_LOCAL_RUN === "true";

module.exports = defineConfig({
  testDir: "./tests",
  timeout: 45_000,
  expect: {
    timeout: 10_000,
  },
  fullyParallel: false,
  forbidOnly: !!process.env.CI,
  retries: process.env.CI ? 1 : 0,
  workers: 1,
  outputDir: "test-results/playwright-output",
  reporter: localRunner
    ? "list"
    : [
        ["list"],
        ["html", { outputFolder: "playwright-report", open: "never" }],
      ],
  use: {
    baseURL:
      process.env.BASE_URL || "https://login.naukri.com/nLogin/Login.php",
    headless: process.env.HEADLESS !== "false",
    locale: "en-IN",
    timezoneId: "Asia/Kolkata",
    viewport: { width: 1366, height: 768 },
    colorScheme: "light",
    extraHTTPHeaders: {
      "Accept-Language": "en-IN,en;q=0.9",
    },
    trace: localRunner ? "off" : "retain-on-failure",
    screenshot: localRunner ? "off" : "only-on-failure",
    video: localRunner ? "off" : "retain-on-failure",
  },
});
