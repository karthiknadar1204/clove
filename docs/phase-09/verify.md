# Verify Phase 09

Run from the Clove checkout. Keep one Morrow test instance running at a time. Preserve raw results under ignored `build/phase09`; never commit Google credentials, license keys, private calendar data or screenshots.

## Domain and native adapters

```bash
swift test --package-path Packages/MorrowCore --scratch-path build/phase09-core
```

The recorded complete run is `build/phase09-core-full.log`: 212 tests, including 30 attention cases. The existing opt-in Dodo acceptance test is not a new live sale.

The native adapter harness compiles the five adapter files together with its script:

```bash
xcrun swiftc -parse-as-library -swift-version 6 -strict-concurrency=complete \
  -module-cache-path build/phase09/native-module-cache \
  -target arm64-apple-macos14.0 \
  Sources/Morrow/AttentionNative/NativeMeetingNotificationModels.swift \
  Sources/Morrow/AttentionNative/NativeMeetingNotificationPayload.swift \
  Sources/Morrow/AttentionNative/NativeMeetingNotificationClient.swift \
  Sources/Morrow/AttentionNative/ControlledMeetingNotificationClient.swift \
  Sources/Morrow/AttentionNative/NativeLoginItemClient.swift \
  scripts/check_native_attention.swift -D DEBUG -o build/phase09/native-adapter-check
build/phase09/native-adapter-check
```

This harness has 40 checks. Do not include the full-screen controller or native acceptance probes in this standalone compilation; they depend on the app target.

## Signed app and UI

```bash
xcodebuild -project Morrow.xcodeproj -scheme Morrow -configuration Debug \
  -derivedDataPath build/Phase09Signed -destination 'platform=macOS' build-for-testing

xcodebuild -project Morrow.xcodeproj -scheme Morrow -configuration Release \
  -derivedDataPath build/Phase09Release -destination 'generic/platform=macOS' \
  ARCHS='arm64 x86_64' ONLY_ACTIVE_ARCH=NO build
```

Run XCTest serially on an available unlocked desktop, using the produced `.xctestrun` with `test-without-building`. See `ui-verification.md` for actual passed cases and saved startup failures. The compact tests retain their assertions; they are not treated as passing when XCTest exposes menus only.

## Actual OS and provider checks

The normally launched development-signed app's Development menu provides the disposable native notification test and reversible login registration test. Notification permission must already be granted by the owner; the notification probe does not prompt or bypass Focus. The login probe preserves an existing enabled registration and otherwise registers/unregisters the test app.

The actual Google/notification/browser pipeline uses existing paid-test licensing, an authorized owned Google calendar with Meet support and granted notification permission:

```bash
open -n -W build/Phase09Signed/Build/Products/Debug/Morrow.app --args \
  --phase09-live-meeting-probe "$PWD/build/phase09/live-meeting.json"
```

This check creates one clearly labelled no-guest event, isolates automatic actions to that occurrence, waits for its scheduled start, observes native delivery and one real browser handoff, rereads twice, then deletes the event and restores preferences and the draft. It does not enter the call or grant camera/microphone access. A passing report requires all 22 checks, including cleanup, to be true.

The controlled coordinator mode instead uses temporary local data, a license fixture, controlled notification permission and a controlled browser launcher. Its 21 checks exercise actual app coordination and SQLite without remote changes:

```bash
open -n -W build/Phase09Signed/Build/Products/Debug/Morrow.app --args \
  --phase09-test-backend --license-unlocked-fixture --local-test-backend --skip-onboarding \
  --data-directory "$PWD/build/phase09/new-empty-coordinator-data" \
  --phase09-coordinator-probe "$PWD/build/phase09/coordinator.json"
```

Use a new empty data directory for each coordinator acceptance run. The baseline assertions intentionally expect no prior claims or enabled automation.

## Consolidate evidence

```bash
python3 scripts/check_local_secret_exclusion.py \
  --output build/phase09/secret-scan.json \
  --debug-app build/Phase09Signed/Build/Products/Debug/Morrow.app \
  --release-app build/Phase09Release/Build/Products/Release/Morrow.app

python3 scripts/verify_phase09.py \
  --ui-result build/phase09/preferences-ui.xcresult \
  --ui-result build/phase09/full-screen-ui.xcresult \
  --ui-result build/phase09/attention-six-ui.xcresult \
  --ui-result build/phase09/attention-final-ui.xcresult
```

The verifier needs host signing-trust access. A sandbox trust-service failure is not a successful signature check. It writes `docs/phase-09/verification.json`, verifies the exact build signatures/architectures, compares approved input/licensing hashes and retains pending checks. Exit zero means no recorded implementation gate failed; it does not mean pending qualifications passed.

The idle observer samples an already running app without changing it:

```bash
python3 scripts/measure_phase09_idle.py --pid ACTUAL_MORROW_PID --duration 45 \
  --configuration Debug --workload 'Describe actual visible windows, calendars and alert settings' \
  --output build/phase09/idle.json
```

Record the workload, configuration, host load and limitations. One process-CPU observation does not establish battery impact or an optimization.

## Physical checks still required

On appropriate hardware, test owner-controlled lock/unlock and sleep/wake near one meeting, private-title behavior under the owner's lock-screen settings, Escape/Return and focus restoration with VoiceOver, reduced motion, a full-screen foreground app, other Spaces and a second physical display. Confirm one alert/open after each applicable transition, cancel the disposable event, and restore preferences. Measure battery behavior over a representative session before making a battery claim. No Phase 10 work is authorized by running these checks.
