# Data model proposal

The initial dataset should be small, auditable, and source-attributed. Use SQLite for the first implementation (single-user scheduled runs) or Postgres only if concurrent services/users become necessary. Do not commit the candidate resume or raw personal profile to either a public repo or routine workflow artifacts.

## Core entities

### `companies`

| Field | Purpose |
|---|---|
| `company_id` | Stable internal key |
| `name` | Display name |
| `official_domain` | Verified employer-owned domain |
| `careers_url` | Known career-page entry point, nullable |
| `country`, `enabled` | Scope and toggle |
| `discovery_source`, `verified_at` | Provenance for the claimed official domain |

### `jobs`

One row per canonical vacancy:

`job_id, company_id, job_title, location, experience_min, experience_max, salary_min, salary_max, currency, salary_period, job_url, apply_url, posted_date, first_seen_at, last_seen_at, status, work_mode, employment_type, description_text_or_ref, content_hash, confidence`

Keep `experience_min/max` nullable. Store original salary text and original source date as well as normalized fields; do not synthesize salary values. `job_url` is the canonical vacancy; `apply_url` can differ.

### `job_sources`

A canonical job may appear on multiple sources. Keep one mapping per observed source record:

`job_id, source, source_job_id, source_url, observation_date, retrieved_at, raw_reference, source_confidence`

This preserves provenance when a job is deduplicated and lets the system choose the official apply link.

### `skills`, `job_skills`, `profile_skills`

`skills(skill_id, normalized_name, category, aliases)`

`job_skills(job_id, skill_id, mandatory_or_optional, proficiency, extraction_confidence, evidence_text, observed_at)`

`profile_skills(skill_id, proficiency, must_have, years_used, evidence_reference)`

Keep raw phrasing/evidence next to normalized skill values. Do not claim a profile skill unless backed by candidate-provided resume/profile data.

### `candidate_profile`

Versioned configuration (or local-only YAML outside the repository): target roles, exclusions, experience floor, preferred location/work mode, salary constraints, skills/weights, and resume reference. If stored in the database, protect it with encryption and access controls; never log it wholesale.

### `role_intelligence`, `technology_observations`, `evidence`

`role_intelligence(role, experience_band, geography, responsibilities, core_skills, preferred_skills, salary_min, salary_max, currency, salary_period, observation_date, evidence_id)`

`technology_observations(skill_id, geography, period, adoption, demand_growth, enterprise_usage, lifecycle_status, metric_definition, observation_date, evidence_id)`

`evidence(evidence_id, source, source_url, report_title, observation_date, retrieval_date, geography, sample_size, methodology, confidence, claim_or_records_supported)`

Keep each report snapshot dated and separately attributable. Avoid overwriting observations; trend comparisons require comparable metrics and time windows.

### `job_scores`, `run_sources`

`job_scores(job_id, profile_version, content_hash, total_score, component_scores, reasons, gaps, computed_at, scorer_version)`

`run_sources(run_id, source, started_at, completed_at, status, records_seen, records_kept, error_summary)`

Cache only for the same profile version and job content hash. A changed description or profile invalidates the score.

## Canonicalization and duplicate rules

1. Prefer source-specific stable job ID within a source.
2. Normalize URL (remove tracking parameters, retain meaningful job identifiers), then use company + normalized title + location as a cautious fallback.
3. Do not merge records solely because title/company look similar; preserve source mappings and require stronger evidence.
4. Deduplicate reopened listings by content/status and a configured expiry window; keep first-seen and last-seen timestamps.
5. Store source record before merging so auditability/provenance is not lost.
