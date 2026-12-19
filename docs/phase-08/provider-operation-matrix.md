# Phase 08 provider operations

This matrix describes the implemented capabilities. Actual provider acceptance remains separate from controlled tests and build checks in [verification.json](verification.json).

| Operation | Google Calendar and Google Meet | Apple Calendar through EventKit | Apple Reminders through EventKit |
| --- | --- | --- | --- |
| Permission | Separate Calendar read, owned-event write, and Meet grants. | Calendar full access. | Separate Reminders full access. Calendar use does not require it. |
| Destination | Connected account and owned Calendar calendar. | Writable system calendar. | Writable reminder list. |
| Create | Timed and all-day events. Guests require explicit invitation confirmation. Meet is the only generated conference provider. | Timed and all-day events through public EventKit APIs. Existing HTTPS meeting links remain ordinary event links. | Title, notes, due date, priority, and supported recurrence. |
| Read and reopen | Reloads the provider event, version, organizer, guests, and recurrence identity. | Reloads the EventKit event and writable occurrence identity. | Reloads the reminder and its stable identifier. |
| Edit | Requires organizer ownership and the current provider version. Individual occurrences and entire series are supported. | Uses the selected occurrence. Unsupported recurrence changes direct users to Calendar. | Supported draft fields remain editable after a rejected write. |
| Cancel or complete | Explicit occurrence or series cancellation. Google receives the selected notification policy. | Explicit occurrence deletion through EventKit. | Completion and undo update the same reminder. Undo is unavailable for recurring reminders. |
| Recurrence | Bounded daily, weekly, monthly, and yearly rules. Future-series splitting is unavailable. Existing unsupported rules are preserved. | Supported EventKit recurrence at creation. Recurring event changes expose only the occurrence scope. | Supported EventKit recurrence with a bounded preview. |
| Invitations | Records request acceptance separately from event persistence and guest-copy observation. Email delivery is not asserted. | Guest invitation management is unavailable through this app's EventKit flow. | Not applicable. |
| Conference recovery | Pending conferences reconcile the existing event. Failed conference repair keeps the event identity. | No native conference-generation request. | Not applicable. |
| Conflict evidence | Fetches the requested interval across selected readable calendars. Missing or failed coverage cannot prove a free slot. | Fetches the requested interval across selected system calendars. | Not an availability source. |
| Unknown create outcome | Retains the operation and reads back the same Google event before any deliberate retry. | Blocks a blind repeat when the native outcome is unknown. | Retains an uncertain operation and blocks a blind repeat. |

All sixteen Phase 08 ScreenIDs use the compact menu-bar route. Scheduling owns thirteen routes. Apple Reminders owns three routes. Preferences keep their existing companion window.

The guest observation queries a nonempty iCalendar UID through the guest's authenticated connection. It includes hidden invitations and checks series identity, organizer identity, and the guest's self attendee entry. Its thirty-second deadline does not promise propagation within thirty seconds or normal Calendar visibility. Guest invitation settings and RSVP remain outside this read-only observation.

The verifier records missing guest observations as false and inconclusive. Permission failures remain failed native runs. Missing native reports remain pending. Earlier failed UI attempts remain in the report when later selected results supersede them for a scenario.

Regenerate the report with `python3 scripts/verify_phase08.py`. Supply repeated `--ui-result` paths and exact `--core-log`, `--debug-app`, and `--release-app` paths for the reviewed run. Native reports default to ignored files under `build/phase08/`. The script reads local artifacts and does not run tests or contact providers.

Google Meet remains the only conference provider. Dodo stays in test mode under the approved $9 one-time, no-expiry, two-Mac, thirty-day offline policy. Phase 09 and later work has not started.

Native acceptance is now complete for Phase 08: Google 22, Calendar 16, Reminders 4 and the actual-permission isolation 10 checks passed. Detailed scopes and retained failures are in [native acceptance](native-acceptance.md). EventKit exceptions retain their original logical occurrence key while their replacement physical identifiers are stored separately; reload and conflict exclusion use the appropriate identity.
