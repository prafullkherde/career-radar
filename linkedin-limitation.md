# LinkedIn integration limitations

## Summary

Career Radar currently uses LinkedIn's public Jobs search URL. It does not use a logged-in browser, account credentials, session cookies, private endpoints, or an unauthorized scraper.

## Why public search is not reliable

The public LinkedIn page is not a complete or stable job-search API. It may return incomplete, blocked, or JavaScript-rendered HTML without parseable job links. The page structure and access behavior can also change without notice.

A public request can therefore succeed at the HTTP level while producing no trustworthy job records. A successful workflow run does not prove that real jobs were found.

## What user authentication does and does not provide

Signing in to LinkedIn as a user does not automatically grant an application access to member job-search data. API access requires a registered LinkedIn application, an approved LinkedIn product, OAuth authorization, and the scopes permitted for that product.

LinkedIn's documented APIs are product-specific. The Job Posting API is intended for authorized employers, ATS systems, and job distributors to post jobs; it is not a general member job-search API.

## MCP clarification

MCP is a tool-connection protocol, not a LinkedIn permission or API-access grant. The flow is:

```text
Model -> MCP server -> LinkedIn API or browser automation
```

An MCP server can use OAuth when its own service supports it, but it still needs a legitimate LinkedIn integration. Community LinkedIn MCP servers commonly automate a logged-in browser, reuse session data, scrape pages, or call unofficial endpoints. These approaches are fragile, can expose sensitive session credentials, and may violate LinkedIn's terms or trigger account protections.

## Current behavior in Career Radar

The connector records `no_public_results` and an empty job list when no parseable public postings are returned. It does not fabricate a sample job during normal scheduled runs. Sample data is available only through the explicit `--include-sample` option for tests or demos.

## Recommended supported alternatives

1. Search official company career sites and permitted public job feeds.
2. Enable LinkedIn job-alert emails and import only messages the user explicitly authorizes through mailbox OAuth.
3. Use an official LinkedIn API only after LinkedIn approves the required product access and scopes.
4. Keep LinkedIn public search as a user-facing search link and status indicator, not as the authoritative source of job records.
