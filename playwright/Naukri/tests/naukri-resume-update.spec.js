const path = require("node:path");
const { test, expect } = require("@playwright/test");
const { loadCredentials } = require("../credentials");
const { findResumeFile } = require("./helpers/resume-file");
const { loginToNaukri, logoutFromNaukri } = require("./helpers/naukri-session");

const profileHomeUrl = "https://www.naukri.com/mnjuser/homepage";
const credentials = loadCredentials();
const resumeDirectory =
  process.env.NAUKRI_RESUME_DIR ||
  path.join(require("node:os").homedir(), "career-radar-secrets", "naukri-resume");
let resumeFile;
let resumeFileError;

try {
  resumeFile = findResumeFile(resumeDirectory, path.resolve(__dirname, "../.."));
  if (
    process.env.NAUKRI_RESUME_FILE &&
    path.resolve(process.env.NAUKRI_RESUME_FILE) !== resumeFile
  ) {
    throw new Error(
      "The resume file changed after the runner selected it; rerun after the resume folder is stable.",
    );
  }
} catch (error) {
  resumeFileError = error;
}

test.skip(
  !credentials,
  "Set NAUKRI_CREDENTIALS_FILE or both NAUKRI_USERNAME and NAUKRI_PASSWORD to upload a Naukri resume.",
);
test.skip(
  !resumeFile && !resumeFileError,
  "No .pdf, .doc, or .docx resume found; the runner uses the login/logout smoke test instead.",
);

test("Uploads the supplied resume, then logs out", async ({ page }) => {
  if (resumeFileError) {
    throw resumeFileError;
  }
  if (process.env.NAUKRI_MANUAL_VERIFICATION === "true") {
    test.setTimeout(5 * 60 * 1000);
  }

  console.log("RESUME FLOW | login started");
  await loginToNaukri(page, credentials);
  console.log("RESUME FLOW | authenticated dashboard reached");

  try {
    await page.goto(profileHomeUrl);

    console.log("RESUME FLOW | opening View Profile");
    const viewProfile = page.getByText(/^View Profile$/i).first();
    await expect(viewProfile, "View Profile control should be visible").toBeVisible();
    await viewProfile.click();
    await page.waitForLoadState("domcontentloaded");

    console.log("RESUME FLOW | opening Update Resume popup");
    const updateResume = page.getByText(/^Update Resume$/i).first();
    await expect(
      updateResume,
      "Update Resume control should be visible in the profile",
    ).toBeVisible();
    const fileChooserPromise = page.waitForEvent("filechooser", {
      timeout: 10_000,
    });
    await updateResume.click();
    const fileChooser = await fileChooserPromise;
    try {
      await fileChooser.setFiles(resumeFile);
    } catch {
      throw new Error(
        "Could not attach the supplied resume file. Check that the file is readable; its path is not included in logs.",
      );
    }
    console.log(
      "RESUME FLOW | resume selected in file chooser; resume contents and post-upload profile state were not inspected",
    );
  } finally {
    console.log("RESUME FLOW | logout started");
    await logoutFromNaukri(page);
    console.log("RESUME FLOW | logout completed");
  }
});
