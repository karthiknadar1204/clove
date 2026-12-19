# Phase 02 — local calendar and saved links

Implementation is in Clove only. Phase 03 has not started. [Current status](../phase-status.json) and [verification.json](verification.json) record the acceptance gate; a controlled test backend is never counted as live EventKit evidence.

The user refined the quick-task design during this phase: [compact menu-bar interaction decision](menu-bar-design-update.md). Saving/editing links, search, event details, and onboarding now stay inside the popover. Preferences retain a companion window.

## Run

```bash
scripts/run.sh
```

Open Morrow from the menu bar. Choose Get started → Use Apple Calendar → Continue to Calendar permission. macOS calls the permission needed for reading an agenda **Full Access**. The explanation appears before the request. Denied or write-only access cannot power the agenda; saved links remain usable.

After allowing access, choose calendars. The app reads the accounts already configured in Apple Calendar. Direct Google/Microsoft/Zoom authorization is Phase 03 or later, separate from licensing.

The checked development artifact is `build/Phase02DerivedData/Build/Products/Debug/Morrow.app`. The normal build/run scripts rebuild the same source under `build/DerivedData`. Development builds are ad-hoc signed; release signing/notarization and compatibility qualification remain later work.

## What works

- EventKit full-access consent, denied/restricted/write-only explanations, reopening Calendar privacy settings, and rechecking access on app activation.
- Native Meetings, month/day browsing, Today reset, all-day date ranges, occurrence details, read-only labels, and local search.
- A real next-call summary independent of the browsed date, excluding all-day, hidden, canceled, and unselected events. Clock updates and EventKit-change notifications refresh the local read.
- Saved-link create/edit/remove, duplicate checking, HTTP(S) URL validation, provider labels, optional host labels, copying, and opening in the system default destination. Custom browser/profile routing remains Phase 04.
- Local links attached to an occurrence, per-occurrence hiding, and restoring hidden occurrences. These never mutate the remote event.
- SQLite snapshots, selected calendars, rooms, drafts, source failure state, and schema migrations. UserDefaults stores appearance, text size, title privacy, and onboarding preferences. No credentials exist in this phase; provider/license secrets remain reserved for Keychain in their owning phases.
- Redacted diagnostics with categories, counts, timestamps, and version. They omit event titles, attendees, meeting URLs, tokens, account identifiers, and local file paths.

A named room is a bookmark, not an event. Readable calendar permissions do not establish invitation-edit rights. In-app event creation, editing, cancellation, and Reminders mutations remain Phase 08; their controls explain that limit.

## Data correctness

`EventKitCalendarSource` owns its EKEventStore inside an actor. The SQLite connection has a separate actor owner. Only Sendable values cross those boundaries. Native objects and disk operations are not placed inside SwiftUI rendering.

An occurrence retains source, account, calendar, provider/local event ID, and original recurrence anchor. All-day anchors and spans retain date-only values and the exclusive provider end. Similar title and start time never prove duplication. Only an explicit fully qualified provider identity can merge records; writable source identity remains available. The EventKit adapter does not invent cross-provider identity mappings.

Fetching is bounded to the current near-term window and, when necessary, a separate browsed-month window. Browsing a distant month does not fetch every intervening year. Search only covers the loaded snapshots and bookmarks.

Snapshots are committed per source. A source failure preserves its last-good data and timestamp; a source with no previous success still has an explicit persisted failure. Source refresh generations and cancellation reject late data after a newer refresh or calendar-selection change.

A successful EventKit read means **read from Apple Calendar on this Mac**. It does not prove that iCloud, Google, or Exchange has completed its own remote synchronization. Disabling networking may leave EventKit's local read available; the app does not fabricate a network-failure state from that alone.

## Persistence and recovery

Runtime data normally lives in Application Support/Clove/Morrow. The database uses native SQLite with prepared parameters, a busy timeout, WAL, full synchronous commits, and restricted file permissions. It is local storage, without a cloud account database.

- Schema 1: sources, selected calendars, event snapshots, saved rooms.
- Schema 2: drafts, sync state, hidden occurrences, reminder-state storage, local event links.
- Schema 3: source failure records, including a first refresh failure without a successful snapshot.

Existing schemas are upgraded transactionally after a native SQLite backup. Tests cover versions 1 and 2, record survival, partial migration rollback, corruption, and a newer unsupported schema. Failed opens never silently replace or reset the database. The recovery UI offers retry and revealing the existing data files; retain the original and any pre-migration backup.

The reminder-state table is storage preparation, not a notification scheduler. No notification or Reminders permission is requested here.

## Verification

```bash
python3 scripts/verify_phase02.py
```

To run controlled UI tests and the approved gallery on an available unlocked desktop:

```bash
python3 scripts/verify_phase02.py --ui
```

The verifier checks pinned spec/skill hashes, phase boundaries, the 25 Phase 02 screen routes, domain/storage tests, Debug and universal Release builds, Calendar usage metadata, signing, and release exclusion of fixtures/test backends. Existing result bundles can be inspected with `--ui-result build/<name>.xcresult`.

The controlled UI suite tests onboarding before simulated consent, saved-link CRUD across restarts with Calendar denied, stale source retention, title privacy and calendar-selection persistence, search/detail/hide/restore, month navigation, and corruption recovery. A visible integration-test strip marks controlled data. Legacy gallery tests explicitly opt into fixtures. UI fixture databases use temporary runtime directories because the test runner is not granted Documents access; source, logs, results, and exported review artifacts stay in Clove.

Neither a fake permission response nor a compile is live EventKit proof. The remaining actual-macOS permission and read evidence is recorded separately below and in the verification report.

## Native EventKit check

A DEBUG-only read probe can inspect the actual macOS grant and write a **counts-only** report. It never requests access automatically or mutates calendar events. It exits after the report:

```bash
open -na "$PWD/build/Phase02DerivedData/Build/Products/Debug/Morrow.app" --args \
  --data-directory /tmp/clove-phase02-live-check \
  --eventkit-report /tmp/clove-phase02-native-read.json
```

Check that `backend` is `native_EventKit`, `permission` is `fullAccess`, and `native_read_completed` is true. A controlled backend is explicitly labeled and cannot satisfy that gate. Import a genuine report with `--native-report /tmp/clove-phase02-native-read.json` when running the verifier.

For the native permission recovery check, use a dedicated test calendar and keep personal event contents out of shared screenshots or reports. Exercise Don't Allow → saved links → System Settings/Privacy & Security/Calendars → enable Morrow → return and check the agenda. Only the account owner should choose system permission changes when the automation surface is unavailable. Test recurring, multi-day all-day, future, empty-day, same-title/time, and read-only cases on that calendar. Controlled and unit coverage for these cases is recorded separately from native coverage.

## Recorded outcomes (23 November 2026)

- **40 Swift Testing tests pass** in 8 suites, covering identity, dates, bounded ranges, URL validation, rooms/drafts, versions 1 and 2 migration, partial rollback, corruption, future schemas, source isolation, first-failure state, overlapping refreshes, hiding/restoring, local links, and diagnostic redaction.
- **All five Phase 02 UI scenarios pass** on the Mac, including the compact in-popover editor. The status-item/tab/pinning/Escape regression also passes.
- **Native EventKit read verified:** Full Access, 4 sources, 6 calendars, 17 occurrences, including recurring and read-only events. [Counts-only native report](native-eventkit-read.json). No calendar mutations were performed.
- Debug and universal Release builds, test-target compilation, ad-hoc signature, Calendar usage descriptions, release fixture isolation, 25 native Phase 02 routes, and pinned-input checks pass.
- The combined result bundle is **not fully green**: the development-gallery sweep stopped at an external macOS system dialog. The report preserves that failure separately from the five passing Phase 02 scenarios.

Actual macOS denial/restoration and a dedicated native test calendar with same-title/time and multi-day all-day cases remain manual. Native all-day coverage was not available in the fetched range. Controlled/unit coverage is not relabeled as native coverage. The phase therefore remains implemented with verification pending; Phase 03 stays not started.

App-only screenshots from passing controlled UI flows:

- [Compact saved-link editor](screenshots/phase02-local-room-editor.png)
- [Calendar permission explanation inside the popover](screenshots/phase02-calendar-explanation.png)
- [Calendar visibility preferences](screenshots/phase02-calendar-visibility.png)
- [Month browsing](screenshots/phase02-month-browsing.png)

## Remaining boundaries

No Neon, app signup/login, direct-provider OAuth, Dodo activation, website, domain, SEO, or release submission was added. Calendar writes and custom destination routing remain later work. The approved 64 screens and separately proposed 15 license states are preserved; `docs/spec/` is unchanged.

Phase 01's VoiceOver and physical monitor/Spaces qualification remains explicitly pending. Intel/macOS 14 runtime qualification and public distribution are not established by compiling both architectures.

No commit or push was requested. Current source and binary hashes identify the uncommitted artifact in the verification report. Stop here before Phase 03.

## API references

- [Apple EventKit access](https://developer.apple.com/documentation/eventkit/accessing-the-event-store) — consent and public event-store boundary.
- [EventKit access changes for macOS 14](https://developer.apple.com/documentation/technotes/tn3153-adopting-api-changes-for-eventkit-in-ios-macos-and-watchos) — full access versus write-only.
- [External calendar identifiers](https://developer.apple.com/documentation/eventkit/ekcalendaritem/calendaritemexternalidentifier) — provenance and recurring identity limitations.
- [NSHostingController sizing](https://developer.apple.com/documentation/swiftui/nshostingcontroller/sizingoptions) — explicit ownership of companion-window geometry.
- [SQLite online backup](https://sqlite.org/backup.html) and [transactions](https://sqlite.org/lang_transaction.html) — migration backup and rollback.
