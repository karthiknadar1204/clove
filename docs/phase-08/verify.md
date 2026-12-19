# Verify Phase 08

Run from this Clove checkout. Keep the desktop unlocked and available for UI tests. Run UI drivers serially; native acceptance and controlled UI tests must not compete for the same app.

## Core behavior

```bash
CLANG_MODULE_CACHE_PATH=/private/tmp/clove-phase08-core-cache \
SWIFTPM_MODULECACHE_OVERRIDE=/private/tmp/clove-phase08-core-cache \
swift test --package-path Packages/MorrowCore \
  --scratch-path build/phase08-core-final
```

The recorded final run is `build/phase08/core-tests-final.log`. It covers recurrence, DST gaps/folds, all-day bounds, midnight spans, quick-add ambiguity, conflict coverage, provider rights/versions, reviewed guests, unknown writes, conference repair, and SQLite restart recovery. The separate real Dodo test is opt-in; Phase 08 preserves the already verified sandbox licensing implementation.

## Signed app and native UI

```bash
xcodebuild -project Morrow.xcodeproj -scheme Morrow \
  -configuration Debug -derivedDataPath build/Phase08Views \
  -destination 'platform=macOS' build-for-testing
```

Run `Phase08SchedulingUITests`, `Phase08AppleUITests`, and the remaining five `Phase06UITests` with parallel testing disabled. Use the exact recorded commands under `build/phase08-resumed-full-ui-command.txt` and the final focused command listed in the handoff. XCTest results, rather than the last line of a resumed log, establish each case's result. Preserve earlier failed attempts when a later run supersedes them.

The two earlier minimal schedule-composer Phase 06 cases were replaced by the full Phase 08 scheduling lifecycle tests. The five instant Meet, direct agenda, consent and denial regressions remain.

## Actual Google, Calendar and Reminders

Launch the signed native application normally. The DEBUG-only **Development** menu is unavailable in previews, controlled fixtures, and an unlicensed app. Its explicitly named disposable tests do not run automatically.

1. **Write read-only native permission report** checks the actual app's permission context. It does not request permission.
2. **Run disposable native Calendar tests** uses a writable Calendar source. If access is missing, it opens the normal Calendar permission screen. The owner handles macOS's choice, then runs the test again. The probe creates, reloads, edits, conflict-checks and deletes labelled test events; tests all-day dates, existing Meet-link removal, and recurring occurrence changes; then cleans up its own events.
3. **Run disposable native Reminders tests** requires separately granted Reminders access. It creates a labelled test reminder, completes it, undoes completion on the same ID, and leaves it completed.
4. **Run disposable Google scheduling and guest tests** uses the connected owned-calendar account and the separately connected read-only test account as guest. Both are existing approved development accounts. It checks recurrence across DST, instance/series changes, version rejection, future conflicts, all-day events, conference addition to the same event, invitation acceptance and persisted guest evidence. It cleans its events and restores the prior saved Google draft.

5. **Check scheduling fixture isolation** runs the actual scheduling classes with synthetic providers inside the normally launched app. It requires a real writable Calendar positive control, then verifies exactly two fixture Google choices, no native Calendar choices/cache/mutations, and removal of its temporary directory. This checks the access boundary without depending on XCTest startup accessibility.

Reports stay under `build/phase08/`: `native-permissions-ui.json`, `native-calendar-ui.json`, `native-reminders-ui-probe.json`, `native-google-ui.json`, and `native-scheduling-isolation.json`. No calendar contents, tokens, keys, account addresses or meeting URLs are copied into committed acceptance records. Private screenshots remain ignored.

A shell-launched process may have a different macOS permission responsibility context. Retain its failed diagnostic report, but test actual native behavior in the normally launched app. Do not reset privacy settings or infer access from a successful compile.

The guest probe queries the nonempty event UID through the guest connection, includes hidden invitations, and checks organizer and self-attendee identity. Missing observation stays false after a bounded wait. It does not RSVP, change the guest's settings, assert email delivery, or promise normal Calendar visibility.

## Release and credential exclusion

```bash
xcodebuild -project Morrow.xcodeproj -scheme Morrow \
  -configuration Release -derivedDataPath build/Phase08Release \
  -destination 'generic/platform=macOS' ARCHS='arm64 x86_64' ONLY_ACTIVE_ARCH=NO build

python3 scripts/check_local_secret_exclusion.py \
  --output build/phase08/secret-scan.json \
  --debug-app build/Phase08Views/Build/Products/Debug/Morrow.app \
  --release-app build/Phase08Release/Build/Products/Release/Morrow.app
```

The secret scanner privately captures the approved Dodo test CLI response. It prints only a sanitized result and hashes the exact binaries scanned. Do not print raw license-list output.

Run `scripts/verify_phase08.py` with the exact passing core log, selected result bundles, actual native reports, and these app paths. The final handoff records that complete command. It checks the unchanged 34 approved inputs and 18 licensing files, all sixteen compact routes, signatures, universal architectures, Release fixture exclusion, native results and exact-artifact credential exclusion.

Phase 08 functional acceptance is separate from inherited release qualifications: public Google review, a live granular-scope-denial demonstration, reviewer recording, VoiceOver, physical display/Spaces checks, Intel runtime and older macOS. Release remains ad-hoc signed for build verification; distribution signing and notarization are later work. Phase 09 remains unstarted.

## Recorded final aggregation

```bash
python3 scripts/verify_phase08.py \
  --core-log build/phase08/core-tests-final.log \
  --ui-result build/phase08-resumed-full-ui.xcresult \
  --ui-result build/phase08-final-focused-ui.xcresult \
  --ui-result build/phase08-native-calendar-isolation-ui.xcresult \
  --ui-result build/phase08-native-calendar-isolation-rerun.xcresult \
  --ui-result build/phase08-native-calendar-isolation-observed-ui.xcresult
```

The first two bundles establish passes for the ten required Phase 08 UI scenarios and five prior regressions. The additional three preserve failed experiments for the retired isolation UI case. Its native boundary replacement must independently pass; those failures are never counted as UI passes. The report selects each retained scenario's latest actual result.

The final core result is 182 tests in 25 suites, with one opt-in Dodo sandbox test skipped. Native SDK/model checks additionally passed 21 no-data-access round-trips in `scripts/check_native_event_dates.swift`. The output is recorded in `build/phase08/native-event-dates-check.log`. Build the SDK harness against the current core module and static library with the command below.


```bash
xcrun swiftc -parse-as-library \
  -module-cache-path build/phase08/swift-module-cache \
  -I build/phase08-core-final/debug -I Packages/MorrowCore/Sources/CSQLite \
  -L build/phase08-core-final/debug -lMorrowCore -lsqlite3 \
  Sources/Morrow/AppleScheduling/AppleCalendarActions.swift \
  Sources/Morrow/AppleScheduling/AppleEventDetails.swift \
  Sources/Morrow/AppleScheduling/AppleRecurrence.swift \
  scripts/check_native_event_dates.swift -o build/phase08/native-event-dates-check
build/phase08/native-event-dates-check
```
