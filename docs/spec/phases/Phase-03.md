# Phase 03. Build local provider connections and authorization

[Master specification](../Morrow-Complete-Spec.md) · [Service setup](../Service-Access-and-SEO.md)

Status: **not started**. Dependencies: 02.

## Objective and user-visible result

A user connects a calendar provider directly, with tokens in Keychain and no Morrow account.

## Entry criteria

- Phase 02 has its completion evidence, or an independent prerequisite is explicitly tracked as pending.
- Existing working behavior remains usable. External review may continue separately, but an unapproved integration cannot be described as production-ready.

## Implementation sequence

1. Define source connection identity, granted capabilities, selected calendars, token references, health, and pending authorization state separately from licensing.
2. Implement system-browser OAuth with an audited native library, state, PKCE where supported, a bounded callback listener, cancellation, and clear retry behavior.
3. Start with a real Google Calendar test connection. Use the supported Desktop client and loopback redirect. Request only the scopes required for the implemented calendar features.
4. Read a stable provider account identity for source labels. Multiple connections remain separate. A checkout email or license key never selects or silently changes a calendar account.
5. Store provider tokens in Keychain. Rotate refreshed tokens safely, handle persistence errors, and prevent old authorization or refresh results from overwriting a new connection.
6. Implement account listing, reconnect, local disconnect, and explicit upstream revocation where supported. Retain other sources, rooms, drafts, and the last good cache.
7. Prepare development client registrations and test-user access. Record the data disclosure needed for later public provider verification. No basic app-login client or auth backend is required.

## Technical requirements and boundaries

- The approved auth screen is provider authorization. It is not a customer signup or purchase-owner session.
- Use public installed-app clients and supported redirects. Never place confidential client secrets or merchant API keys in the Mac binary.
- Request provider identity scopes only if needed for that integration. An identity used to label a calendar connection does not create a Morrow account.
- Purchase and licensing state is independent of provider tokens. Disconnecting a provider does not deactivate the product license.
- Public provider approval remains a phase 10 dependency. Eligible test-account flows are sufficient for this development phase.

## Acceptance criteria

- Connect a real test calendar and restore the connection after restarting the app without any app-login screen.
- Cancel consent, reject an invalid state or callback, deny a requested capability, and recover from revoked or expired access.
- Connect more than one provider identity without replacing the original connection or mixing calendars.
- Disconnect one source and confirm that other sources, saved rooms, and drafts remain intact.
- Verify provider tokens are in Keychain and absent from logs, exported diagnostics, and plain-text settings.

## Approved screens completed in this phase

| Screen ID | Name | Required behavior |
| --- | --- | --- |
| `provider-picker` | Connect a provider | Each provider connection uses the browser OAuth flow. Microsoft creation requires a supported work/school account. |
| `auth` | Browser authorization | Returning from the browser completes the account connection. A canceled flow returns here with an explanation. |
| `accounts` | Account management | Show source, capabilities, and reauthorization status. Disconnect affects the local connection, not provider events. |
| `reconnect` | Reconnect or admin approval | Differentiate an expired grant from an organization restriction. Preserve the original account identity. |
| `disconnect` | Disconnect a source | Removing a local connection leaves remote calendar events intact. Provider revocation is an explicit separate action. |

## External inputs and ownership

- Google development project, supported native OAuth client, eligible test accounts, and a test calendar. No app database or app-auth service.

The implementation agent prepares and verifies the technical work within the authorized task. Account owners handle any required MFA, binding agreements, business verification, or provider decisions. Required release or financial authorization is obtained at the relevant action after the result is concrete.

## Deliverables and completion evidence

- Real provider connection demo
- Native OAuth and Keychain checks
- Connection and permission recovery evidence
- Development client and scope register

## Exit gate

The user-visible result and acceptance criteria have recorded evidence. A compile, a mock response, or a successful deployment alone does not complete this phase. Record unresolved defects and external review status.

## Handoff record

- Source revision and build or deployment tested.
- Implemented behavior and screenshots or a short demonstration.
- Checks run, their actual outcomes, and any limitations.
- Migration, configuration, and credential names without secret values.
- Open defects, external dependencies, and the next concrete action.
