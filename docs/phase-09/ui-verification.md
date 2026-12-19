# Phase 09 UI verification

Status: the preferences and full-screen runtime tests passed on 2026-11-24. Compact startup remained unreachable in one final retry after the stale app was stopped. The seven tests are in `UITests/Phase09AttentionUITests.swift`.

The controlled mode uses a temporary data directory, local test calendars, a test license, controlled notification authorization, and a controlled browser launcher. It must not request actual notification, Calendar, Reminders, or login-item permissions.

## Cases

| Test | Required observation | Runtime result |
| --- | --- | --- |
| `testPreferencesRequireOptInAndPersistAcrossRestart` | No initial notification request. Changed lead time, snooze, sound, full-screen preference, and pause survive restart. | Passed. 25.1 seconds. |
| `testPrivateSmallAlertHidesTitleAndCalendarWithoutRemovingManualActions` | The popover and accessibility tree omit the fixture title and calendar. Join and snooze remain usable. Dismiss records one occurrence. | Pending |
| `testSnoozeAndMutePersistOccurrenceChoices` | Snooze and mute update the selected occurrence without opening a browser. | Pending |
| `testAutomaticOpeningRequiresAnExplicitCalendarConfirmation` | The confirmation names the calendar. Keep manual leaves automatic opening disabled. Confirm persists the calendar choice. Turn off removes it. | Startup failed. XCTest did not expose the confirmation. |
| `testFullScreenPreviewRespectsPrivacyAndEscapeDismisses` | The native full-screen window hides the title and calendar. Dismiss remains visible at larger text. Escape closes the window. | Passed after the identifier fix. 10.146 seconds. |
| `testDeniedSystemNotificationsKeepManualJoinAvailable` | Denial opens the permission-repair screen. A Google Meet join still reaches the controlled browser launcher. | The toggle click succeeded. The permission-repair popover did not become reachable. |
| `testOngoingBlockUsesScheduledIntervalAndOffersRejoin` | The current event shows 25 scheduled minutes left. Rejoin and copy-link actions are available. | Pending |

## Runtime evidence

The signed Debug product is under `build/Phase09Signed`. The first test used the produced `.xctestrun` with `test-without-building`. It passed with real checkbox and picker interactions, one controlled authorization request, and a successful restart check.

The first project-based invocation stopped before the test runner launched. The filesystem sandbox blocked Xcode cache and package resolution. The `.xctestrun` invocation ran with the desktop runner's required permissions.

| Evidence | Path |
| --- | --- |
| Preferences test result | `build/phase09/preferences-ui.xcresult` |
| Preferences test log | `build/phase09/preferences-ui.log` |
| Full-screen test result | `build/phase09/full-screen-ui.xcresult` |
| Full-screen test log | `build/phase09/full-screen-ui.log` |
| Remaining six test results | `build/phase09/attention-six-ui.xcresult` |
| Remaining six test log | `build/phase09/attention-six-ui.log` |
| Compact startup accessibility hierarchy | `build/phase09/auto-open-ax-hierarchy.bin` |
| Compact startup screenshot | `build/phase09/auto-open-startup.png` |
| Compact startup recording | `build/phase09/auto-open-ui-startup.mp4` |
| Compact startup activity tree | `build/phase09/auto-open-ui-activities.json` |
| Final single-process retry | `build/phase09/attention-final-ui.xcresult` |
| Final retry log | `build/phase09/attention-final-ui.log` |
| Final retry accessibility hierarchy | `build/phase09/auto-open-final-ax.txt` |

The compact startup hierarchy contains one menu bar, zero windows, zero popovers, and no `morrow.status` identifier. The saved video frame shows ChatGPT in front, with no Morrow popover or system permission dialog. The helper waits for the target control before it attempts to open the popover. This result does not establish whether the automatic-opening controls work.

The batch was interrupted after that startup failure. The denial case reached its settings toggle before cancellation took effect. Its subsequent compact repair screen was unreachable. The full-screen case reached Appearance before cancellation. XCTest reports that case as canceled.

No repeated startup attempts were made after the menus-only hierarchy was confirmed. The desktop was returned to the integration owner for native and direct UI checks.

The integration owner subsequently found a running Phase 08 Morrow build with the same bundle identifier. That process was stopped before one final retry against the rebuilt signed Debug product. The auto-open startup failure repeated, and the retry was interrupted. Removing the stale process did not change the XCTest result.

Direct UI inspection also found that the outer `attention.full-screen` identifier replaced descendant identifiers. The outer identifier was removed. The test now targets the native `morrow.attention.full-screen` window and checks its individual controls.

The focused full-screen test then passed through the settings UI. It enabled title privacy, opened the full-screen preview, verified that the title and calendar were absent from its accessibility tree, found the separate visible Dismiss control, and closed the window with Escape. Join remained enabled. The run used larger text and captured the native window in its result bundle.

Actual notification delivery, Focus, lock-screen behavior, login registration, sleep and wake, multiple displays, and other Spaces require separate native evidence. Controlled UI results do not establish those behaviors.
