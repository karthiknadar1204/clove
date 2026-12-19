# Phase 00. Fix the product contract and prepare development access

[Master specification](../Morrow-Complete-Spec.md) · [Service setup](../Service-Access-and-SEO.md)

Status: **not started**. Dependencies: approved product and design context.

## Objective and user-visible result

The native scope and license-key decision are recorded. Website, domain, and App Store work remain later tasks.

## Entry criteria

- The approved scope and this phase's external inputs are available.

## Implementation sequence

1. Record the working product name, development bundle ID, supported hardware targets, and available local tools. Morrow remains a working name.
2. Keep the approved violet menu-bar design and all 64 calendar, meeting, settings, and recovery screens. Provider authorization is still required for connected services.
3. Record the confirmed $9 one-time price, Dodo-managed license keys, and no app signup or cloud profile database. Keep local SQLite, Keychain, and UserDefaults.
4. Record proposed activation and offline policies. Two active Macs and a 30-day network-failure grace period are recommendations, not approved commercial terms. Resolve them, trial behavior, and update rights before licensing copy is finalized.
5. Record the intended user benefit and the overlapping alternatives. Original interaction design and working user value must support later differentiation claims.
6. Inventory developer access for Google, Zoom, Microsoft, Dodo test mode, and Apple signing when their phases need it. Do not provision a cloud database or an app-auth service.
7. Keep one shared brand domain with separate app pages as the later website strategy. Domain purchase, production provider review, live sales, and App Store submission do not block the native foundation.
8. Preserve applicable licenses, notices, and provenance for reused code and assets. Keep the approved prototype and original research unchanged.

## Technical requirements and boundaries

- Dodo is the source of license status and activation limits. The app stores a key, its activation instance, and a minimal validation cache locally.
- There is no Morrow account, profile, account session, purchase database, custom license server, or custom signed receipt in this architecture.
- Provider OAuth connections belong to calendar and meeting features. Removing app login does not remove their scopes, consent, or production approval requirements.
- Basic licensing uses Dodo-hosted payment links, automatic License Key fulfillment, and public licensing endpoints. Merchant API keys remain in trusted operator tools only.
- Direct distribution is the first licensing design. A later Mac App Store release requires a separate store-compatible payment and update assessment.

## Acceptance criteria

- The product contract distinguishes confirmed architecture from unresolved commercial policies.
- Native development can start without a domain, public website, or app-account registration.
- The initial differentiation brief names the intended user benefit and the evidence still needed, without promising approval or uniqueness.
- The access inventory identifies the required environments and permissions without containing secrets.

## UI integration

This phase extends the existing screens and shared services. It does not introduce a separate dashboard or replace the approved menu-bar navigation.

## External inputs and ownership

- Approved UI and local development tools. Provider accounts and Dodo test access are checked only when their implementation phases need them.

The implementation agent prepares and verifies the technical work within the authorized task. Account owners handle any required MFA, binding agreements, business verification, or provider decisions. Required release or financial authorization is obtained at the relevant action after the result is concrete.

## Deliverables and completion evidence

- Product and architecture decision
- Development access inventory
- Commercial-policy decisions to resolve
- Source-license register

## Exit gate

The user-visible result and acceptance criteria have recorded evidence. A compile, a mock response, or a successful deployment alone does not complete this phase. Record unresolved defects and external review status.

## Handoff record

- Source revision and build or deployment tested.
- Implemented behavior and screenshots or a short demonstration.
- Checks run, their actual outcomes, and any limitations.
- Migration, configuration, and credential names without secret values.
- Open defects, external dependencies, and the next concrete action.
