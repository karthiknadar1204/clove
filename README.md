# Clove

Clove contains **Morrow**, the working-name native Mac menu-bar meeting app. The customer-facing brand is not finalized.

Phase 09 adds meeting notifications, per-occurrence snooze/mute/dismiss, opt-in full-screen alerts, calendar-specific automatic Google Meet opening, private titles, status/density controls, persistent pinning and native launch-at-login. Scheduling, quick add, event editing/cancellation and optional Apple Reminders remain in the approved violet menu-bar app. The Dodo Test Mode policy remains $9 once, no expiry, two active Macs, and 30-day offline grace. There is no app login or cloud profile database.

[Phase 09 handoff](docs/phase-09/README.md), [provider capabilities](docs/phase-08/provider-operation-matrix.md), and [phase status](docs/phase-status.json) separate implementation checks, real native acceptance, and later public/release qualifications. Phase 07 is deferred; Phase 10 has not started.

## Run on a Mac

Use Xcode 27.2 (the verified toolchain) and Python 3. The deployment target is macOS 14; runtime qualification on older macOS versions remains pending.

```bash
scripts/run.sh
```

Click the Morrow icon in the menu bar. If macOS hides the menu bar, reveal it first. Right-click the icon for Settings, Design previews, and Quit. Debug uses the configured Personal Team and Keychain capability. Release signing remains a later release task. Normal launches use actual local data; only explicitly selected preview and controlled test modes show sample-data labels.

To open the native gallery after building:

```bash
open -a "$PWD/build/DerivedData/Build/Products/Debug/Morrow.app" --args --gallery
```

Quit an already running Morrow instance before launching with different startup arguments. Normal activation uses native data-protection Keychain storage. [The Phase 06 native acceptance record](docs/phase-06/native-acceptance.md) describes the verified signing and real-account setup. Debug UI fixtures remain separate from those native checks.

## Verify

[Phase 09 verification commands](docs/phase-09/verify.md) cover domain tests, native UI checks, exact build artifacts, and actual provider evidence. The report retains pending hardware checks and incomplete compact-popover automation.

```bash
python3 scripts/verify_phase09.py \
  --ui-result build/phase09/preferences-ui.xcresult \
  --ui-result build/phase09/full-screen-ui.xcresult \
  --ui-result build/phase09/attention-six-ui.xcresult \
  --ui-result build/phase09/attention-final-ui.xcresult
```

Run native UI tests serially on an available, unlocked desktop. Actual Calendar and Reminders checks must run from the signed native application with the owner's permission. Development-only acceptance actions appear in its Development menu and use clearly labelled disposable data. Result bundles, private screenshots, and local reports stay under ignored `build/`.

[The Google scope register](docs/phase-06/google-scope-register.md) and [review package](docs/phase-06/google-review-package.md) prepare later public approval. A passing development run does not imply public OAuth approval, notarization, or release hardware qualification.

## Project references

- [Current phase status](docs/phase-status.json)
- [Phase 09 reminders and native behavior](docs/phase-09/README.md)
- [Phase 08 scheduling and Reminders](docs/phase-08/README.md)
- [Phase 00 completion](docs/phase-00/README.md)
- [Phase 01 architecture](docs/phase-01/architecture.md)
- [Phase 06 Google Calendar and Meet](docs/phase-06/README.md)
- [Phase 05 Dodo sandbox licensing](docs/phase-05/README.md)
- [Phase 04 Google Meet implementation](docs/phase-04/README.md)
- [Approved complete specification](docs/spec/Morrow-Complete-Spec.md)
- [Approved interactive design](docs/spec/design/Approved-Menu-Bar-Prototype.html)
- [Source-license register](docs/source-license-register.md)
- [Installed coding and Apple-platform skills](docs/skills/README.md)

The approved architecture uses local SQLite, Keychain, UserDefaults, calendar/provider connections, and Dodo-managed keys for a $9 one-time purchase. Google development connections are Phase 03. Dodo sandbox licensing is Phase 05. Google Calendar/Meet sync and creation have real development-provider evidence in Phase 06; Phase 08 extends scheduling and recovery. Live sales remain deferred. There is no app signup, cloud profile database, or custom license backend.

`docs/spec/` remains the unchanged approved input snapshot. The Google Meet scope decision is recorded in `docs/phase-04/scope-and-architecture.md`. Historical verification records describe their own phase boundaries.
