# Phase 04: Google Meet opening, destinations, and shortcuts

Phase 04 implements Google Meet opening in the approved menu-bar design. Quick choices, opening results, and shortcut conflicts use the 432-point popover. Browser, rule, and shortcut preferences use the existing settings window. Phase 05 remains not started.

The implementation is available for internal use. Acceptance retains the physical runtime checks listed below and Phase 03's deferred signing and real Google authorization checks. These limitations remain separate from the controlled UI and native API results.

## Implemented behavior

All calendar rows, event details, saved bookmarks, the next-call card, and the next-Meet shortcut use one opening service. Only HTTPS links on the exact meet.google.com host with a valid meeting-code path receive Join Google Meet. Creation URLs, nickname lookup paths, Zoom, Teams, and other HTTPS links remain ordinary Open link actions. Native Zoom and Teams routes are deferred.

The app discovers links in structured event data, locations, and notes. It removes duplicate destinations and shows a chooser when several links are available. The chosen link and the occurrence's browser route survive restart. A stale choice falls back to a link still present in the event. Saved bookmarks can have their own browser route.

Destinations include the system default browser, installed Safari, installed Chrome, and available Chrome profiles. Loading Chrome profiles is an explicit preference action. The app reads profile names and directory metadata from Chrome's Local State file. It does not read cookies, browser history, passwords, or Google credentials. Safari uses its current session. No route guarantees the intended Google identity.

A missing browser or profile produces a recoverable error with Copy link and Use default browser. The fallback requires a click. The app never silently switches accounts or destinations. Success says Opened. It does not claim admission to a call or attendance.

Meet rules assign a label and destination to all valid Meet calls or one full meeting-code path. Rules cannot extend the trusted host list. Browser profiles accept only Default or Profile followed by digits. Chrome launches with an argument array and no shell command.

Global shortcuts are recorded explicitly. The app suggests Control-Option-Command-M for Open Morrow and Control-Option-Command-J for Open next Google Meet. First launch registers neither combination. Native Carbon registration checks conflicts before releasing the previous binding. Restart restores saved bindings. Recording stops on cancellation, window changes, app deactivation, and sleep.

Command-1, Command-2, Command-3, Command-F, and Command-comma retain their in-app actions. Search receives keyboard focus when its native popover becomes key. Local link overrides can be removed, and hidden occurrences can be restored. Neither operation changes the shared calendar event. Wake refreshes the calendar and keeps drafts. Wake never opens a call automatically.

## Storage and configuration

SQLite schema 5 adds meeting_settings and chosen_links. Routing settings, rules, occurrence routes, and bookmark routes stay in the local database. The upgrade creates a pre-migration backup. The version-4 upgrade test retains existing provider metadata, calendar snapshots, and drafts.

Shortcut chords use UserDefaults. Browser preferences do not require OAuth. No credential, app login, cloud database, Dodo integration, or merchant key is added in this phase. Phase 03's Keychain and provider connection owners remain unchanged.

Legacy HTTP bookmarks remain readable for recovery or removal. New bookmarks and local overrides require HTTPS. The opener rejects HTTP, credentials in a URL, executable schemes, malformed routes, and control characters.

## Verification record

[Verification](verification.json) contains the current check outcomes. [Build evidence](build-evidence.json) identifies the source and native artifacts. [Verification notes](verification-notes.md) explain the UI focus correction and earlier diagnostic failures.

| Check | Evidence |
| --- | --- |
| Core behavior | 74 tests in 11 suites, including link recognition, deceptive hosts, routes, persistence, schema upgrades, and shortcut validation |
| Phase 04 native UI | Five scenarios cover multiple choices and restart, missing-profile fallback, ordinary links and rules, preferences and drafts, and native shortcut conflicts |
| Prior behavior | Saved-bookmark lifecycle, search/hide/restore/month browsing, authorization cancellation, and wrong-account recovery |
| Native APIs | Carbon registration, conflict retention, handler dispatch, restored bindings, HTTP rejection, missing profile rejection, synthetic sleep/wake, and a nonempty persisted draft |
| Real browser routing | Safari, Chrome, a local Chrome profile, and the system default are recorded in browser-opening.json with the observed page result |
| Native artifacts | Debug and universal arm64 plus x86_64 Release, macOS 14 target, and strict ad-hoc signature verification |
| Isolation | Test adapters, fixture flags, native probes, and presentation reports are excluded from Release |
| Approved inputs | The captured spec remains unchanged. The Google Meet scope override is recorded outside that snapshot |

The browser checks open a public sample URL. An invalid or expired Meet page establishes URL delivery to that browser. It does not establish a working meeting, authenticated identity, or attendance. No call was joined and no remote calendar event was created.

## Remaining qualification

Physical sleep/wake, physical shortcut presses while another app is active, VoiceOver, alternate displays and Spaces, Intel runtime, and older macOS runtime remain manual. Synthetic notifications and direct Carbon event dispatch do not establish those physical checks.

The current build is ad-hoc signed. Phase 03's data-protection Keychain test returned -34018. The user deferred Apple account and development signing setup. Real Google authorization, same-app restart reuse, and live recovery remain pending. Existing EventKit data can still supply Meet links.

The app is not a signed, notarized public release. Direct Google agenda synchronization and Meet creation remain Phase 06. The user has deferred other conference-provider work. The next implementation phase is Phase 05, subject to a separate user instruction.

## Native screenshots

These screenshots use controlled data and retain their integration-test label. The exporter removes the surrounding desktop.

- [Link choices](screenshots/phase04-link-choices.png)
- [Opened result](screenshots/phase04-opened.png)
- [Browser preferences](screenshots/phase04-routing.png)
- [Meet rules](screenshots/phase04-link-rules.png)
- [Shortcut settings](screenshots/phase04-shortcuts.png)
- [Shortcut conflict](screenshots/phase04-shortcut-conflict.png)
- [Missing-profile fallback](screenshots/phase04-fallback.png)
- [Successful fallback](screenshots/phase04-fallback-opened.png)
- [Search after preferences](screenshots/phase04-search-return.png)
- [Retained draft](screenshots/phase04-retained-draft.png)

[Run Phase 04 verification](verify.md) contains the commands and manual qualification steps.
