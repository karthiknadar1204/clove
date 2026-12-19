# Phase 01 — native menu-bar shell

**Status: implemented; final UI verification is pending.** The native Morrow shell is implemented in Clove. The approved menu-bar design and Dodo-key architecture are preserved. Phase 02 has not started. [Phase status](../phase-status.json) and [verification.json](verification.json) are the acceptance record; the approved input snapshot remains unchanged.

## Run and inspect

From this repository on a Mac:

```bash
scripts/run.sh
```

Reveal the menu bar if macOS hides it, then click Morrow. Primary click toggles the agenda. The pin keeps the popover visible on outside clicks and Escape; unpinning restores dismissal. Close and a second status-item click always close it. Right-click the icon for Settings, Design previews, and Quit.

The shared Xcode scheme is `Morrow`. The runnable development app is `build/DerivedData/Build/Products/Debug/Morrow.app`. It is ad-hoc signed. The bundle ID is `com.karthiknadar.clove.dev`; no Apple team or live provider credentials are needed.

The gallery opens from the status-item context menu or from a fresh launch:

```bash
open -a "$PWD/build/DerivedData/Build/Products/Debug/Morrow.app" --args --gallery
```

Quit the running instance before changing startup arguments. The gallery's own session does not overwrite the main editor's drafts. Each proposed license screen is marked for visual review; those additional screens are not an approved purchase flow.

## Implemented behavior

- AppKit owns the status item, popover, dismissal policy, display sizing, and companion-window lifetime.
- Native Meetings, Calendar, and Saved links use the approved 432-point width, violet palette, spacing, cards, and light/dark themes. Content scrolls when the actual display is smaller than the reference layout.
- Month browsing crosses year boundaries, clamps the selected day to the new month, and uses a Monday-first grid. Sample day selection changes the displayed sample agenda.
- Settings, editors, longer details, and the gallery use native companion windows. A shared in-memory session retains drafts after a window closes. Cancel returns to the main shell without deleting the draft.
- Command-1/2/3 switches main tabs. Command-Shift-N opens a meeting draft. Standard Edit commands work in native text fields. Command-comma opens Settings; Command-Q quits.
- The gallery covers all 64 approved IDs and 15 proposed license states. [Screen coverage](screen-coverage.json) lists the native renderer and later functional owner for each state.
- Large text and long titles wrap; the body scrolls rather than extending past the visible display. Reduce Motion controls popover animation through the macOS preference.
- Development data has a permanent, visible sample-data label. Development fixtures, the gallery, and advanced feature previews are excluded from Release. Release opens an empty shell rather than presenting fictional meetings as customer data.
- Unimplemented actions show an inline availability notice. They do not open a provider, modify saved data, grant a license, or claim a successful write.

The early-launch path waits for a visible status-item anchor. macOS can expose a status item's accessibility node before showing the actual menu-bar anchor, particularly with an auto-hidden menu bar. The UI test reveals the menu bar before clicking it.

## Visual evidence

[Design comparison and captured screens](design-comparison.md) links the approved references and app-only images. These captures are from earlier successful appearance/gallery checks; the final desktop run remains pending.

## Verification

Run the repeatable check:

```bash
python3 scripts/verify_phase01.py --ui
```

Omitting `--ui` runs static checks, domain tests, builds, signing verification, and release inspection without driving the desktop. UI test bundles, full desktop recordings, compiler logs, and temporary files stay in ignored `build/`. Only app-only screenshots are included in this handoff.

The verifier checks all 34 approved source hashes, the installed skill hashes, phase boundaries, deterministic screen generation, local domain tests, native Debug and universal Release compilation, bundle metadata, the ad-hoc signature, and absence of development fixtures in the Release binary. [The report](verification.json) binds the current sources and release executable to hashes.

Domain tests cover dismissal policy, display clamping including negative monitor origins, calendar-grid math including leap years, screen inventory, navigation, and draft retention. Native UI tests exercise status-item opening, tabs, pinning, Escape, outside clicks, draft editing/closing/reopening/cancel, availability notices, the full gallery, theme/text variants, long titles, accessibility audits, and VoiceOver speech. Actual outcomes and any failed checks are recorded in the verification report; a listed test is not a claim that it passed.

## Current verification blocker

A macOS system permission dialog interrupted the final XCUITest run. Xcode’s default interruption handler attempted to dismiss it; the run did not complete reliably and is not recorded as passing. The test suite now stops at external system dialogs without selecting system permissions. Dismiss the dialog on the desktop before resuming `python3 scripts/verify_phase01.py --ui`.

Earlier runs passed the 79-screen sweep, domain tests, main status-item controls, theme/large-text checks, accessibility audits, draft retention, and keyboard/outside-click checks. These do not substitute for a completed final suite after the last fixes. VoiceOver speech remains unverified.

## Manual qualification still required

The current Mac provides one display. Geometry tests cover multiple display sizes and origins, but they do not replace physically moving between monitors, changing Spaces, or testing full-screen applications and different menu-bar crowding configurations. Those checks remain on the acceptance checklist. A menu bar hidden by macOS must first be revealed.

Both Apple Silicon and Intel compile in the Release binary. Runtime testing on Intel and the proposed macOS 14 baseline remains release-qualification work. Public signing, notarization, App Store review, and sale readiness are not established by this development build.

The added license screens and the working name Morrow still need the user's visual/branding review. Two-device activation, 30-day offline grace, trial terms, license duration, and included updates remain proposals.

## Boundaries and next phase

Phase 01 contains no EventKit request, SQLite persistence, provider OAuth, Keychain storage, meeting-link opening, notification scheduling, live Dodo integration, app login, Neon database, domain setup, or website deployment. Layout previews are not live provider implementations.

Phase 02 is the next functional owner for local calendar and saved-link behavior. It remains **not started**. No work proceeds into it without the user's instruction and resolution of the applicable acceptance gate.

No commit or push was requested for this phase. The source revision is currently an uncommitted checkout, identified by the verification report's file hashes.
