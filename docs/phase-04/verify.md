# Verify Phase 04

Run commands from the Clove checkout. Quit any existing Morrow test instance before native UI tests. Keep the desktop available and unlocked. Use a fresh result-bundle path on each run.

## Run the native UI scenarios

```sh
xcodebuild -project Morrow.xcodeproj -scheme Morrow -configuration Debug \
	-derivedDataPath build/Phase04DerivedData -destination 'platform=macOS' \
	-parallel-testing-enabled NO -test-timeouts-enabled YES \
	-maximum-test-execution-time-allowance 150 \
	-only-testing:MorrowUITests/Phase04UITests \
	-only-testing:MorrowUITests/Phase02UITests/testSavedLinksCreateRestartEditDeleteWithCalendarDenied \
	-only-testing:MorrowUITests/Phase02UITests/testSearchDetailsHideRestoreAndMonthNavigation \
	-only-testing:MorrowUITests/Phase03UITests/testCancelAuthorizationKeepsEmptyAccountsAndStaysInPopover \
	-only-testing:MorrowUITests/Phase03UITests/testWrongAccountReconnectPreservesOriginalConnection \
	-resultBundlePath build/Phase04-Next-UI.xcresult test
```

The nine scenarios must pass. Controlled browser adapters never contact Google. The test label distinguishes controlled Calendar data from real EventKit reads.

## Run the native API probe

```sh
mkdir -p build/phase04
build/Phase04DerivedData/Build/Products/Debug/Morrow.app/Contents/MacOS/Morrow \
	--local-test-backend --skip-onboarding \
	--data-directory "$PWD/build/phase04/native-probe-data" \
	--meeting-probe "$PWD/build/phase04/native-probe.json"
```

The report must contain eleven passing checks. The probe uses disposable native hotkey registrations and removes them before exit. The wake notifications are synthetic.

## Check an actual browser route

The next command opens a public Google Meet sample URL in Chrome. It does not join a call. Use safari, system, or profile as the argument to check the other routes. The profile option reads local Chrome profile names and selects an available profile. Do not approve camera, microphone, or new account permissions for this check.

```sh
build/Phase04DerivedData/Build/Products/Debug/Morrow.app/Contents/MacOS/Morrow \
	--local-test-backend --skip-onboarding \
	--data-directory "$PWD/build/phase04/browser-probe-data" \
	--browser-route-probe chrome "$PWD/build/phase04/browser-chrome.json"
```

Confirm that the intended browser displays the sample URL or its Google error page. Record the observed result in browser-opening.json. An OS acceptance report alone does not establish page delivery.

## Recheck the recorded handoff

```sh
python3 scripts/verify_phase04.py \
	--ui-result build/Phase04-Final-UI.xcresult \
	--ui-result build/Phase04-Final-Search.xcresult \
	--ui-result build/Phase04-Final-Fallback.xcresult \
	--native-report docs/phase-04/native-probe.json \
	--browser-report docs/phase-04/browser-opening.json
```

The script reruns the core suite, locked skills, Debug build, universal Release build, strict signature verification, and Release isolation checks. It reads the UI bundles in order. A later focused pass replaces the earlier result for that scenario. Earlier failed diagnostic bundles remain in build for inspection.

## Complete the physical checks

1. Launch the development app and record a global shortcut in Settings.
2. Switch to another app and press that shortcut on the keyboard. Confirm that Morrow opens its popover.
3. Save a working next-Meet shortcut. Attempt to replace it with an already registered combination. Keep the previous binding and confirm that it still opens the next call.
4. Enter a draft, close the popover, and reopen it. Confirm that the draft is retained.
5. Sleep the Mac and wake it. Confirm that the draft is retained and the agenda refreshes. Confirm that no call opens automatically.
6. Navigate the chooser, route picker, shortcut recorder, conflict action, error, and fallback with VoiceOver and the keyboard.
7. Repeat the relevant navigation on supported monitors, Spaces, macOS versions, and Intel hardware before claiming support for those combinations.

Record the device, macOS version, build hash, and observed outcome. Resume real Google authorization through the separate Phase 03 development-access instructions after development signing is available.
