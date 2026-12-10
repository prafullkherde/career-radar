# Career Radar

**Personal job discovery, resume-fit scoring, and career-market intelligence.** This private project is intended to find relevant senior technology roles, especially roles requiring 15+ years of experience, using employer career sites and permitted job sources; score them against your profile; and send a daily email with evidence and application links.

## Quick start

```bash
python3 -m venv .venv
. .venv/bin/activate
pip install -r requirements.txt
python career_radar.py --serve
```

Open `http://127.0.0.1:8000`. Use `/api/run?query=Solution+Architect&location=India` for a JSON run or `/api/status` to read the latest result.

The scheduled workflow is **LinkedIn Job Posting Search**. It runs the public LinkedIn connector with default values (`Solution Architect`, `India`) and stores exactly one timestamped JSON file per run under `linkedin-search-results/`. If LinkedIn is unavailable or returns no parseable public postings, the file contains no jobs and reports the blocker; it never fabricates a live-looking result. A sample record is available only through the explicit `--include-sample` CLI option for tests or demos.

Naukri is not scheduled by the Python runner. An opt-in Playwright login smoke test is available under `playwright/Naukri/`; it runs through a manually dispatched GitHub Action, validates the dashboard state, and verifies logout. It does not upload resumes or persist session data.

Set `CAREER_RADAR_RESUME=/absolute/path/to/resume.pdf` to show that a local resume is available. The app does not upload or modify that file.

## What the LinkedIn flow does

1. `career_radar.py` remains the scheduler/orchestrator, not a LinkedIn-specific script.
2. `connectors/linkedin.py` builds LinkedIn's public Jobs search URL from the configured query and location.
3. The dashboard opens that URL for the user to review results in their own LinkedIn session.
4. The current version does **not** enumerate every LinkedIn result, use a logged-in browser, scrape pages, or import account data. LinkedIn does not expose an open job-seeker search API, and its public search page is not an authorized complete dataset.
5. A future supported implementation can import only job-alert emails that the user explicitly enables and authorizes through least-scope mailbox OAuth. It then extracts original job links, de-duplicates, scores, and reports them without logging in to LinkedIn.

## Naukri alternatives

A private/personal deployment does not make a site's private endpoints or authenticated browser actions authorized. The practical alternatives are:

1. Ask Naukri support for a documented candidate resume-update API or partner permission. Implement it only after approval, with OAuth or another documented credential flow and explicit confirmation before each upload.
2. Use Naukri's job-alert emails as input. Mailbox OAuth imports only user-approved messages; Naukri account data and resume writes are not accessed.
3. Provide a scheduled reminder and direct Naukri profile link. The user opens Naukri, reviews the intended resume, uploads it, and logs out manually.

The Playwright smoke test uses only the supplied credentials, does not bypass CAPTCHA or OTP checks, and never writes credentials, session cookies, or resume files to the repository. The local resume remains outside Git and is never uploaded by the current version.

## Basic Playwright usage

Playwright is a browser-testing tool. The test file describes browser actions in order: open a page, locate an element, fill or click it, and assert the expected result. The Naukri test is in `playwright/Naukri/tests/naukri-login.spec.js`; its configuration and Node dependency files are in the same Naukri folder.

To run it locally, first install Node.js, then:

```bash
cd playwright/Naukri
npm ci
npx playwright install chromium
BASE_URL="https://login.naukri.com/nLogin/Login.php" \
  NAUKRI_USERNAME="your-login" NAUKRI_PASSWORD="your-password" npm test
```

The GitHub Action sets these values from repository secrets. In GitHub, open **Settings → Secrets and variables → Actions → New repository secret**, create `NAUKRI_USERNAME` with the Naukri login value and `NAUKRI_PASSWORD` with the Naukri password. The workflow checks that both exist before starting the browser; it does not create a Naukri account or obtain credentials from the login page.

The workflow also caches Playwright's Chromium files under `~/.cache/ms-playwright`. The first run downloads Chromium; later runs with the same Playwright lockfile reuse the cache and install only required Linux libraries. GitHub Actions cannot be started automatically by VS Code: run the local commands for a local browser, or dispatch the workflow from GitHub Actions / `gh workflow run`.

## What the first version should do

1. Search a configured list of target companies on their **official career sites**. Discover the careers page and public job-board feed where possible; normalize and deduplicate vacancies.
2. Filter for the configured experience band (default target: 15+ years), roles, skills, locations, work modes, salary constraints, and exclusions. Unknown listing requirements are labeled, not silently treated as a match.
3. Score eligible jobs with an explainable breakdown, show required-skill gaps, retain source/provenance, and email a ranked morning shortlist with the employer's original apply URL.
4. Check a resume locally for parsing/readability and compare its content with each job description. Report **ATS-readiness**, not a universal ATS score.
5. Add Naukri/LinkedIn account data only through a supported, authorized route. Never store account passwords, session cookies, or a resume in Git. Automatic Naukri resume replacement is conditional on confirmed official/authorized update access.

## Current starting point

The standalone [`job-radar/`](job-radar/README.md) component runs daily at
07:00 IST and can be manually dispatched. It fetches RemoteOK, We Work
Remotely RSS, and Working Nomads; scores new listings using a configured
profile and Groq; tracks seen jobs and scores in `job-radar/seen_jobs.json`;
and sends email with Resend. Its README documents dependencies, secrets,
workflow behavior, and sources that are not implemented yet.

The implementation was migrated from the reference project,
[`prafullkherde/ai-news-feed-git-hub-action`](https://github.com/prafullkherde/ai-news-feed-git-hub-action).

It does **not** currently have Naukri/LinkedIn account integration, India job-board connectors, an official-company-site crawler, an editable candidate profile, a resume ATS check, the requested normalized data model, or report-based market intelligence. This repo starts with requirements and design documentation; those capabilities are not yet implemented here.

## Documents

- [Requirements and acceptance criteria](docs/requirements.md)
- [Source access and account integration](docs/source-access.md)
- [Data model](docs/data-model.md)
- [Prioritized phases and effort estimates](docs/roadmap.md)

## Security and operating rules

- Keep resume files and parsed personal data out of the repo and GitHub Actions logs/artifacts. Keep account tokens in an approved secrets store; grant least privilege and rotate/revoke them as needed.
- Keep credentials in GitHub Secrets; do not commit passwords or session cookies. The Playwright workflow is limited to login-state verification and logout, does not upload a resume, and does not use hidden/private endpoints or bypass CAPTCHA/OTP checks.
- Discovery and scoring end in an email link; the user reviews and applies. Do not auto-submit applications or alter a profile until a supported route and explicit user approval exist.
- Respect each source's terms, robots instructions, rate limits, privacy requirements, and retention rules. Use bounded requests, provenance, retries with limits, and clear source-failure reporting.

## Initial configuration still needed

Before implementation, add a private/local candidate profile: target titles, skills with must-have/preferred status, minimum experience, locations/work modes, salary expectations, excluded roles/companies, and the set of companies to monitor. Do not put this personal data in a public repo or commit it to this private repo; store it locally or as protected configuration/secrets as appropriate.
