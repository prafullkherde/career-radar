"""Supported LinkedIn entry points without authenticated account automation."""

from __future__ import annotations

from urllib.parse import quote_plus


def public_search_url(query: str, location: str = "India") -> str:
    return (
        "https://www.linkedin.com/jobs/search/"
        f"?keywords={quote_plus(query)}&location={quote_plus(location)}"
        "&sortBy=DD"
    )


def integration_status(query: str, location: str) -> dict:
    return {
        "status": "manual_public_search",
        "count": 0,
        "url": public_search_url(query, location),
        "note": (
            "Opens LinkedIn's public job-search page. Career Radar does not log in, "
            "enumerate search pages, or write to the account."
        ),
    }
