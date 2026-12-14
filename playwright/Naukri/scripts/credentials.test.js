const assert = require("node:assert/strict");
const path = require("node:path");
const test = require("node:test");
const { loadCredentials } = require("../credentials");

const externalCredentialsPath = "/private/naukri.credentials.json";
const resolveExternalPath = () => externalCredentialsPath;

test("credential file takes precedence over environment credentials", () => {
  const result = loadCredentials(
    {
      NAUKRI_CREDENTIALS_FILE: "/private/naukri.json",
      NAUKRI_USERNAME: "legacy-user",
      NAUKRI_PASSWORD: "legacy-password",
    },
    () => '{"username":"file-user","password":"file-password"}',
    resolveExternalPath,
  );

  assert.deepEqual(result, {
    username: "file-user",
    password: "file-password",
  });
});

test("legacy environment credentials remain supported", () => {
  assert.deepEqual(
    loadCredentials({
      NAUKRI_USERNAME: "legacy-user",
      NAUKRI_PASSWORD: "legacy-password",
    }),
    { username: "legacy-user", password: "legacy-password" },
  );
});

test("missing credentials return null for an unauthenticated smoke-test run", () => {
  assert.equal(loadCredentials({}), null);
});

test("partial legacy credentials fail without exposing their values", () => {
  assert.throws(
    () =>
      loadCredentials({
        NAUKRI_USERNAME: "private-user",
        NAUKRI_PASSWORD: "",
      }),
    (error) =>
      error.message.includes("Set both NAUKRI_USERNAME") &&
      !error.message.includes("private-user"),
  );
});

test("unreadable credential files fail without exposing path or read error", () => {
  assert.throws(
    () =>
      loadCredentials(
        { NAUKRI_CREDENTIALS_FILE: "/private/naukri.json" },
        () => {
          throw new Error("private-password");
        },
        resolveExternalPath,
      ),
    (error) =>
      error.message.includes("Unable to read NAUKRI_CREDENTIALS_FILE") &&
      !error.message.includes("/private/naukri.json") &&
      !error.message.includes("private-password"),
  );
});

test("invalid JSON fails without echoing file contents", () => {
  assert.throws(
    () =>
      loadCredentials(
        { NAUKRI_CREDENTIALS_FILE: "/private/naukri.json" },
        () => '{"password":"private-password"',
        resolveExternalPath,
      ),
    (error) =>
      error.message.includes("must contain valid JSON") &&
      !error.message.includes("private-password"),
  );
});

test("credential files require non-empty string username and password fields", () => {
  for (const contents of [
    "[]",
    '{"username":"user"}',
    '{"username":" ","password":"password"}',
    '{"username":4,"password":"password"}',
  ]) {
    assert.throws(
      () =>
        loadCredentials(
          { NAUKRI_CREDENTIALS_FILE: "/private/naukri.json" },
          () => contents,
          resolveExternalPath,
        ),
      /non-empty string fields/,
    );
  }
});

test("credential files inside the repository are rejected before reading", () => {
  const repositoryCredentialsPath = path.join(__dirname, "..", "local.json");

  assert.throws(
    () =>
      loadCredentials(
        { NAUKRI_CREDENTIALS_FILE: repositoryCredentialsPath },
        () => {
          throw new Error("Credentials should not be read");
        },
        () => path.resolve(repositoryCredentialsPath),
      ),
    /must point to a file outside the repository/,
  );
});
