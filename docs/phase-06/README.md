# Phase 06 handoff

Phase 06 implements direct Google Calendar sync and Google Meet creation in the approved violet menu-bar app. Work stays in Clove. Phase 07 is not started. Development signing, native Keychain, and real Google read authorization/restart are verified. Full phase acceptance awaits the additional permissions and remaining real-provider checks.

## Implemented behavior

- Account-bound direct calendar reads work independently of Apple Calendar permission. The agenda supports selected calendars from multiple Google connections.
- Paginated change cursors and bounded expanded event reads are separate requests. Complete snapshots and cursors commit together. A rejected cursor triggers a full refresh; failed reads retain the last-good cache.
- EventKit and direct Google occurrences merge only after an explicit calendar association and matching iCalUID/original occurrence identity. Both source records are retained. Equal titles and times alone never establish a match.
- **Start a call** creates an instant Meet space in the compact popover. **Copy**, **Open**, and **Save as a room** are explicit actions. This path creates no Calendar event or invitation.
- The minimal Calendar form creates a timed event with Meet on an owned calendar. It reviews dates, time zone, and guests before writing. Invitation requests require confirmation. The result distinguishes event creation, conference readiness, and invitation-request acceptance; it never claims email delivery.
- Created timed events can have their title and time edited. The editor reloads the latest event and uses its version tag. Guest changes, recurrence, all-day editing, shared-calendar writes, and general agenda editing remain for later scope.
- SQLite retains draft and write identities across process restart. An interrupted request stays uncertain. Calendar reconciliation checks the same event ID; an explicit insert retry reuses the same event and conference request IDs. A lost unnamed Meet-space response has no documented lookup and is never blindly retried.
- Optional creation/editing permissions use explicit replacement consent for the chosen account. A failed optional upgrade retains the previous working read connection.

The previous Dodo Test Mode policy remains $9 once, no expiry, two active Macs, and 30-day offline grace. Google authorization remains independent of licensing. No app login, Neon service, customer backend, public website, live sale, or other conference provider was added.

## Verification and limits

Verification passes for 127 local core tests, seven Google UI scenarios, four prior-phase UI regressions, and Debug/universal Release builds. One opt-in real Dodo test is skipped in the normal 128-test core suite. The new draft-preservation test runs with two inputs. The machine-readable [verification record](verification.json) contains source/build hashes and actual checks. [Verification commands](verify.md) reproduce the controlled suite and describe the remaining signed-client checks.

Core coverage includes pagination, 410 recovery with an empty replacement, cancellation/recurrence identities, late replies after deselection/disconnect, failed snapshot preservation, missing optional permissions, durable unknown results, same-ID reconciliation/retry, conditional edits, draft origin across restart, migrations, and explicit source association. HTTP tests inspect the exact endpoints, fields, permission/quota/conflict errors, and invitation parameters.

The native UI scenarios exercise instant creation/copy/explicit room saving, two Google agendas with Apple Calendar denied, optional permission upgrade, an uncertain Meet response, a timed-out Calendar insert followed by reconciliation/editing, pending conference readiness, and refused writes. Existing saved-link, authorization, routing, and checkout flows are checked separately. These use a synthetic Google server and volatile credentials, with an explicit controlled-data footer.

The Calendar and Meet APIs are enabled, and all six consent-screen scope declarations are saved in the dedicated development project, which remains in Testing. API enablement is a real Cloud operation; it is not proof of calendar consent or successful meeting creation. [The scope register](google-scope-register.md) and [review package](google-review-package.md) prepare the later submission. A complete real reviewer demonstration is still pending; initial real Google consent/read/restart is now verified.

The [native follow-up](native-acceptance.md) resolves development signing, the Keychain error, and the Google test-user access error. Both real Google accounts and four calendars refresh after restart. Actual Meet creation, a Calendar event with a ready conference and a reviewed guest, title editing, forced token refresh, secondary-account revocation/reconnection, and lost-insert-response reconciliation pass. The edited event retains its ID and Meet link, and its invited copy appears in the guest account's calendar. Email delivery is not inferred. The real Dodo sandbox license remains active without a bypass, independently of Google identity.

The reviewer recording and a live granular-scope-denial check remain pending. Controlled denial tests pass, and real cancellation and wrong-account rejection preserve the existing connections. VoiceOver, physical sleep/wake, other displays/Spaces, Intel execution, and macOS 14 runtime qualification retain their manual release status.

## Storage and source record

SQLite schema 6 adds `google_calendar_cache`, `google_operations`, and `google_associations`. The migration preserves rooms, existing drafts, provider connections, selected sources, and last-good snapshots. Successful event results and their resumable draft identity commit together. Provider tokens continue to use the existing Keychain actor; SQLite contains no access/refresh-token fields.

Core REST, sync, operation, and association types live under `Packages/MorrowCore/Sources/MorrowCore/Google/`. Native presentation lives under `Sources/Morrow/Google/`. Existing provider, agenda, lifecycle, and shell owners are extended rather than replaced. [The architecture decision](scope-and-architecture.md) records that ownership.

The checkout has no initial commit, so source/build hashes identify the tested revision. No commit or push was requested. The approved `docs/spec/` snapshot remains unchanged. Local logs, result bundles, and screenshots stay ignored because desktop evidence can contain unrelated content.

The next action is completing the additional Google permission consent and then the creation/edit/invitation checks. No Phase 07 implementation is included.
