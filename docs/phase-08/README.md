# Phase 08 — Scheduling and Apple Reminders

Status: Phase 08 functional implementation and acceptance are complete. Phase 09 has not started. Zoom and Microsoft remain deferred for the Google Meet-only release. Public approval and release qualification remain later work.

The approved violet 432-point popover contains all sixteen Phase 08 routes. Preferences keep their existing window. The original specification and prototype under `docs/spec/` remain unchanged.

## Execution and ownership

The selected design gives scheduling its own observable workspace and typed draft. Extending the older instant-creation workspace with every scheduling field would mix instant spaces, scheduling, conflict coverage, and operation recovery under one owner. Scheduling instead reuses the existing Google service, credential manager, SQLite store, and meeting opener.

Implementation units:

1. Pure recurrence, local-date resolution, bounded quick add, and conflict coverage with regression tests.
2. Google payloads, organizer and version checks, instance or series mutation scopes, durable cancellation, and conference-only recovery.
3. Compact native form, comparison, recurrence, review, conflict override, receipts, and recovery paths.
4. Public EventKit Calendar actions and separately authorized Apple Reminders.
5. Controlled UI tests, actual provider and native acceptance, universal Release build, and artifact verification.

Workers own disjoint domain/test, Apple adapter, and view files. The root owns provider mutations and integration. This checkout has an unborn Git history with the existing source uncommitted. Work stays here without creating a baseline commit or moving another agent's files into a separate checkout.

## Behavior

- Calendar destinations show their account. Google writes require an owned calendar, the appropriate grant, organizer identity, and a current event version.
- Instant Meet creation remains separate from Calendar scheduling and invitations.
- Review precedes every save. Cancellation has its own final confirmation and repeats the selected scope.
- Conflict checks read the requested interval across selected calendars without replacing the agenda cache. Missing, failed, or stale coverage cannot establish a free slot. Hidden events still count. Transparent and canceled events do not.
- Time-zone comparisons use the event date and show local dates. Missing or repeated local times require correction or an explicit choice.
- Daily, weekly, monthly, and yearly recurrence use bounded intervals, an explicit count or end date, and an occurrence preview. Unrepresentable existing rules are preserved through a provider fallback.
- Google supports individual occurrences and entire-series operations. Future-series splitting is not advertised. EventKit exposes occurrence changes where a full-series operation cannot be guaranteed through the public API.
- Google event creation, conference readiness, and invitation-send acceptance have separate outcomes. Email delivery is never inferred.
- A failed Meet request can be retried against the existing event. Unknown Calendar results are read back before a same-ID retry. Unknown native creates block blind repeats.
- SQLite retains drafts and operation identities. Provider tokens and the Dodo test license remain in Keychain. No app account, backend, live Dodo sale, domain, or Phase 09 notification feature is introduced.
- Apple Reminders has independent access, list selection, review, due date, priority, notes, supported recurrence, completion, and undo.

## Verification boundaries

Core and controlled UI evidence is recorded separately from actual Google, Calendar, and Reminders results. Prior public OAuth review, granular-scope-denial, physical hardware, and VoiceOver qualifications retain their own status. They do not imply that the already exercised Google development grants are unavailable.

Actual acceptance uses clearly labelled disposable data. Private calendar details, tokens, license keys, and screenshots stay out of Git. Local execution evidence goes under ignored `build/phase08/`.

## Final handoff

- Core suite passed: 182 tests in 25 suites; one opt-in real Dodo sandbox test was skipped. Licensing source and approved test policy are unchanged.
- Ten Phase 08 controlled UI scenarios passed, plus five retained Phase 06 regressions. The final focused four cover compact forms, exact time-zone dates/offsets, the full event lifecycle, pending Meet receipts, and restart recovery.
- Actual signed app: 22 Google checks, 16 native Calendar checks, four native Reminders checks, and ten scheduling-isolation checks passed. Google invitation acceptance and the invited Calendar copy were both observed. Email delivery is not asserted.
- Twenty-one additional native SDK/model round-trips passed without calendar access, including all-day dates, logical/physical identity separation, JSON restart and compatibility with earlier saved records.
- Signed Debug and universal arm64/x86_64 Release builds pass. Known development secrets are absent from nonignored repository files and the exact reviewed binaries. Release excludes developer fixtures and probes; its ad-hoc signature is for build verification.

Real Calendar testing found and corrected two platform-specific issues: time-zone assignment could turn an all-day event back into a timed event, and modern macOS returns an inclusive all-day end date. The reader and writer now translate that contract consistently. Native recurring exceptions can receive replacement physical IDs; the app retains their logical occurrence identity and persists Apple's actual identifiers separately for reload, version checks, cancellation and conflict exclusion.

Unknown Google writes are recovered from the durable journal even if a crash happened before the editor saved the new operation ID. Reconciliation cannot attach an unrelated recovered event to the active draft. Removing every guest has a visible confirmation and final review. A conference-only edit is not marked successful unless provider readback reflects its requested conference state.

All disposable Phase 08 Calendar events, including earlier failed-run leftovers, were cleaned. The clearly labelled Reminders test items are left completed. Actual account data, credentials, screenshots and raw result bundles stay under ignored local storage.

[Verification](verification.json) is the sanitized evidence record. [Native acceptance](native-acceptance.md) separates actual and controlled checks. [Reproduction commands](verify.md) describe the native menu tools and artifact checks. [Provider capabilities](provider-operation-matrix.md) records the supported scopes and limits.

The original ten UI scenarios remain. An additional isolation UI experiment failed three times in XCTest's startup accessibility tree before its feature assertions, despite a visible correct form. It was replaced with a native in-process boundary check using genuinely granted Calendar access as a positive control: four writable real calendars were available, while the controlled workspace exposed exactly its two synthetic Google choices and no native calendars. Failed experiments are preserved locally; their assertions were not counted as UI passes.

Reminders permission grant and CRUD were exercised against EventKit; denial and continued Calendar use were exercised in the controlled native UI. Live privacy-toggle, VoiceOver, physical displays/Spaces, Intel runtime and older-macOS qualification remain distinct from functional development acceptance. EventKit revision checks are best effort; its public API has no atomic ETag equivalent. Public Google review, reviewer recording, distribution signing/notarization and live sales are not claimed.

No commit or push was requested. This checkout still has an unborn Git history; source and evidence hashes identify the tested working files. Stop before Phase 09.
