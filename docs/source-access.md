# Source access and account integration

**Reviewed: 2026-12-08.** Terms, product availability, and API access can change. Verify current source documentation and obtain authorization before implementing any account connector.

## Recommendation in one line

Use employer-owned career pages and public/authorized job feeds as the primary source; use Naukri/LinkedIn account alerts as an opt-in supplemental input; do not automate authenticated website sessions. A working MCP server is not evidence that the site authorized its access.

## Naukri

No documented public job-seeker API for search or profile/resume updates was identified during this review. This is a finding about publicly discoverable documentation, not proof that no private partner integration exists. Ask Naukri support whether an official candidate API or approved integration is available before attempting account automation.

There are community GitHub projects and marketplace actions that claim to update profiles or use Naukri endpoints. They are not Naukri authorization. They may depend on reverse-engineered requests, credentials, or session cookies; their continued operation and terms compliance are not assured. Do not put Naukri passwords or session cookies in this repo or a third-party hosted MCP server.

**Practical options, in order:**

1. Official Naukri API/partner permission, if Naukri confirms it in writing: use scoped authorization, documented endpoints, approved storage, and explicit resume-update confirmation.
2. User-created Naukri job-alert emails: import only the messages the user chooses, score their links, and send a daily digest. This does not require the system to log in to Naukri.
3. If neither is available, send a daily reminder/link for the user to refresh the resume manually. Do not silently fake a profile edit to trigger recency.

## LinkedIn

LinkedIn Help says unauthorized third-party software that scrapes or automates site activity is not permitted; approved third-party software, official APIs, and authorized agentic tools are subject to LinkedIn's terms and policies. Its documented Job Posting API is an approved-partner API for publishing/managing employer jobs, not an open job-seeker search API; its docs currently say it is not accepting new partnerships (review date above).

**Practical options:** use LinkedIn's own saved-search/job-alert emails as an optional input, or a currently approved integration that explicitly supports this use. The system can score an email alert and link back to LinkedIn for manual review. Do not automate browser clicks, scrape logged-in pages, harvest session data, auto-message recruiters, or submit applications.

## MCP: what it does and does not mean

Model Context Protocol (MCP) standardizes how a client invokes tools and receives data. It does not grant permission to access Naukri/LinkedIn or make a private endpoint public. A third-party MCP server may ask for a password, OAuth token, or browser session cookie and may transmit it to its operator; a cookie can be equivalent to a password.

Before considering an account MCP, verify all of the following: vendor/maintainer identity; source code and deployment boundary; official provider authorization and applicable terms; OAuth scopes and token storage; whether the server logs prompts/results; data retention/deletion; revocation and incident response. Prefer an official provider or a self-hosted, audited integration with scoped OAuth. If a provider offers no supported auth path, treat account integration as blocked—not as a prompt to reverse engineer private APIs.

## Employer career sites (critical source)

The generic implementation should use a company registry (`company_name`, verified official domain, careers URL when known, country, enabled flag, discovery provenance). Given a company name, discovery can use an authorized search API; validate candidate URLs against the employer's official domain and links from that domain before accepting them. Given a domain, avoid broad crawling: inspect its robots.txt, sitemap(s), careers links/navigation, and relevant public pages with a strict page/request budget.

Connector discovery order:

1. Official ATS/job-board API or feed the employer's career page exposes (for example, public Greenhouse, Lever, or Ashby postings where available).
2. `JobPosting` JSON-LD on the official job detail pages; Google documents the fields and page-level requirements.
3. Public sitemap and bounded careers-page links/search results on the verified domain.
4. A carefully tested HTML extractor for that known site; mark unsupported structures and ask for review instead of guessing.

Generic does not mean guaranteed for every company. Many sites use dynamic JavaScript, custom Workday/iCIMS/SuccessFactors pages, regional portals, or third-party ATSes. Use a provider's documented public endpoint where available; otherwise rely on permitted crawl/search results and provide a graceful unsupported-source report. Never bypass login, robots restrictions, CAPTCHA, rate limits, or anti-bot controls. Preserve the employer's application URL and re-check that a vacancy is open before emailing.

## Other requested sources

- **Foundit:** use only a documented/authorized feed or provider. Foundit JobSpeak/report pages can support periodic market evidence, not a substitute for live job records. A third-party app using a site's internal middleware is not automatically an authorized API.
- **Naukri JobSpeak:** monthly hiring trend evidence; preserve the report month and methodology/sample details when available. It is not a per-vacancy feed.
- **TeamLease Digital:** periodic digital-skills/salary report evidence. Preserve geography, role/experience band, report period, sample/methodology, and confidence; do not infer a candidate's salary from a broad report.
- **Jooble / Adzuna:** potential licensed/API aggregators for discovery after checking country coverage, attribution, link behavior, quota, and terms. Their APIs are not a replacement for direct company-site verification.
- **Company career feeds:** preferred for official source truth, apply links, and listing lifecycle; aggregator duplicates should map back to the employer's posting.

## Sources reviewed

- [LinkedIn Help: Automated activity](https://www.linkedin.com/help/linkedin/answer/a1340567)
- [LinkedIn Help: Prohibited software and extensions / User Agreement](https://www.linkedin.com/help/linkedin/answer/a1341387/linkedin-user-agreement?lang=en)
- [LinkedIn Job Posting API overview](https://learn.microsoft.com/en-us/linkedin/talent/job-postings/api/overview?view=li-lts-2026-04)
- [Greenhouse developer resources](https://docs.greenhouse.io/)
- [Google Search Central: JobPosting structured data](https://developers.google.com/search/docs/appearance/structured-data/job-posting)
- [Jooble REST API documentation](https://help.jooble.org/en/support/solutions/articles/60001448238-rest-api-documentation)
- [Adzuna developer API](https://developer.adzuna.com/)
- [TeamLease Digital reports](https://www.teamleasedigital.com/reports)
- [TeamLease Digital 2025-26 Digital Skills & Salary Primer](https://business.teamleasedigital.com/digital-skills-and-salary-primer-fy2025-26/)
- [Affinda match API docs](https://docs.affinda.com/api-reference/search-&-match/match-a-single-resume-and-job-description)
- [Community Naukri MCP example (not an official integration)](https://github.com/prasadrawas/naukri_mcp)
