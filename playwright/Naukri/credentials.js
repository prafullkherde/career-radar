const fs = require("node:fs");
const path = require("node:path");

function loadCredentials(
  env = process.env,
  readFile = fs.readFileSync,
  resolvePath = fs.realpathSync,
) {
  if (env.NAUKRI_CREDENTIALS_FILE !== undefined) {
    const credentialsFile = env.NAUKRI_CREDENTIALS_FILE;
    if (!credentialsFile.trim()) {
      throw new Error("NAUKRI_CREDENTIALS_FILE must be a non-empty file path.");
    }

    let resolvedCredentialsFile;
    try {
      resolvedCredentialsFile = resolvePath(credentialsFile);
    } catch {
      throw new Error(
        "Unable to read NAUKRI_CREDENTIALS_FILE; check that the file exists and is readable.",
      );
    }

    const repositoryRoot = path.resolve(__dirname, "../..");
    const relativePath = path.relative(repositoryRoot, resolvedCredentialsFile);
    if (
      relativePath === "" ||
      (!relativePath.startsWith(`..${path.sep}`) &&
        relativePath !== ".." &&
        !path.isAbsolute(relativePath))
    ) {
      throw new Error(
        "NAUKRI_CREDENTIALS_FILE must point to a file outside the repository.",
      );
    }

    let contents;
    try {
      contents = readFile(resolvedCredentialsFile, "utf8");
    } catch {
      throw new Error(
        "Unable to read NAUKRI_CREDENTIALS_FILE; check that the file exists and is readable.",
      );
    }

    let credentials;
    try {
      credentials = JSON.parse(contents);
    } catch {
      throw new Error("NAUKRI_CREDENTIALS_FILE must contain valid JSON.");
    }

    if (
      credentials === null ||
      typeof credentials !== "object" ||
      Array.isArray(credentials) ||
      typeof credentials.username !== "string" ||
      !credentials.username.trim() ||
      typeof credentials.password !== "string" ||
      !credentials.password.trim()
    ) {
      throw new Error(
        'NAUKRI_CREDENTIALS_FILE must contain non-empty string fields "username" and "password".',
      );
    }

    return {
      username: credentials.username,
      password: credentials.password,
    };
  }

  const username = env.NAUKRI_USERNAME;
  const password = env.NAUKRI_PASSWORD;
  if (!username && !password) {
    return null;
  }
  if (!username?.trim() || !password?.trim()) {
    throw new Error(
      "Set both NAUKRI_USERNAME and NAUKRI_PASSWORD, or use NAUKRI_CREDENTIALS_FILE.",
    );
  }

  return { username, password };
}

module.exports = { loadCredentials };
