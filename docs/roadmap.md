# Prioritized roadmap and effort

Estimates are for one engineer using AI-assisted code generation, reusing the Python/GitHub Actions/email patterns in the reference repository, and validating with tests against a small set of real public sources. They measure implementation + integration + focused verification—not waiting time for API approval, vendor onboarding, data licensing, or provider outages. AI makes code drafting cheap; source validation, permissions, edge cases, and maintenance remain real work.

## What exists already

| Capability | Existing reference repo status |
|---|---|
| Daily scheduled and manual Actions run | Present; 07:00 IST cron in `job-radar.yml` |
| Fetch public feeds/APIs | Present for RemoteOK, WeWorkRemotely, Working Nomads |
| Candidate-to-job scoring | Present as hardcoded profile + Groq response parsing; not yet explainable/calibrated enough for this product |
| Cross-run dedupe and score cache | Present in JSON state, with 14-day suppression |
| Email results | Present using Resend |
| Naukri/LinkedIn account connections and resume refresh | Not present |
| Official-company career-page discovery/ATS adapters | Not present |
| India-specific sources and report ingestion | Not present |
| Resume ATS-readiness check | Not present |
| Normalized jobs/skills/technology/roles/evidence schema | Not present; state is a large JSON seen-jobs file |

Reference: [`job_radar.py`](https://github.com/prafullkherde/ai-news-feed-git-hub-action/blob/34a768deae49bae6fd814221b0e5fbe61c23e1ac/job_radar.py), [workflow](https://github.com/prafullkherde/ai-news-feed-git-hub-action/blob/main/.github/workflows/job-radar.yml).

## Phases (most critical first)

| Priority | Phase / deliverable | Estimate | Gate / value |
|---|---|---:|---|
| P0 — critical | Candidate profile contract, company registry, acceptance tests, source allowlist, and privacy boundary | 2–4 hours | Needed before ranking can be meaningful. Candidate supplies actual target roles, skills, location/salary, exclusions, and experience preference. |
| P1 — critical | Generic official-company-site discovery/fetch: verify domain, detect common ATS board feeds, parse `JobPosting` JSON-LD and bounded public careers pages, normalize jobs, keep provenance, deduplicate; test on 5–10 named employers | 8–16 hours | Delivers the most important source requirement. Coverage is per-site/ATS; an unsupported site must be reported, not guessed. |
| P2 — critical | 15+ experience and role-fit filters; deterministic score breakdown, skill evidence/gaps; daily email, schedule/manual run, dedupe state and source-health reporting | 6–12 hours | Reuses existing scoring/email/schedule ideas but replaces hardcoded profile and opaque score behavior. |
| P3 — high | Resume local ATS-readiness + job-specific comparison and report; secure local file handling and tests | 4–8 hours | No external API required for MVP. A paid parser/matcher can be evaluated later, with consent and retention review. |
| P4 — high but access-gated | Naukri/LinkedIn alert-email ingestion and scoring; original links to user accounts | 4–8 hours | Requires user to enable alerts and authorize email access. Use least-scope OAuth/mailbox rules. |
| P4b — blocked/conditional | Direct Naukri profile/resume update or LinkedIn account API/MCP integration | 2–8 hours **after** a documented authorized interface is available | Provider authorization/onboarding is unestimated and may be unavailable. No reverse-engineered endpoints, password/cookie automation, or browser bots. Until approved: manual refresh reminder. |
| P5 — useful, lower priority | Periodic Naukri JobSpeak, Foundit reports, TeamLease Digital market observations with evidence fields | 4–8 hours | Improves context, not daily vacancy discovery. Report parsing/source accessibility can vary by edition. |
| P6 — optional | Licensed aggregator connector (Jooble/Adzuna or other) and reconciliation with employer postings | 3–6 hours per provider | Add only after India coverage, terms, quota, attribution, and application-link behavior are verified. |

### Overall estimate

A useful first release (P0–P3, including company sources, scoring, morning email, resume-readiness, and focused tests): **about 3–5 engineer-days** with AI-assisted implementation, assuming the candidate profile and 5–10 target employers are supplied. Add alert-email ingestion and periodic market-report import: **about 1–2 more days**. Direct profile automation cannot be estimated as a deliverable until the provider confirms an authorized interface; the code itself is not the main uncertainty.

These are build estimates, not a promise of universal career-site coverage. A fully generic crawler for every site is not realistic: implement one discovery framework plus tested adapters for common ATS/job-board formats, then add a small adapter when a target employer has a genuinely custom site.

## Release gates

- Start with no account login and no automated application submission.
- Prove official-domain verification, job dedupe, and seniority behavior on representative employers before expanding sources.
- Add account alerts only after the user chooses mail access and OAuth scope.
- Only enable direct account/profile writes after provider authorization, explicit user review, rollback/error behavior, and secret handling are verified.
- A human must approve the resume version/profile changes and every application; digest links go to the original source.
