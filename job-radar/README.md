# Job Radar

This folder contains the standalone Job Radar workflow migrated from
[`ai-news-feed-git-hub-action`](https://github.com/prafullkherde/ai-news-feed-git-hub-action).
It discovers public remote jobs, scores them against the configured senior UI
architect profile with Groq, and sends a ranked email through Resend.

## What is implemented

The workflow currently fetches jobs from:

| Source | Access method | Current status |
|---|---|---|
| RemoteOK | Tag-scoped JSON API with title filtering | Implemented |
| We Work Remotely | Programming and full-stack RSS feeds | Implemented |
| Working Nomads | Development jobs API | Implemented |
| Remotive | Public remote-jobs JSON API with title filtering | Implemented |
| Jobspresso | Public WordPress jobs RSS feed with title filtering | Implemented |

The following platforms were provided as possible additional sources, but are
**not implemented** in this workflow:

- Wellfound — ₹10–60 LPA + stock options
- FlexJobs — ₹8–50 LPA
- Toptal — ₹40 LPA–₹2 Cr+

We Work Remotely is already implemented. Remote OK and RemoteOK refer to the
same source in the supplied list; the code uses its `https://remoteok.com/api`
endpoint. Wellfound, FlexJobs, and Toptal remain unimplemented because this
workflow does not have a permitted public feed or API for them.

The salary ranges above, and the following reference ranges, came from the
provided [Facebook reel](https://www.facebook.com/reel/2577694702710850):

- We Work Remotely — ₹15–70 LPA
- Remote OK — ₹12–80 LPA
- Remotive — ₹10–65 LPA
- Jobspresso — ₹10–55 LPA

These are indicative claims from the reference, not verified salary data.

## Files

- `job_radar.py` - fetches, filters, scores, deduplicates, and emails jobs.
- `requirements.txt` - Python runtime dependencies for this component.
- `seen_jobs.json` - persistent cross-run state, committed by GitHub Actions.
- `.github/workflows/job-radar.yml` - daily scheduled and manual workflow at
  the repository root.

## Dependencies

- Python 3.12 or newer
- `requests`
- `feedparser`
- A GitHub Actions runner for the scheduled workflow
- A Groq API key for job scoring
- A Resend API key for email delivery

Install the component dependencies locally from the repository root:

```bash
python3 -m venv .venv
. .venv/bin/activate
pip install -r job-radar/requirements.txt
```

## Required GitHub Actions secrets

Configure these repository secrets in the **`prafullkherde/career-radar`**
repository:

1. Open **Settings → Secrets and variables → Actions**.
2. Select **New repository secret**.
3. Enter each name and value below, then select **Add secret**.

| Secret | Purpose |
|---|---|
| `GROQ_API_KEY` | Scores newly discovered jobs |
| `RESEND_API_KEY` | Sends the daily email |
| `JOB_RADAR_RECIPIENTS` | Comma-separated recipient email address(es) |

The workflow does not store API keys in the repository. The candidate profile
and scoring rules are currently defined in `job_radar.py`; update them in a
private repository or branch if they contain personal information.

The same secrets can be created with GitHub CLI from an authenticated terminal:

```bash
gh secret set GROQ_API_KEY --repo prafullkherde/career-radar
gh secret set RESEND_API_KEY --repo prafullkherde/career-radar
gh secret set JOB_RADAR_RECIPIENTS --repo prafullkherde/career-radar
```

Each command prompts for its value. Do not paste secret values into workflow
files, README files, commits, issues, or chat. The old
`GROQ_API_KEY_FOR_AUTO_EMAIL` and `MY_EMAIL` names belong to the previous
repository workflow; this migrated workflow uses the clearer names above.

## Run locally

From the repository root, after configuring the required environment variables:

```bash
python job-radar/job_radar.py
```

The script writes state only to `job-radar/seen_jobs.json`. It does not create
or update the root repository's previous `seen_jobs.json` file.

## Workflow behavior

- Runs daily at `01:30 UTC` (`07:00 IST`) and supports manual dispatch.
- Fetches up to 15 RemoteOK and up to 20 candidates each from We Work
  Remotely, Working Nomads, Remotive, and Jobspresso per run.
- Retries source requests up to three times with a five-second delay.
- Scores new jobs with Groq and caches scores in `seen_jobs.json`.
- Suppresses previously seen listings for 14 days before allowing them to
  resurface.
- Includes only jobs scoring at least 60 in the email.
- Commits the updated `job-radar/seen_jobs.json` back to this repository.

Source availability, rate limits, job quality, API changes, and credentials
can cause a run to return fewer jobs or fail. The email reports sources that
returned no results.

## Scope and safety

The workflow reads public listings and sends application links for manual
review. It does not log in to job platforms, submit applications, upload a
resume, or bypass CAPTCHA, OTP, paywalls, or access controls.
