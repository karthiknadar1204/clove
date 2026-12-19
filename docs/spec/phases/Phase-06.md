# Phase 06. Connect Google Calendar and Google Meet

[Master specification](../Morrow-Complete-Spec.md) · [Service setup](../Service-Access-and-SEO.md)

Status: **not started**. Dependencies: 05.

## Objective and user-visible result

Users can connect a work Google account independently, read its calendars, create a Meet link, and perform the writes supported by the granted permissions.

## Entry criteria

- Phase 05 has its completion evidence, or an independent prerequisite is explicitly tracked as pending.
- Existing working behavior remains usable. External review may continue separately, but an unapproved integration cannot be described as production-ready.

## Implementation sequence

1. Create the native provider OAuth client for direct provider access. Use a supported Desktop OAuth flow with the system browser, state, PKCE, and a loopback redirect on a random local port.
2. Enable the Calendar and Meet APIs needed by implemented features. Read the current scope definitions and request each permission when the user enables that capability.
3. Begin read access with calendar.calendarlist.readonly and calendar.events.readonly when sufficient. Escalate to calendar.events for supported shared-calendar writes, or a narrower owned-events scope if the product deliberately limits writes.
4. For direct instant Meet creation, use the documented meetings.space.created scope. Keep an instant meeting space separate from a scheduled calendar event and its conference data.
5. Implement account selection, refresh and revocation, calendar selection, pagination, sync cursors, invalid-cursor full resync, and last-good snapshots.
6. Implement a real minimal Google event create and edit path for scope verification. Preserve provider event IDs, permission errors, conference status, and the draft after failure.
7. Prevent duplication when the same Google calendar is also visible through EventKit. Retain both source identities where needed for a writable operation.
8. Record a complete OAuth demonstration for every requested sensitive capability. Prepare scope justifications and the review package. Submit during phase 10 after the public website and domain requirements are ready.
9. Complete development testing with eligible test accounts. Track brand verification, production publishing, sensitive-scope approval, and the public OAuth flow as later release checks.

## Technical requirements and boundaries

- Provider refresh tokens stay in the user's Keychain. No app backend stores customers' calendar refresh tokens for this desktop feature set.
- Each connection identifies its account and capabilities. Denied write permission preserves read and join behavior wherever the remaining grant permits it.
- For Calendar writes, event creation, conference readiness, and invitation send requests are separate observable outcomes. Never claim that invitees received an email.
- Only a proved, configured, and approved scope set can be advertised as publicly available. Testing-mode limits and Workspace admin restrictions are real error cases.
- Dodo licensing and Google provider access are independent. The purchase email does not need to match a connected calendar account.

## Acceptance criteria

- Use a key bought with one email and connect a different Google calendar account. License activation and provider identity remain independent across restart.
- Cancel consent, deny a scope, revoke a grant, and reconnect. Drafts and other connected sources survive.
- Load more than one response page, handle a cleared sync cursor, and show changed or canceled recurring occurrences.
- Create one Meet space without invitations, then create one test calendar event with a conference and a test guest through the appropriate API.
- Force a create timeout. Reconcile the operation before retrying so the provider receives only one logical event.
- Record development results and the prepared review package. Public approval and the non-test-account flow remain explicit phase 10 release dependencies.

## Approved screens completed in this phase

| Screen ID | Name | Required behavior |
| --- | --- | --- |
| `instant` | Start an instant call | Select provider and host account, create once, then choose Copy or Open. This flow sends no event invitations. |
| `generating` | Creating a meeting | The create button stays disabled until a definite outcome. Preview controls below represent provider outcomes. |
| `created` | Link created | The link can be copied without launching a browser. Saving a room is an explicit choice. |
| `creation-error` | Creation failure | Reconnect for an expired grant, choose another provider, or return to the draft. A timeout is reconciled before retry. |

## External inputs and ownership

- Google development project access, test calendars, test users, and API enablement. Domain ownership and public review are later phase 10 prerequisites.

The implementation agent prepares and verifies the technical work within the authorized task. Account owners handle any required MFA, binding agreements, business verification, or provider decisions. Required release or financial authorization is obtained at the relevant action after the result is concrete.

## Deliverables and completion evidence

- Google scope and client register
- Multi-account demo
- Prepared verification package
- Development results and deferred public-review status

## Exit gate

The user-visible result and acceptance criteria have recorded evidence. A compile, a mock response, or a successful deployment alone does not complete this phase. Record unresolved defects and external review status.

## Handoff record

- Source revision and build or deployment tested.
- Implemented behavior and screenshots or a short demonstration.
- Checks run, their actual outcomes, and any limitations.
- Migration, configuration, and credential names without secret values.
- Open defects, external dependencies, and the next concrete action.
