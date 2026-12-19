# Phase 10. Build the shared brand website, provider approval, and SEO

[Master specification](../Morrow-Complete-Spec.md) · [Service setup](../Service-Access-and-SEO.md)

Status: **not started**. Dependencies: 09.

## Objective and user-visible result

After the native app works, its brand page explains the app, offers download and Dodo checkout, and publishes accurate support and privacy information.

## Entry criteria

- Phase 09 has its completion evidence, or an independent prerequisite is explicitly tracked as pending.
- Existing working behavior remains usable. External review may continue separately, but an unapproved integration cannot be described as production-ready.

## Implementation sequence

1. Choose one brand domain and separate app paths. Build the portfolio homepage and Morrow page with actual screenshots, features, $9 one-time pricing, system requirements, support, and policies.
2. Link Buy to the environment-correct Dodo payment link. Explain emailed-key delivery, where to enter it, how to deactivate this Mac, and how to get help with a missing key or lost device.
3. For direct release, link Download to the signed and notarized artifact. Any future App Store button must point to its separate listing and store-compatible build.
4. Publish an accurate privacy policy. Describe local calendars, local license data, provider requests, Dodo billing and activation data, diagnostic consent, and deletion or support contacts. There is no app-profile database or app-account deletion flow.
5. Complete canonical URLs, public HTML, metadata, internal links, sitemap, mobile layout, and private operator-resource protection.
6. Apply ScrollLaunch's AI-readable-site prompt first and citation-data-pages prompt second. Show the route and evidence plan before changes. Do not invent data or imply either prompt guarantees ranking.
7. Verify the domain in Search Console, submit the sitemap, and inspect priority pages. Submit Google provider branding and any necessary Calendar or Meet scope verification using the working development demonstrations.
8. Check Zoom and Microsoft public-distribution and consent requirements separately. No Google app-account signup client, server callback, or basic-login auth provider is configured.
9. Use available hosting health checks and Dodo dashboard or notification settings for operator oversight. Verify a harmless supported alert. Native permission and license failures remain actionable local UI unless a user deliberately shares diagnostics.
10. Reuse read-only GumCLI access for totals, pages, queries, and URL inspection. Save a baseline, distinguish empty data from failed access, and choose one useful page improvement.
11. Prepare original free distribution material and tagged links when requested. Domain, website, SEO, and submission work remain after the native build.

## Technical requirements and boundaries

- Static pages and Dodo-hosted payment links do not require our own checkout API, customer database, license webhook, or login service.
- Shared brand pages do not merge product licenses or provider credentials. Each app checks its own expected business and product identity.
- Provider OAuth approval remains necessary where applicable even though app login was removed. GumCLI is a separate operator grant.
- Do not log or expose a license key or buyer email in public pages, analytics, exported URLs, or diagnostics. Any return URL carrying sensitive values must be handled and redacted appropriately.
- Public support and privacy URLs must exist before any later App Store submission. Store rules and direct-sale behavior are separate.

## Acceptance criteria

- Open the brand page, app page, download, Dodo checkout, support, privacy, and terms while signed out. No app-login gate appears.
- Perform a sandbox purchase, receive the key, and activate the downloadable test build. The checkout return does not unlock the app.
- Verify ordinary canonical HTML remains indexable after the AI-readable exports, and private material is excluded.
- Record the actual Google provider-review state and test the public flow after approval. Do not mark a prepared submission as approved.
- Receive any configured harmless operator alert and verify that native license or provider error paths do not send secrets automatically.
- Capture the real Search Console baseline and first-page decision without treating sparse queries as an access error.

## UI integration

This phase extends the existing screens and shared services. It does not introduce a separate dashboard or replace the approved menu-bar navigation.

## External inputs and ownership

- Later domain, DNS, website hosting, Dodo dashboard access, provider-review contacts, and Search Console property access. No app database or customer-auth configuration.

The implementation agent prepares and verifies the technical work within the authorized task. Account owners handle any required MFA, binding agreements, business verification, or provider decisions. Required release or financial authorization is obtained at the relevant action after the result is concrete.

## Deliverables and completion evidence

- Shared-site route and download report
- Checkout-to-key-to-activation demo
- Public provider-review register
- Supported alert evidence
- GumCLI baseline and first page decision

## Exit gate

The user-visible result and acceptance criteria have recorded evidence. A compile, a mock response, or a successful deployment alone does not complete this phase. Record unresolved defects and external review status.

## Handoff record

- Source revision and build or deployment tested.
- Implemented behavior and screenshots or a short demonstration.
- Checks run, their actual outcomes, and any limitations.
- Migration, configuration, and credential names without secret values.
- Open defects, external dependencies, and the next concrete action.
