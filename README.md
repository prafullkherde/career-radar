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

Naukri is separate from the Python job-search runner. An opt-in local macOS Playwright runner lives under [`playwright/Naukri/`](playwright/Naukri/README.md): it logs in visibly, uploads a uniquely selected external resume when present, and logs out; without a resume it only checks login/logout. Credentials and resume files stay outside GitHub Actions and the repository. CAPTCHA/OTP remains manual. The automated test does not verify Naukri’s saved profile afterward; the user confirmed the latest upload date on the site.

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
3. If local browser automation is not wanted, use a reminder and direct Naukri profile link for a manual update.

The local Playwright runner uses only the credentials and resume you provide outside the repository. It does not bypass CAPTCHA or OTP. The resume is uploaded to your Naukri profile only when one supported file is present in the configured external folder; see the runner documentation for its exact behavior.

## Naukri local runner

Install Node.js and Chromium, create the external credentials JSON, and (optionally) place supported resumes in the external folder as documented in [`playwright/Naukri/README.md`](playwright/Naukri/README.md). With multiple resumes, prefix only the intended filename with `resume-`. Then run `./playwright/Naukri/run-naukri-smoke.command`. The local macOS LaunchAgents can also run at login, 8:00 AM, and after wake. GitHub Actions runs offline tests only: it receives no Naukri credentials, makes no login, and uploads no artifacts.

## What the first version should do

1. Search a configured list of target companies on their **official career sites**. Discover the careers page and public job-board feed where possible; normalize and deduplicate vacancies.
2. Filter for the configured experience band (default target: 15+ years), roles, skills, locations, work modes, salary constraints, and exclusions. Unknown listing requirements are labeled, not silently treated as a match.
3. Score eligible jobs with an explainable breakdown, show required-skill gaps, retain source/provenance, and email a ranked morning shortlist with the employer's original apply URL.
4. Check a resume locally for parsing/readability and compare its content with each job description. Report **ATS-readiness**, not a universal ATS score.
5. Add Naukri/LinkedIn account data to the Python product only through a supported, authorized route. The separate local Naukri Playwright flow is user-invoked and not a Python product integration. Never store passwords, session cookies, or resumes in Git.

## Current starting point

The standalone [`job-radar/`](job-radar/README.md) component runs daily at
07:00 IST and can be manually dispatched. It fetches RemoteOK, We Work
Remotely RSS, and Working Nomads; scores new listings using a configured
profile and Groq; tracks seen jobs and scores in `job-radar/seen_jobs.json`;
and sends email with Resend. Its README documents dependencies, secrets,
workflow behavior, and sources that are not implemented yet.

The implementation was migrated from the reference project,
[`prafullkherde/ai-news-feed-git-hub-action`](https://github.com/prafullkherde/ai-news-feed-git-hub-action).

The Python job-radar workflow does **not** currently have Naukri/LinkedIn account integration, India job-board connectors, an official-company-site crawler, an editable candidate profile, a resume ATS check, the requested normalized data model, or report-based market intelligence. The standalone local Naukri Playwright runner is documented separately and is not part of the Python app.

## Documents

- [Requirements and acceptance criteria](docs/requirements.md)
- [Source access and account integration](docs/source-access.md)
- [Data model](docs/data-model.md)
- [Prioritized phases and effort estimates](docs/roadmap.md)

## Security and operating rules

- Keep resume files and parsed personal data out of the repo and GitHub Actions logs/artifacts. Keep account tokens in an approved secrets store; grant least privilege and rotate/revoke them as needed.
- Keep Naukri credentials and resumes in external local files; never commit them or place them in GitHub Actions. The local browser flow uses the visible Naukri UI, does not bypass CAPTCHA/OTP, and logs out after the run. The separate GitHub Actions workflow is credential-free.
- Discovery and scoring end in an email link; the user reviews and applies. Never auto-submit job applications. Naukri profile updates remain an explicit local user action; any product integration requires an authorized route.
- Respect each source's terms, robots instructions, rate limits, privacy requirements, and retention rules. Use bounded requests, provenance, retries with limits, and clear source-failure reporting.

## Initial configuration still needed

Before implementation, add a private/local candidate profile: target titles, skills with must-have/preferred status, minimum experience, locations/work modes, salary expectations, excluded roles/companies, and the set of companies to monitor. Do not put this personal data in a public repo or commit it to this private repo; store it locally or as protected configuration/secrets as appropriate.
