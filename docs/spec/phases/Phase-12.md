# Phase 12. Operate license support and improve from evidence

[Master specification](../Morrow-Complete-Spec.md) · [Service setup](../Service-Access-and-SEO.md)

Status: **not started**. Dependencies: 11.

## Objective and user-visible result

Support handles license recovery through Dodo, and product and organic-search work follows observable evidence without a custom account backend.

## Entry criteria

- Phase 11 has its completion evidence, or an independent prerequisite is explicitly tracked as pending.
- Existing working behavior remains usable. External review may continue separately, but an unapproved integration cannot be described as production-ready.

## Implementation sequence

1. Use Dodo as the authoritative source for orders, delivered license grants, activation instances, refunds, and revocations. Inspect merchant records through trusted tools only when support needs them.
2. Document lost-key assistance, purchase verification, a lost or inaccessible Mac, activation-limit resets, and unknown activation outcomes. Do not build a customer login portal just to provide these initial support paths.
3. Verify current-device deactivation, periodic validation, offline grace, provider reconnection, and signed updates continue working in released artifacts.
4. Collect only necessary, consented diagnostics. Redact keys, tokens, billing details, event contents, meeting URLs, and raw provider bodies.
5. Back up source, signing and update material securely, and keep local SQLite migration recovery tested. A cloud profile-database backup or payment-event replay job is not part of this architecture.
6. Use supported hosting and Dodo operator notifications and checks. Do not assume a central server sees every local app failure.
7. Measure minimal consented funnel events such as download, checkout click, successful activation, and first useful action. Confirm revenue from Dodo, not client success flags. Account creation is not a funnel step.
8. Review indexing in week one, early search signals around day 14, and finalized comparable 28-day data. Choose one product or page improvement at a time.
9. Prepare original guides, demonstrations, and free distribution when requested. Scheduled work needs an explicitly configured runner; this plan schedules nothing.

## Technical requirements and boundaries

- Dodo, calendar providers, and artifact hosts still process the data their operations require. No app-login database does not mean no third parties or no privacy disclosure.
- Merchant-side operations, including listing remote devices and resetting activations, require privileged access and must never be enabled by embedding an API key in the app.
- Explicitly revoked or invalid licenses do not regain access through offline grace. Network-only grace is bounded and cannot prove immediate offline revocation.
- Support and licensing repairs do not delete remote meetings or local calendar drafts.

## Acceptance criteria

- Complete a recovery exercise for a lost key and an inaccessible Mac using verified merchant records without asking for passwords or payment-card details.
- Check that restart, upgrade, and supported recovery preserve the correct Dodo activation identity and product binding.
- Exercise local storage migration recovery and verify the signed update path on the released build.
- Produce one redacted diagnostic report and one Search Console comparison tied to an actual page or product change.
- Any configured operator check or alert has actual execution and receipt evidence.

## UI integration

This phase extends the existing screens and shared services. It does not introduce a separate dashboard or replace the approved menu-bar navigation.

## External inputs and ownership

- Actual launch date, support contact, and authorized Dodo merchant access for support. No user account or cloud database is required.

The implementation agent prepares and verifies the technical work within the authorized task. Account owners handle any required MFA, binding agreements, business verification, or provider decisions. Required release or financial authorization is obtained at the relevant action after the result is concrete.

## Deliverables and completion evidence

- Dodo-based support runbook
- License and local-storage recovery evidence
- First organic-search review
- Signed-update operations guide

## Exit gate

The user-visible result and acceptance criteria have recorded evidence. A compile, a mock response, or a successful deployment alone does not complete this phase. Record unresolved defects and external review status.

## Handoff record

- Source revision and build or deployment tested.
- Implemented behavior and screenshots or a short demonstration.
- Checks run, their actual outcomes, and any limitations.
- Migration, configuration, and credential names without secret values.
- Open defects, external dependencies, and the next concrete action.
