# Phase 08 native acceptance

The signed Morrow development app ran these checks from its normal native process on 24 November 2026. Its actual license was usable, with fixture bypasses disabled. This is development acceptance, not a public provider or distribution approval.

| Evidence | Result | Coverage |
| --- | --- | --- |
| `build/phase08/native-google-ui.json` | 22 checks passed | Real recurring event and Meet creation; host attendee persistence; invited Calendar copy; future conflicts without overwriting agenda windows; DST wall time; instance and series edits; stale-version rejection; cancellation; all-day exclusive end; conference addition to the same event; cleanup; prior draft restoration. |
| `build/phase08/native-calendar-ui.json` | 16 checks passed | Real native timed/all-day CRUD; future conflict; existing Meet link addition/removal; three recurring occurrences; occurrence-only scope; same logical identity after edit and JSON reload; one cancellation preserving siblings; cleanup of this and prior disposable tests. |
| `build/phase08/native-reminders-ui-probe.json` | Four checks passed | Real reminder create, completion, undo on the same identifier, and final completion. |
| `build/phase08/native-reminders-ui.json` | Seven checks passed | CUA-driven native reminder review with due date, notes and priority, save, completion and undo of the same item. |
| `build/phase08/native-scheduling-isolation.json` | Ten checks passed | Real full-access Calendar positive control with four writable calendars; exact two synthetic Google destinations; no native choices/cache/mutations; temporary fixture directory removed. |
| `build/phase08/native-event-dates-check.log` | 21 checks passed | No-write SDK dates and identity/serialization round-trips. |

The Google guest check queries the nonempty iCalendar UID through the guest connection, includes hidden invitations, and matches organizer and self-attendee identity. It observed the copy on its second poll. This establishes series identity, not email delivery, RSVP or ordinary Calendar visibility. Google separates notification requests from guest invitation settings. [Events.insert](https://developers.google.com/workspace/calendar/api/v3/reference/events/insert), [inviting attendees](https://developers.google.com/workspace/calendar/api/concepts/inviting-attendees-to-events).

Apple's native checks established that assigning a time zone after the all-day flag can clear that flag. Modern macOS also returns the last day's inclusive end, and raw recurring-event identifier lookups can return an unmodified first occurrence. The implementation converts dates at the EventKit boundary, prefers expanded occurrence lookup, and stores actual replacement identifiers alongside stable logical identity. [Apple TN3130](https://developer.apple.com/documentation/technotes/tn3130-changes-to-eventkit-in-macos13-ventura).

Earlier failed Google guest observations and native Calendar runs remain in ignored `build/phase08/`. The Calendar diagnostics proved the replacement physical ID, retained original start, successful three-to-two occurrence cancellation, and eventual zero remaining disposable events. Cleanup re-queries its own exact calendar, date range and synthetic marker before each deletion; it does not sweep user events.

Shell-launched permission diagnostics reported a different authorization context from the normally launched app. Actual native tests therefore ran through the DEBUG Development menu. Permission grant and Reminders CRUD are real; denial and Calendar independence are controlled UI evidence. Existing privacy settings were not reset to manufacture a result.

The additional isolation UI experiment never reached its assertions because XCTest's startup AX tree lacked the visible popover/status item. Its three failed bundles are retained. The replacement boundary probe runs the real scheduling classes inside the normally launched app, with a real writable-calendar positive control and synthetic provider credentials. It makes no real Calendar mutation, Google request or merchant request.

Google and Reminders passed before the isolated EventKit fixes; their service source did not change afterward. Their earlier exact artifact snapshots are retained in `native-google-ui-artifacts.json` and `native-reminders-ui-probe-artifacts.json`. Calendar and isolation passed after the last functional code changes. Their tested artifact snapshots are retained alongside the reports. A subsequent privacy-recovery app-name copy correction was compile-verified in Debug and Release; native functionality did not change. The final verifier hashes the delivered artifacts and binds the credential scan to them.

Raw reports, account contents, keys and screenshots are not copied into Git. `verification.json` contains sanitized booleans, counts, artifact hashes and result references. Public OAuth approval, live granular-scope denial, reviewer recording, hardware/VoiceOver qualification and signed distribution remain later or inherited checks. Phase 09 has not started.
