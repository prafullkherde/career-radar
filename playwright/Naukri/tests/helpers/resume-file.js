const fs = require("node:fs");
const path = require("node:path");

const supportedExtensions = new Set([".pdf", ".doc", ".docx"]);

function findResumeFile(resumeDirectory, repositoryRoot) {
  let entries;
  try {
    entries = fs.readdirSync(resumeDirectory, { withFileTypes: true });
  } catch (error) {
    if (error.code === "ENOENT") {
      return null;
    }
    throw new Error(
      "The Naukri resume folder exists but could not be read.",
    );
  }

  const candidates = entries.filter(
    (entry) =>
      !entry.name.startsWith(".") &&
      supportedExtensions.has(path.extname(entry.name).toLowerCase()),
  );
  if (candidates.length === 0) {
    if (entries.some((entry) => !entry.name.startsWith("."))) {
      throw new Error(
        "The Naukri resume folder has no supported .pdf, .doc, or .docx file.",
      );
    }
    return null;
  }
  if (candidates.length > 1 || !candidates[0].isFile()) {
    throw new Error(
      "Keep exactly one regular .pdf, .doc, or .docx resume file in the Naukri resume folder.",
    );
  }

  const resumePath = fs.realpathSync(
    path.join(resumeDirectory, candidates[0].name),
  );
  const relativePath = path.relative(
    fs.realpathSync(repositoryRoot),
    resumePath,
  );
  if (
    relativePath === "" ||
    (!relativePath.startsWith(`..${path.sep}`) && relativePath !== "..")
  ) {
    throw new Error(
      "The Naukri resume file must be stored outside the repository.",
    );
  }

  return resumePath;
}

module.exports = { findResumeFile };
