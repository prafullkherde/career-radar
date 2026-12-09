"""Naukri integration boundary and explicit authorization blocker reporting."""

from __future__ import annotations

import argparse
import json
from datetime import datetime, timezone
from pathlib import Path


def public_search_url(query: str, location: str = "India") -> str:
    slug = "-".join((query + " " + location).lower().replace("/", " ").split())
    return f"https://www.naukri.com/{slug}-jobs"


def integration_status(query: str, location: str, resume: Path | None = None) -> dict:
    return {
        "status": "manual_search_only",
        "count": 0,
        "url": public_search_url(query, location),
        "resume_available": bool(resume and resume.is_file()),
        "resume_update": "blocked_no_authorized_api",
        "note": (
            "Use Naukri's website for the account action. A direct update is disabled "
            "until Naukri supplies a documented candidate endpoint and authorization."
        ),
        "authorized_alternative": (
            "Enable Naukri job alerts and import only the user's selected email "
            "messages through least-privilege mailbox OAuth."
        ),
    }


def run_authorization_check(
    query: str = "Solution Architect",
    location: str = "India",
    output_dir: Path | None = None,
) -> dict:
    result = {
        "run_at": datetime.now(timezone.utc).isoformat(timespec="seconds"),
        "query": query,
        "location": location,
        "status": "blocked",
        "provider_scope": "authorization_check_only",
        "browser_login_used": False,
        "resume_uploaded": False,
        "logged_out": False,
        "blockers": [
            "No documented Naukri candidate resume-update API is available.",
            "Automated login/upload/logout through a headless browser is not enabled "
            "without provider authorization and an approved credential flow.",
            "The workflow has no password, session cookie, or resume secret configured.",
        ],
        "alternative": (
            "Use Naukri job-alert emails or complete the upload manually from the "
            "profile page after a scheduled reminder."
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


def main() -> int:
    parser = argparse.ArgumentParser()
    parser.add_argument("--query", default="Solution Architect")
    parser.add_argument("--location", default="India")
    parser.add_argument("--output-dir", default="naukri-resume-results")
    args = parser.parse_args()
    result = run_authorization_check(
        args.query, args.location, Path(args.output_dir)
    )
    print(json.dumps(result, indent=2))
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
