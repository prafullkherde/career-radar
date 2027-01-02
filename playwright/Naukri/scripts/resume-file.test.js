const fs = require("node:fs");
const os = require("node:os");
const path = require("node:path");
const { afterEach, test } = require("node:test");
const assert = require("node:assert/strict");
const { findResumeFile } = require("../tests/helpers/resume-file");

const temporaryDirectories = [];

function createDirectories() {
  const root = fs.mkdtempSync(path.join(os.tmpdir(), "naukri-resume-test-"));
  const resumeDirectory = path.join(root, "resume");
  const repositoryRoot = path.join(root, "repo");
  fs.mkdirSync(resumeDirectory);
  fs.mkdirSync(repositoryRoot);
  temporaryDirectories.push(root);
  return { root, resumeDirectory, repositoryRoot };
}

afterEach(() => {
  for (const directory of temporaryDirectories.splice(0)) {
    fs.rmSync(directory, { recursive: true, force: true });
  }
});

test("missing resume folder skips resume upload", () => {
  const { root, repositoryRoot } = createDirectories();

  assert.equal(
    findResumeFile(path.join(root, "missing"), repositoryRoot),
    null,
  );
});

test("finds one supported resume without reading its contents", () => {
  const { resumeDirectory, repositoryRoot } = createDirectories();
  const resumePath = path.join(resumeDirectory, "latest.PDF");
  fs.writeFileSync(resumePath, "synthetic resume content");
  fs.writeFileSync(path.join(resumeDirectory, ".DS_Store"), "ignored");

  assert.equal(
    findResumeFile(resumeDirectory, repositoryRoot),
    fs.realpathSync(resumePath),
  );
});

test("prefers Resume.pdf over all other supported files", () => {
  const { resumeDirectory, repositoryRoot } = createDirectories();
  const defaultPath = path.join(resumeDirectory, "Resume.pdf");
  fs.writeFileSync(defaultPath, "synthetic resume content");
  fs.writeFileSync(path.join(resumeDirectory, "resume-current.docx"), "");
  fs.writeFileSync(path.join(resumeDirectory, "archive.pdf"), "");

  assert.equal(
    findResumeFile(resumeDirectory, repositoryRoot),
    fs.realpathSync(defaultPath),
  );
});

test("matches the Resume.pdf default case-insensitively", () => {
  const { resumeDirectory, repositoryRoot } = createDirectories();
  const defaultPath = path.join(resumeDirectory, "resume.PDF");
  fs.writeFileSync(defaultPath, "synthetic resume content");
  fs.writeFileSync(path.join(resumeDirectory, "archive.docx"), "");

  assert.equal(
    findResumeFile(resumeDirectory, repositoryRoot),
    fs.realpathSync(defaultPath),
  );
});

test("prefers the sole resume-prefixed file when multiple resumes exist", () => {
  const { resumeDirectory, repositoryRoot } = createDirectories();
  const preferredPath = path.join(resumeDirectory, "resume-current.pdf");
  fs.writeFileSync(preferredPath, "synthetic resume content");
  fs.writeFileSync(path.join(resumeDirectory, "archive.docx"), "");

  assert.equal(
    findResumeFile(resumeDirectory, repositoryRoot),
    fs.realpathSync(preferredPath),
  );
});

test("rejects multiple supported resumes when no unique prefix matches", () => {
  const { resumeDirectory, repositoryRoot } = createDirectories();
  fs.writeFileSync(path.join(resumeDirectory, "one.pdf"), "");
  fs.writeFileSync(path.join(resumeDirectory, "two.docx"), "");

  assert.throws(
    () => findResumeFile(resumeDirectory, repositoryRoot),
    /ensure exactly one supported resume starts with resume-/,
  );
});

test("rejects multiple resume-prefixed files instead of guessing", () => {
  const { resumeDirectory, repositoryRoot } = createDirectories();
  fs.writeFileSync(path.join(resumeDirectory, "resume-current.pdf"), "");
  fs.writeFileSync(path.join(resumeDirectory, "resume-backup.docx"), "");

  assert.throws(
    () => findResumeFile(resumeDirectory, repositoryRoot),
    /ensure exactly one supported resume starts with resume-/,
  );
});

test("rejects a resume folder containing only unsupported files", () => {
  const { resumeDirectory, repositoryRoot } = createDirectories();
  fs.writeFileSync(path.join(resumeDirectory, "latest.rtf"), "");

  assert.throws(
    () => findResumeFile(resumeDirectory, repositoryRoot),
    /no supported/,
  );
});

test("rejects a resume stored inside the repository", () => {
  const { repositoryRoot } = createDirectories();
  const resumeDirectory = path.join(repositoryRoot, "resume");
  fs.mkdirSync(resumeDirectory);
  fs.writeFileSync(path.join(resumeDirectory, "latest.pdf"), "");

  assert.throws(
    () => findResumeFile(resumeDirectory, repositoryRoot),
    /outside the repository/,
  );
});
