# Requirements and acceptance criteria

## Objective

Every morning, find, de-duplicate, and rank currently open jobs for the candidate, prioritizing employer-owned career sites and roles that meet a configurable seniority floor (default: at least 15 years' experience when explicitly stated). Email a shortlist containing match reasons, missing evidence/skills, salary/location data where available, provenance, and an original apply link.

This is a personal decision-support tool. It does not guarantee job availability, ATS outcomes, or hiring decisions, and it does not submit applications automatically.

## Exact product requirements

### Candidate configuration

Maintain a private, versioned profile with:

- Target and excluded titles; target function/domain; leadership/individual-contributor preference.
- Total experience and target experience band. Default role floor is 15 years, configurable by the user.
- Must-have and preferred skills, skill aliases, categories, and desired proficiency.
- Geography, work mode (remote/hybrid/on-site), travel/relocation preference, salary floor/range and currency.
- Excluded companies/industries and other hard constraints.
- Resume reference kept outside Git; candidate-supplied factual data only. Do not infer credentials or experience that are absent from the source resume.

### A. Job postings

One canonical record per unique vacancy with, at minimum:

`job_id | company | job_title | location | experience_min | experience_max | salary | job_url | date`

Recommended fields: source, source_job_id, currency, salary_period, work_mode, employment_type, description/text reference, first_seen, last_seen, status, official_company_domain, apply_url, and data_confidence. Preserve original values and normalized values separately where normalization could lose meaning. Missing salary/experience must remain unknown, not zero.

### B. Extracted skills

Many-to-many job-skill relation:

`job_id | skill | skill_category | mandatory_or_optional | proficiency`

Also store extraction confidence, evidence span/text, source description version, and extraction timestamp. Normalize aliases (for example, TypeScript spelling variants) while retaining the original wording.

### C. Technology intelligence

Store dated observations, not a single timeless value:

`skill | adoption | demand_growth | enterprise_usage | lifecycle_status`

Add geography, period, metric/scale definition, observation date, source/evidence, sample size, methodology, and confidence. Do not combine counts from incompatible populations or claim causal trends from report snapshots.

### D. Role intelligence

Store role profiles by geography and experience band:

`role | experience_band | responsibilities | core_skills | preferred_skills | salary_band`

Also record currency, pay period, observation date, source, methodology, and confidence for compensation. Salary bands are evidence-based estimates, not guarantees.

### E. Evidence and provenance

Every external record or market claim should retain:

`source | observation_date | geography | sample_size | methodology | confidence`

Also retain source URL/report title, retrieval timestamp, applicable time period, and which records/claims it supports. Store only data needed for this personal search use case.

## Matching behavior

- Apply explicit hard exclusions first: wrong function/title family, experience below the configured floor when stated, forbidden location/work mode, missing must-have skill when the requirement is unambiguous, or excluded employer.
- For roles marked 15+ years, an explicit upper maximum below 15 is a mismatch. Missing experience is **unknown** and gets a review flag, not an automatic pass or rejection.
- Use a transparent configurable score, initially: must-have skills 35%, responsibilities/domain 20%, role/seniority and experience 20%, preferred skills 10%, location/work mode 10%, compensation 5%. Hard exclusions override the weighted score. Keep the weights in configuration and show component scores/evidence in the email.
- LLM extraction may structure text or explain evidence, but must not invent values. A deterministic layer enforces must-haves, exclusions, score bounds, and unknown-data handling. Save/cache scores by job-content version so changed descriptions are rescored.
- ATS-readiness and job-fit are distinct metrics. Local checks should assess parseable text, standard headings, chronology, contact information, formatting risks, and documented skill coverage against a specific job. No claim of one industry-wide ATS score.

## Source behavior

- Company-site search is a critical first-party source path: start with a configured company/domain list or a carefully validated official-site discovery step; find official careers pages and public ATS feeds; extract postings only from that employer's official domain or its declared ATS host.
- Support common public job-board formats and ATS feeds, JSON-LD `JobPosting`, sitemaps, and bounded official-site search. A source connector must return normalized jobs and provenance, and must fail visibly when the site is unsupported or blocked.
- Naukri, LinkedIn, Foundit, and other boards are enabled only through official/authorized API, licensed feed, or user-authorized alert export/email. Do not automate website login, scraping, or application submission without the site's explicit authorization.
- Market reports (Naukri JobSpeak, Foundit reports, TeamLease Digital) are periodic trend evidence, not daily vacancy feeds.

## Daily email and persistence

- Run at a configurable local time (default 07:00 Asia/Kolkata), plus manual trigger.
- Email new high-fit roles first; include company, title, location, experience, salary when disclosed, source/date, match score and breakdown, required-skill gaps/unknowns, and original apply URL.
- Deduplicate across sources/runs using source job ID when available; otherwise normalized URL plus company/title/location. Re-open/resurface when job content materially changes or listing reappears after its expiry policy.
- Include source health/errors and counts; do not report success if fetch, scoring, or email delivery failed.

## MVP acceptance checklist

1. Given a configured company domain, the run finds public vacancies from supported official career/ATS pages without logging into candidate accounts.
2. Duplicate postings from two sources collapse to one canonical job while retaining all source references.
3. A test job requiring fewer than the configured years is filtered or visibly marked as a mismatch; a job with missing experience is marked unknown.
4. Job skill matches and gaps point to evidence from the job description and candidate profile.
5. Resume data never appears in committed files or normal logs; email URLs point to the employer/application page.
6. Manual run and scheduled run use the same pipeline; failures are visible and bounded.
7. No profile update or application submission occurs without an authorized integration and an explicit human approval flow.
