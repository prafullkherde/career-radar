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

Set `CAREER_RADAR_RESUME=/absolute/path/to/resume.pdf` to show that a local resume is available. The app does not upload or modify that file.

## Account boundaries

- LinkedIn provides public search links, but no open job-seeker API or account-write API is assumed.
- Naukri resume/profile updates are blocked until the provider confirms an official candidate API or approved partner route.
- No passwords, session cookies, reverse-engineered endpoints, CAPTCHA bypass, or account scraping are used.

## What the first version should do

1. Search a configured list of target companies on their **official career sites**. Discover the careers page and public job-board feed where possible; normalize and deduplicate vacancies.
2. Filter for the configured experience band (default target: 15+ years), roles, skills, locations, work modes, salary constraints, and exclusions. Unknown listing requirements are labeled, not silently treated as a match.
3. Score eligible jobs with an explainable breakdown, show required-skill gaps, retain source/provenance, and email a ranked morning shortlist with the employer's original apply URL.
4. Check a resume locally for parsing/readability and compare its content with each job description. Report **ATS-readiness**, not a universal ATS score.
5. Add Naukri/LinkedIn account data only through a supported, authorized route. Never store account passwords, session cookies, or a resume in Git. Automatic Naukri resume replacement is conditional on confirmed official/authorized update access.

## Current starting point

The reference project, [`prafullkherde/ai-news-feed-git-hub-action`](https://github.com/prafullkherde/ai-news-feed-git-hub-action), already has `job_radar.py` and `.github/workflows/job-radar.yml`. It runs daily at 07:00 IST and can be manually dispatched. The Python job fetches RemoteOK, WeWorkRemotely RSS, and Working Nomads; scores new listings using a configured profile and Groq; tracks seen jobs/scores in `seen_jobs.json`; and sends email with Resend. Its existing dedupe, retry, scoring, email, and scheduled-workflow patterns are useful to reuse.

It does **not** currently have Naukri/LinkedIn account integration, India job-board connectors, an official-company-site crawler, an editable candidate profile, a resume ATS check, the requested normalized data model, or report-based market intelligence. This repo starts with requirements and design documentation; those capabilities are not yet implemented here.

## Documents

- [Requirements and acceptance criteria](docs/requirements.md)
- [Source access and account integration](docs/source-access.md)
- [Data model](docs/data-model.md)
- [Prioritized phases and effort estimates](docs/roadmap.md)

## Security and operating rules

- Keep resume files and parsed personal data out of the repo and GitHub Actions logs/artifacts. Keep account tokens in an approved secrets store; grant least privilege and rotate/revoke them as needed.
- No password or session-cookie login automation, CAPTCHA bypass, hidden/private endpoints, or unauthorized scraping. MCP is a connection protocol, not permission to access a site's account or data.
- Discovery and scoring end in an email link; the user reviews and applies. Do not auto-submit applications or alter a profile until a supported route and explicit user approval exist.
- Respect each source's terms, robots instructions, rate limits, privacy requirements, and retention rules. Use bounded requests, provenance, retries with limits, and clear source-failure reporting.

## Initial configuration still needed

Before implementation, add a private/local candidate profile: target titles, skills with must-have/preferred status, minimum experience, locations/work modes, salary expectations, excluded roles/companies, and the set of companies to monitor. Do not put this personal data in a public repo or commit it to this private repo; store it locally or as protected configuration/secrets as appropriate.
