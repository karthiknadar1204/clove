# Phase 06: Google Calendar and Meet

The user authorized Phase 06 on 24 November 2026. Work stays in Clove and stops before Phase 07. The approved violet 432-point menu-bar design controls quick tasks. Only Google Meet is supported. Dodo remains Test Mode with the approved Phase 05 policy. No app login, Neon service, customer backend, public website, public OAuth submission, or live sale is added.

## Chosen ownership

Shape A adds HTTP calls, Google sync, OAuth upgrades, and writes directly to ShellSession and LocalWorkspace. That duplicates credential access and makes retries depend on view lifetimes.

Shape B extends ProviderConnectionManager as the single credential/refresh owner. GoogleWorkspaceAPI implements trusted Google REST requests. GoogleWorkspaceService owns cursor/snapshot commits and durable creation operations in LocalStore. GoogleWorkspace presents safe state on the main actor. LocalWorkspace projects both direct Google and EventKit sources. Shape B is selected. Existing AppAuth and Keychain storage are reused.

Call sites are await service.sync(connectionID:windows:), await service.createMeet(connectionID:), await service.createEvent(draft:), and await service.reconcile(operationID:). New API methods never activate a Dodo license or introduce another Google token store.

## Permission choices

The initial connection still requests openid, email, calendar.calendarlist.readonly, and calendar.events.readonly. Meet creation separately requests meetings.space.created. The minimal Calendar writer requests calendar.events.owned and deliberately limits writes to owned calendars. Calendar permissions and provider responses remain authoritative; an owner access-role label alone does not guarantee that Google treats the user as the data owner. The full scheduling/recurrence/Reminders UI remains Phase 08.

Optional capabilities request a replacement consent grant for the same verified account, including retained read permissions. A denied optional capability never silently removes an existing read grant. No unsupported installed-app incremental-authorization claim is made. The requested and returned scopes remain distinct.

## Sync and duplicate prevention

Use unexpanded, unfiltered Events.list requests to maintain a change cursor. Their fields contain IDs and cursor metadata. A changed cursor stream triggers a separate bounded, expanded read for the displayed windows. This avoids mixing syncToken with the prohibited timeMin/timeMax parameters and avoids locally expanding recurrence rules. Commit the next cursor and complete display snapshot together. A 410 triggers a new initial cursor read while the last good visible snapshot is retained until the replacement succeeds.

Each calendar has its own direct-source identity and optimistic cache revision. A late reply cannot revive a disconnected account or overwrite newer selection/credentials. Google sources remain visible when Apple Calendar permission is denied. A failed EventKit refresh never marks Google sources as failed.

Cross-source event merging requires an explicit user-confirmed EventKit/Google calendar association, an equal iCalUID, and equal original occurrence start. Calendar names and event titles are not identity evidence. Both provider records and write identities survive merging. Uncertain matches stay separate.

## Durable operations

Write the draft and operation reference before a mutation. Calendar creation supplies a stable client-generated event ID and conference request ID. Timeout recovery reads that same event ID; an explicit retry keeps the ID. Edits use the saved event ID and ETag. Event saved, Meet conference pending/ready/failed, and invitation request acceptance are separate results. The UI never claims email delivery.

Meet spaces.create has no documented request ID or list-based lookup for a lost unnamed response. An interrupted result stays unknown and cannot be retried automatically. Creating a separate space requires an explicit acknowledgement and preserves the unknown record. No fake lookup, invitation, or calendar event is used to disguise instant-space creation.

## Acceptance gates

The user previously deferred Apple signing. Phase 03 and Phase 05 real Keychain probes failed with missing entitlement. Do all independent implementation and testing, repeat the native storage probe, and retain the real OAuth/calendar/Meet gate if signing is still unavailable. No plaintext or legacy Keychain fallback is allowed. Real provider consent, test invitations, and Google-side revocation need the account owner's participation at the relevant action. Public provider approval remains Phase 10.

## Primary references

- https://developers.google.com/identity/protocols/oauth2/native-app
- https://developers.google.com/workspace/calendar/api/auth
- https://developers.google.com/workspace/calendar/api/guides/sync
- https://developers.google.com/workspace/calendar/api/v3/reference/events/list
- https://developers.google.com/workspace/calendar/api/v3/reference/events/insert
- https://developers.google.com/workspace/calendar/api/v3/reference/events/patch
- https://developers.google.com/workspace/meet/api/reference/rest/v2/spaces/create
