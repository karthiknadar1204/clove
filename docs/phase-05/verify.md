# Verify Phase 05

## Run the local checks

1. Run the core tests. Ordinary runs skip the opt-in external sandbox test.

```sh
swift test --package-path Packages/MorrowCore --scratch-path build/phase05-domain
```

2. Build Debug and universal Release.

```sh
bash scripts/build.sh Debug
xcodebuild -project Morrow.xcodeproj -scheme Morrow -configuration Release \
  -derivedDataPath build/Phase05Release ONLY_ACTIVE_ARCH=NO ARCHS='arm64 x86_64' build
```

3. Leave the desktop available for XCTest. Handle any system permission dialog yourself. Run the eight license UI cases.

```sh
xcodebuild -project Morrow.xcodeproj -scheme Morrow -configuration Debug \
  -derivedDataPath build/Phase05DerivedData \
  -resultBundlePath build/phase05/UI-new.xcresult \
  -only-testing:MorrowUITests/Phase05UITests test
```

4. Run the prior-phase regressions listed in verify_phase05.py. Their Debug launch arguments explicitly select license access fixtures. A real license is never silently bypassed in Release.

## Inspect Dodo Test Mode

1. Confirm that the CLI is connected to meetpaw in Test Mode.

```sh
dodo products list
dodo products info pdt_0NscQ4OA1MLmPBb45MYKV
```

2. Use the sandbox checkout URL in dodo-test-resources.json. Dodo's test card instructions are at https://docs.dodopayments.com/miscellaneous/testing-process. Test mode does not charge real money. Check the license and receipt email yourself.

3. Run the sandbox API helper for the single purchased Morrow test key. It captures the CLI's key-bearing output in memory. Do not paste the raw output of dodo licences list into a report.

```sh
python3 scripts/check_dodo_sandbox.py
```

An active key runs activation, instance validation, two-device limit, slot release, replacement, and cleanup assertions. A disabled key checks rejection. The current purchased test key is disabled intentionally. Multiple matching keys require an explicit operator selection before extending this helper. Do not use a live product or live CLI mode.

4. For a fresh active key with zero instances, prepare a revocation probe. This creates one known valid instance and saves only its reference.

```sh
python3 scripts/check_dodo_sandbox.py --prepare-revocation
```

Disable that disposable key in the meetpaw Test Mode dashboard, then run the helper again. Confirm that the previously valid instance fails validation. Keep the key disabled as evidence. A lost activation response requires merchant inspection before retrying.

5. Scan the actual test key against project text and the Release executable without displaying the key.

```sh
python3 scripts/check_dodo_sandbox.py --scan-artifacts
```

## Verify real storage

1. Run the Debug native probe. It stores only a nonsecret test value in its own data-protection Keychain service.

```sh
build/Phase05DerivedData/Build/Products/Debug/Morrow.app/Contents/MacOS/Morrow \
  --license-storage-probe "$PWD/build/phase05/keychain-probe.json"
```

The current result is blocked by signing. After Apple Development signing is available, repeat this probe. Then activate a fresh sandbox key in the normal app, restart repeatedly, and verify that the instance count stays unchanged. Verify deactivation and restore. Do not use --license-test-backend to claim storage acceptance.

2. Keep the app's license service com.karthiknadar.clove.license.test separate from provider credentials. The journal account is license-journal-v1. Do not copy its value into logs or project files. Licensing adds no SQLite migration.

## Generate the redacted report

Pass each completed UI result bundle to the verifier. Use the local evidence filenames recorded in verification.json.

```sh
python3 scripts/verify_phase05.py \
  --ui-result build/phase05/UI-final.xcresult \
  --ui-result build/phase05/UI-preservation.xcresult \
  --ui-result build/phase05/UI-preservation-scoped.xcresult \
  --ui-result build/phase05/UI-recovery.xcresult
```

The report retains pending signing, expired-key, and physical runtime checks. A passed build or volatile fixture cannot clear those gates. Stop before Phase 06.
