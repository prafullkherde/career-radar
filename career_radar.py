#!/usr/bin/env python3
"""Career Radar: authorized/public job discovery and integration status."""

from __future__ import annotations

import argparse
import html
import json
import os
import threading
import time
from datetime import datetime, timezone
from http.server import BaseHTTPRequestHandler, ThreadingHTTPServer
from pathlib import Path
from urllib.parse import parse_qs, quote_plus, urlparse

import feedparser
import requests


ROOT = Path(__file__).resolve().parent
DATA_DIR = ROOT / "data"
STATE_FILE = DATA_DIR / "seen_jobs.json"
RESULTS_FILE = DATA_DIR / "latest_jobs.json"
LOCAL_RESUME = Path(os.environ.get("CAREER_RADAR_RESUME", "")).expanduser()

KEYWORDS = (
    "angular",
    "typescript",
    "frontend architect",
    "ui architect",
    "solution architect",
    "technical lead",
)

HEADERS = {
    "User-Agent": "Career-Radar/1.0 (personal job discovery; +https://github.com/prafullkherde/career-radar)",
}


def utc_now() -> str:
    return datetime.now(timezone.utc).isoformat(timespec="seconds")


def load_json(path: Path, default):
    try:
        return json.loads(path.read_text(encoding="utf-8"))
    except (FileNotFoundError, json.JSONDecodeError):
        return default


def save_json(path: Path, value) -> None:
    path.parent.mkdir(parents=True, exist_ok=True)
    path.write_text(json.dumps(value, indent=2, ensure_ascii=False) + "\n", encoding="utf-8")


def linkedin_search_url(query: str, location: str = "India") -> str:
    return (
        "https://www.linkedin.com/jobs/search/"
        f"?keywords={quote_plus(query)}&location={quote_plus(location)}"
        "&sortBy=DD"
    )


def naukri_search_url(query: str, location: str = "India") -> str:
    slug = "-".join((query + " " + location).lower().replace("/", " ").split())
    return f"https://www.naukri.com/{slug}-jobs"


def relevant(title: str) -> bool:
    title = title.lower()
    return any(keyword in title for keyword in KEYWORDS)


def fetch_remoteok(limit: int = 25) -> list[dict]:
    urls = [
        "https://remoteok.com/api?tags=angular",
        "https://remoteok.com/api?tags=typescript",
        "https://remoteok.com/api?tags=architect",
    ]
    jobs = []
    seen = set()
    for url in urls:
        response = requests.get(url, headers=HEADERS, timeout=20)
        response.raise_for_status()
        payload = response.json()
        if not isinstance(payload, list):
            continue
        for item in payload[1:]:
            title = item.get("position", "")
            job_id = str(item.get("id", ""))
            if not title or not relevant(title) or job_id in seen:
                continue
            seen.add(job_id)
            jobs.append({
                "source": "RemoteOK",
                "source_job_id": job_id,
                "title": title,
                "company": item.get("company", ""),
                "location": item.get("location") or "Remote",
                "url": item.get("url") or f"https://remoteok.com/remote-jobs/{job_id}",
                "salary": item.get("salary") or "",
                "retrieved_at": utc_now(),
            })
    return jobs[:limit]


def fetch_feed(name: str, url: str, limit: int = 25) -> list[dict]:
    feed = feedparser.parse(url, request_headers=HEADERS)
    if getattr(feed, "bozo", False) and not getattr(feed, "entries", []):
        raise RuntimeError(f"{name}: feed unavailable")
    jobs = []
    for entry in feed.entries[:limit]:
        title = entry.get("title", "")
        link = entry.get("link", "")
        if not title or not link:
            continue
        if name == "WeWorkRemotely" and not relevant(title):
            continue
        jobs.append({
            "source": name,
            "source_job_id": link,
            "title": title,
            "company": "",
            "location": "Remote",
            "url": link,
            "salary": "",
            "retrieved_at": utc_now(),
        })
    return jobs


def run_discovery(query: str = "Solution Architect", location: str = "India") -> dict:
    seen = load_json(STATE_FILE, {})
    source_status = {}
    jobs = []

    for name, fetch in (
        ("RemoteOK", lambda: fetch_remoteok()),
        ("WeWorkRemotely", lambda: fetch_feed(
            "WeWorkRemotely",
            "https://weworkremotely.com/categories/remote-programming-jobs.rss",
        )),
    ):
        try:
            found = fetch()
            source_status[name] = {"status": "ok", "count": len(found)}
            jobs.extend(found)
        except Exception as exc:
            source_status[name] = {"status": "error", "count": 0, "error": str(exc)}

    deduplicated = {}
    for job in jobs:
        source_id = job["source_job_id"]
        canonical = f"{job['source']}::{source_id}"
        deduplicated.setdefault(canonical, job)

    fresh = []
    for canonical, job in deduplicated.items():
        if canonical not in seen:
            fresh.append(job)
            seen[canonical] = {"title": job["title"], "first_seen": utc_now()}

    source_status["LinkedIn"] = {
        "status": "manual_search",
        "count": 0,
        "url": linkedin_search_url(query, location),
        "note": "No official open job-seeker API or account permission available.",
    }
    source_status["Naukri"] = {
        "status": "blocked",
        "count": 0,
        "url": naukri_search_url(query, location),
        "note": "No public candidate/resume API confirmed. Account actions require written provider authorization.",
    }

    save_json(STATE_FILE, seen)
    result = {
        "generated_at": utc_now(),
        "query": query,
        "location": location,
        "jobs": fresh,
        "source_status": source_status,
        "resume": resume_status(),
    }
    save_json(RESULTS_FILE, result)
    return result


def resume_status() -> dict:
    if LOCAL_RESUME and LOCAL_RESUME.is_file():
        return {
            "status": "available",
            "path": str(LOCAL_RESUME),
            "naukri_update": "blocked_no_authorized_api",
            "linkedin_update": "blocked_no_account_write_api",
        }
    return {
        "status": "not_configured",
        "path": "",
        "naukri_update": "blocked_no_authorized_api",
        "linkedin_update": "blocked_no_account_write_api",
    }


def page_html(result: dict) -> str:
    sources = "".join(
        "<div class='source'><b>{name}</b>: {status}"
        "{url}{note}</div>".format(
            name=html.escape(name),
            status=html.escape(str(status["status"])),
            url=(
                " — <a href='{}' target='_blank' rel='noopener'>open/search</a>".format(
                    html.escape(status["url"], quote=True)
                )
                if status.get("url") else ""
            ),
            note=(" — " + html.escape(status["error"]))
            if status.get("error")
            else ((" — " + html.escape(status["note"])) if status.get("note") else ""),
        )
        for name, status in result["source_status"].items()
    )
    jobs = "".join(
        "<li><a href='{url}' target='_blank' rel='noopener'>{title}</a>"
        "<br><small>{source} · {company} · {location} · {salary}</small></li>".format(
            url=html.escape(job["url"], quote=True),
            title=html.escape(job["title"]),
            source=html.escape(job["source"]),
            company=html.escape(job.get("company", "")),
            location=html.escape(job.get("location", "")),
            salary=html.escape(job.get("salary", "")),
        )
        for job in result["jobs"]
    ) or "<li>No newly discovered roles in this run.</li>"
    resume = result["resume"]
    return """<!doctype html>
<html><head><meta charset="utf-8"><title>Career Radar</title>
<style>body{{font-family:system-ui;max-width:900px;margin:40px auto;padding:0 20px}}
.source{{padding:8px 0}}.status{{padding:12px;background:#f4f4f4;border-radius:8px}}
li{{margin:12px 0}}input{{padding:8px}}button{{padding:8px 14px}}</style></head>
<body>
<h1>Career Radar</h1>
<form method="get">
<input name="query" value="{query}" aria-label="Job query">
<input name="location" value="{location}" aria-label="Location">
<button type="submit">Search public sources</button>
</form>
<p>Generated: {generated}</p>
<h2>Account integrations</h2>
<div class="status">{sources}</div>
<h2>Resume</h2>
<div class="status">Local resume: {resume_status}<br>
Naukri update: {naukri}<br>LinkedIn update: {linkedin}</div>
<h2>New roles</h2><ul>{jobs}</ul>
</body></html>""".format(
        query=html.escape(result["query"]),
        location=html.escape(result["location"]),
        generated=html.escape(result["generated_at"]),
        sources=sources,
        resume_status=html.escape(resume["status"]),
        naukri=html.escape(resume["naukri_update"]),
        linkedin=html.escape(resume["linkedin_update"]),
        jobs=jobs,
    )


class Handler(BaseHTTPRequestHandler):
    def do_GET(self):
        parsed = urlparse(self.path)
        params = parse_qs(parsed.query)
        if parsed.path == "/api/status":
            result = load_json(RESULTS_FILE, run_discovery())
            payload = json.dumps(result).encode("utf-8")
            self.send_response(200)
            self.send_header("Content-Type", "application/json")
            self.send_header("Content-Length", str(len(payload)))
            self.end_headers()
            self.wfile.write(payload)
            return
        if parsed.path == "/api/run":
            query = params.get("query", ["Solution Architect"])[0]
            location = params.get("location", ["India"])[0]
            payload = json.dumps(run_discovery(query, location)).encode("utf-8")
            self.send_response(200)
            self.send_header("Content-Type", "application/json")
            self.send_header("Content-Length", str(len(payload)))
            self.end_headers()
            self.wfile.write(payload)
            return
        if parsed.path == "/":
            query = params.get("query", ["Solution Architect"])[0]
            location = params.get("location", ["India"])[0]
            result = load_json(RESULTS_FILE, {
                "generated_at": utc_now(),
                "query": query,
                "location": location,
                "jobs": [],
                "source_status": {
                    "LinkedIn": {
                        "status": "manual_search",
                        "url": linkedin_search_url(query, location),
                        "note": "No official open job-seeker API or account permission available.",
                    },
                    "Naukri": {
                        "status": "blocked",
                        "url": naukri_search_url(query, location),
                        "note": "No confirmed authorized account API.",
                    },
                },
                "resume": resume_status(),
            })
            payload = page_html(result).encode("utf-8")
            self.send_response(200)
            self.send_header("Content-Type", "text/html; charset=utf-8")
            self.send_header("Content-Length", str(len(payload)))
            self.end_headers()
            self.wfile.write(payload)
            return
        self.send_error(404)

    def log_message(self, format, *args):
        return


def main() -> int:
    parser = argparse.ArgumentParser(description="Career Radar")
    parser.add_argument("--serve", action="store_true", help="Run local dashboard")
    parser.add_argument("--host", default="127.0.0.1")
    parser.add_argument("--port", type=int, default=8000)
    parser.add_argument("--query", default="Solution Architect")
    parser.add_argument("--location", default="India")
    parser.add_argument("--json", action="store_true", help="Print run result as JSON")
    args = parser.parse_args()

    if args.serve:
        server = ThreadingHTTPServer((args.host, args.port), Handler)
        print(f"Career Radar listening on http://{args.host}:{args.port}", flush=True)
        server.serve_forever()

    result = run_discovery(args.query, args.location)
    if args.json:
        print(json.dumps(result, indent=2))
    else:
        print(f"Generated {len(result['jobs'])} new public-source roles")
        print(f"LinkedIn search: {result['source_status']['LinkedIn']['url']}")
        print(f"Naukri search: {result['source_status']['Naukri']['url']}")
        print("Resume: Naukri update blocked: no confirmed authorized API")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
