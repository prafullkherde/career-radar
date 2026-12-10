"""Public LinkedIn job-search connector without authenticated account automation."""

from __future__ import annotations

import argparse
import json
import re
from datetime import datetime, timezone
from pathlib import Path
from urllib.parse import quote_plus

import requests


HEADERS = {
    "User-Agent": "Career-Radar/1.0 (public job search; +https://github.com/prafullkherde/career-radar)",
}


def public_search_url(query: str, location: str = "India") -> str:
    return (
        "https://www.linkedin.com/jobs/search/"
        f"?keywords={quote_plus(query)}&location={quote_plus(location)}"
        "&sortBy=DD"
    )


def _sample_job(query: str, location: str) -> dict:
    return {
        "source": "LinkedIn",
        "source_job_id": "sample-solution-architect-001",
        "title": f"Sample {query}",
        "company": "Sample employer",
        "location": location,
        "url": public_search_url(query, location),
        "is_sample": True,
    }


def _extract_public_jobs(page: str, query: str, location: str) -> list[dict]:
    jobs = []
    seen = set()
    for match in re.finditer(r'href="(https://www\.linkedin\.com/jobs/view/[^"]+)"', page):
        url = match.group(1).split("?")[0]
        if url in seen:
            continue
        seen.add(url)
        jobs.append({
            "source": "LinkedIn",
            "source_job_id": url.rsplit("/", 1)[-1],
            "title": query,
            "company": "",
            "location": location,
            "url": url,
            "is_sample": False,
        })
    return jobs


def run_search(
    query: str = "Solution Architect",
    location: str = "India",
    output_dir: Path | None = None,
    include_sample: bool = False,
    fetch_live: bool = True,
) -> dict:
    url = public_search_url(query, location)
    jobs = []
    status = "live_public_page"
    blocker = ""
    if fetch_live:
        try:
            response = requests.get(url, headers=HEADERS, timeout=20)
            response.raise_for_status()
            jobs = _extract_public_jobs(response.text, query, location)
        except requests.RequestException as exc:
            blocker = str(exc)
            status = "public_page_unavailable"

    if not jobs and include_sample:
        jobs = [_sample_job(query, location)]
        status = "sample_fallback"
    elif not jobs and status == "live_public_page":
        status = "no_public_results"
        blocker = "No parseable public LinkedIn job postings were returned."

    result = {
        "run_at": datetime.now(timezone.utc).isoformat(timespec="seconds"),
        "query": query,
        "location": location,
        "search_url": url,
        "status": status,
        "provider_scope": "public_search_only",
        "account_login_used": False,
        "jobs": jobs,
        "blocker": blocker or (
            "LinkedIn public HTML is not a complete or authorized job-search API."
        ),
    }
    if output_dir:
        output_dir.mkdir(parents=True, exist_ok=True)
        filename = datetime.now(timezone.utc).strftime("%Y%m%dT%H%M%SZ") + ".json"
        (output_dir / filename).write_text(
            json.dumps(result, indent=2) + "\n", encoding="utf-8"
        )
        result["result_file"] = str(output_dir / filename)
    return result


def integration_status(query: str, location: str) -> dict:
    return {
        "status": "public_search_connector",
        "count": 0,
        "url": public_search_url(query, location),
        "note": (
            "Fetches only the public page and stores one timestamped result per run. "
            "No login, account enumeration, or account write is performed."
        ),
    }


def main() -> int:
    parser = argparse.ArgumentParser()
    parser.add_argument("--query", default="Solution Architect")
    parser.add_argument("--location", default="India")
    parser.add_argument("--output-dir", default="linkedin-search-results")
    parser.add_argument(
        "--include-sample",
        action="store_true",
        help="Include a clearly marked sample record when no live result is available",
    )
    args = parser.parse_args()
    result = run_search(
        args.query,
        args.location,
        Path(args.output_dir),
        include_sample=args.include_sample,
    )
    print(json.dumps(result, indent=2))
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
