"""Authorized Naukri access boundaries."""

from __future__ import annotations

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
