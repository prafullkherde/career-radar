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

test("rejects multiple supported resumes instead of guessing", () => {
  const { resumeDirectory, repositoryRoot } = createDirectories();
  fs.writeFileSync(path.join(resumeDirectory, "one.pdf"), "");
  fs.writeFileSync(path.join(resumeDirectory, "two.docx"), "");

  assert.throws(
    () => findResumeFile(resumeDirectory, repositoryRoot),
    /Keep exactly one regular/,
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
