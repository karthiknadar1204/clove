# Verify Phase 06

Run these commands from the Clove checkout. Keep UI runs serial on an available, unlocked desktop. Use a new result-bundle path when rerunning a command; Xcode does not overwrite an existing bundle.

## Local and controlled tests

1. Run the domain suite:

   ```sh
   mkdir -p build/phase06
   swift test --package-path Packages/MorrowCore --scratch-path build/phase06-core \
     > build/phase06/core-tests.log 2>&1
   ```

   The recorded suite contains 128 tests: 127 run locally, and the opt-in real Dodo sandbox test is skipped. The draft-preservation regression runs with two inputs. Phase 05 retains the separate real Dodo evidence.

2. Run the seven Google UI scenarios and three existing regressions:

   ```sh
   xcodebuild -project Morrow.xcodeproj -scheme Morrow -configuration Debug \
     -derivedDataPath build/Phase06DerivedData -parallel-testing-enabled NO \
     -resultBundlePath build/phase06/UI-regressions.xcresult \
     -only-testing:MorrowUITests/Phase06UITests \
     -only-testing:MorrowUITests/Phase02UITests/testSavedLinksCreateRestartEditDeleteWithCalendarDenied \
     -only-testing:MorrowUITests/Phase03UITests/testCancelAuthorizationKeepsEmptyAccountsAndStaysInPopover \
     -only-testing:MorrowUITests/Phase04UITests/testMultipleLinksChooseAndRememberAcrossRestart \
     test > build/phase06/ui-regressions.log 2>&1
   ```

3. Run the Dodo checkout regression:

   ```sh
   xcodebuild -project Morrow.xcodeproj -scheme Morrow -configuration Debug \
     -derivedDataPath build/Phase06DerivedData -parallel-testing-enabled NO \
     -resultBundlePath build/phase06/UI-license-regression.xcresult \
     -only-testing:MorrowUITests/Phase05UITests/testPurchaseCheckoutCancelAndFailureStayCompact \
     test > build/phase06/ui-license-regression.log 2>&1
   ```

   These UI tests explicitly use volatile credentials and a synthetic Google server. Their footer identifies the controlled data. They do not exercise a real Google grant or native credential persistence. An unknown Meet result is never retried automatically; a timed-out Calendar insert is reconciled by the same event ID.

4. Build the universal Release:

   ```sh
   xcodebuild -project Morrow.xcodeproj -scheme Morrow -configuration Release \
     -derivedDataPath build/Phase06Release ARCHS='arm64 x86_64' ONLY_ACTIVE_ARCH=NO \
     build > build/phase06/release-final.log 2>&1
   ```

## Native authorization prerequisite

After UI tests finish, run the existing native probe against the signed Debug artifact:

```sh
build/Phase06Signed/Build/Products/Debug/Morrow.app/Contents/MacOS/Morrow \
  --local-test-backend --calendar-denied \
  --data-directory "$PWD/build/phase06/probe-data" \
  --provider-probe "$PWD/build/phase06/native-provider-probe-signed.json" \
  > build/phase06/native-provider-probe.log 2>&1
```

The probe tests disposable Keychain values and AppAuth callback boundaries without exchanging a Google token. All three Keychain checks must pass before real-provider testing. The original ad-hoc signature returned `-34018`. The signed follow-up now passes all three Keychain checks. [Native acceptance](native-acceptance.md) records the actual signing configuration, license activation, and Google read/restart result. Keep the required native data-protection store.

## Resume real Google acceptance after signing

1. Follow [Phase 03 development access](../phase-03/development-access.md) to select a real Apple Development team and import the ignored Desktop client into Keychain.
2. Repeat the native probe with that signed artifact. Require successful add/read, update/read, and scoped delete.
3. Check the development test-user and scope configuration in [the register](google-scope-register.md). Keep the project in Testing.
4. Activate a Dodo test key purchased with one email. Connect a different eligible Google calendar identity. Restart the same signed app and verify both identities independently.
5. Use dedicated test calendars. Verify two accounts, selection, refresh, multi-page reads, recurring changes/cancellations, offline last-good data, and an expired cursor. Do not store personal calendar contents in reports.
6. From **Start a call**, select the host, enable Meet creation, and create one space. Verify **Copy**, **Open**, and **Save as a room** separately. Confirm no event or invitation was created.
7. Enable owned-calendar editing. Review one timed test event with a Meet conference and a guest you control. Confirm the invitation-send request. Verify the event, conference readiness, and request outcome separately.
8. Reload and edit that event's title and time. Verify the same event ID and conference remain. Change it externally before saving to verify version-conflict recovery. Do not add recurrence or guest editing in this phase.
9. With the account owner's approval, cancel/deny consent, revoke a test grant, and reconnect. Verify saved drafts and other accounts survive. An optional permission denial must preserve the previous read connection.
10. Run the lost-response scenarios only with a controlled test endpoint or fault setup. Verify a Calendar retry keeps its ID and first checks Google. A lost unnamed Meet-space response stays uncertain; a separate action needs explicit acknowledgement.
11. Record the real demonstration from [the review package](google-review-package.md). Keep public submission for Phase 10.

## Evidence report

Use `build/Phase06Signed` for the current native Debug build and follow [the signed build command](native-acceptance.md). After the recorded builds, probes, and credential-exclusion scan exist, summarize them with:

```sh
python3 scripts/verify_phase06.py \
  --ui-result build/phase06/UI-regressions.xcresult \
  --ui-result build/phase06/UI-license-regression.xcresult
```

The report hashes source and build artifacts, checks the approved input snapshot, and reads actual XCTest outcomes. A zero exit code permits pending acceptance gates; inspect `phase_acceptance_complete` separately. Real creation grants and the main live checks now pass. The reviewer recording, live granular-scope denial, and later public approval retain their separate pending status.

Ignored `build/phase06/secret-scan.json` records the exact development-client-secret exclusion check. Do not print credential values. Recheck all nonignored repository candidates and the Release executable after source or packaging changes.
