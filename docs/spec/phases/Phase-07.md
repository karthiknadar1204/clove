# Phase 07. Add Zoom and Microsoft without mixing their limits

[Master specification](../Morrow-Complete-Spec.md) · [Service setup](../Service-Access-and-SEO.md)

Status: **not started**. Dependencies: 06.

## Objective and user-visible result

Zoom and supported Microsoft work or school accounts can host calls, with explicit provider capabilities and recovery states.

## Entry criteria

- Phase 06 has its completion evidence, or an independent prerequisite is explicitly tracked as pending.
- Existing working behavior remains usable. External review may continue separately, but an unapproved integration cannot be described as production-ready.

## Implementation sequence

1. Add Zoom first, finish its provider checks, and then add Microsoft. Share the domain model, not assumptions about provider permissions.
2. Register Zoom's supported Public Client OAuth with PKCE and its separate public client ID. Use the required user-level scopes and direct token, refresh, and revoke operations without a client secret. Request external distribution approval where required.
3. Implement Zoom account identity, token rotation, instant meeting creation, joining links, expiry, and reconnect behavior. A hosted-meetings list is not a user's complete calendar.
4. Register the Microsoft native app in Entra and use the provider-supported public-client flow. Add delegated Graph permissions only for the implemented calendar and Teams actions.
5. Restrict standalone Teams online-meeting creation to supported work or school accounts. Account licensing, tenant policy, and admin consent can still block an otherwise valid sign-in.
6. Keep Outlook calendar events separate from standalone onlineMeeting objects. Use a calendar event API when the feature promises calendar scheduling and invitations.
7. Represent supported calendar and conference-provider pairs explicitly. For a Zoom link inside a Google calendar event, record both operations and recover each independently.
8. Add provider-specific help text, admin-restriction errors, revoke and disconnect handling, and direct-provider fallbacks.

## Technical requirements and boundaries

- A provider adapter declares read, create, edit, delete, recurring-scope, invitation, and conference capabilities. The UI uses those capabilities.
- Standalone conference creation does not schedule an event or send invitations.
- A partially successful cross-provider operation retains the event and conference identities. Retrying does not create another room or event.
- Use Zoom's documented public-client PKCE and Microsoft's supported native public-client flow. Public IDs may ship. Confidential secrets do not. If a requested capability cannot use a secure native flow, record a separate architecture decision rather than adding an app-account backend implicitly.

## Acceptance criteria

- Create and open a Zoom test meeting. Revoke the grant and repair it without affecting a Google connection.
- Create a Teams test meeting with an eligible account. Check personal-account rejection, tenant denial, and missing-consent messages.
- Create an Outlook test calendar event through the calendar API and inspect the actual event and conference outcomes.
- Interrupt a two-provider write after one operation succeeds. Retry only the incomplete operation or offer a deliberate cleanup.
- Check provider pagination, refresh-token replacement, rate-limit handling, and account-scoped diagnostics.
- Confirm developer-portal and distribution status before calling either integration production-ready.

## UI integration

This phase extends the existing screens and shared services. It does not introduce a separate dashboard or replace the approved menu-bar navigation.

## External inputs and ownership

- Zoom developer account, Microsoft tenant and test accounts, and any required admin or distribution review. No blanket organization permissions are assumed.

The implementation agent prepares and verifies the technical work within the authorized task. Account owners handle any required MFA, binding agreements, business verification, or provider decisions. Required release or financial authorization is obtained at the relevant action after the result is concrete.

## Deliverables and completion evidence

- Per-provider capability matrix
- Zoom and Microsoft live-test recordings
- Provider distribution-status register

## Exit gate

The user-visible result and acceptance criteria have recorded evidence. A compile, a mock response, or a successful deployment alone does not complete this phase. Record unresolved defects and external review status.

## Handoff record

- Source revision and build or deployment tested.
- Implemented behavior and screenshots or a short demonstration.
- Checks run, their actual outcomes, and any limitations.
- Migration, configuration, and credential names without secret values.
- Open defects, external dependencies, and the next concrete action.
