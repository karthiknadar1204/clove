# Phase 02. Make the local calendar and saved links work

[Master specification](../Morrow-Complete-Spec.md) · [Service setup](../Service-Access-and-SEO.md)

Status: **not started**. Dependencies: 01.

## Objective and user-visible result

The app displays real Apple Calendar events, remembers saved meeting links, and remains useful during a temporary connection failure.

## Entry criteria

- Phase 01 has its completion evidence, or an independent prerequisite is explicitly tracked as pending.
- Existing working behavior remains usable. External review may continue separately, but an unapproved integration cannot be described as production-ready.

## Implementation sequence

1. Create versioned SQLite migrations for sources, selected calendars, event snapshots, saved rooms, drafts, sync state, hidden occurrences, and reminder state. Store preferences in UserDefaults and secrets in Keychain.
2. Add the calendar usage descriptions and request EventKit full access only after the explanation screen. On macOS 14 or later, write-only access cannot power the agenda.
3. Load selected calendars and a bounded date range. Show day and month navigation, details, all-day events, local hiding, and search across the loaded range.
4. Persist the last successful snapshot per source. Display its age when refresh fails. A failing account must not erase another account's events.
5. Implement saved-link create, edit, delete, validation, and persistence. A saved room is a bookmark, separate from a scheduled calendar event.
6. Apply calendar visibility and local title-privacy preferences consistently. Exclude all-day events from the next joinable call.
7. Implement source diagnostics and permission recovery. Keep a useful saved-links experience when calendar access is denied.

## Technical requirements and boundaries

- A source occurrence keeps its source, account, calendar, provider event ID, and original occurrence start. A canonical occurrence can reference several source records.
- Deduplication uses reliable provider identifiers and provenance. Similar title and start time alone do not establish that two events are the same.
- A merged row retains the writable source identity. Date-only all-day values remain distinct from timestamps and use provider-specific end-date conversion.
- Local payloads remain local by default. Diagnostics omit event titles, attendees, meeting URLs, and tokens unless a user deliberately includes them.

## Acceptance criteria

- Allow, deny, and later restore Calendar permission on the real Mac. Each path remains navigable.
- Create two distinct events with the same title and start time. Both remain visible unless a reliable shared identity proves duplication.
- Create a saved room, restart the app, edit it, and delete it. No remote calendar item changes.
- Disconnect networking or fail one source refresh. Cached events remain visible with a stale label.
- Check a recurring event, a multi-day all-day event, a future date, an empty day, and a calendar with no edit rights.
- Migrate a prior SQLite fixture and verify records survive. Corruption or migration failure produces a recovery path, not silent data loss.

## Approved screens completed in this phase

| Screen ID | Name | Required behavior |
| --- | --- | --- |
| `welcome` | Welcome | Continue to choose a calendar source. Instant-call setup can be completed independently. |
| `source` | Choose a source | Apple Calendar uses macOS accounts. Direct Google access is a separate optional connection. |
| `permission` | Calendar permission | Continue simulates approval in this design. Denied leads to a repair screen. |
| `permission-denied` | Calendar permission denied | Show the exact system settings location and let the user continue with saved rooms or instant calls. |
| `calendar-pick` | Choose calendars | Source tags explain where an account came from. The same provider calendar is imported once. |
| `ready` | Ready and optional reminders | Notification permission is requested only after the user selects Enable reminders. |
| `today` | Today agenda | Join, Details, Calendar, Search, Start a call, and Schedule open their respective wireframes. |
| `month` | Expanded calendar | Select a date to view that day. Today restores the main agenda. |
| `tomorrow` | Another day | The selected date changes the list, while the menu bar retains the real next event. |
| `event` | Meeting details | Join opens the selected destination. Edit and Delete are available only for a writable event. |
| `read-only` | Read-only or unsupported event | Show the provider action for invited/read-only events and list the available local actions. |
| `no-link` | Event without a call link | A call link can be pasted locally. Updating the shared calendar remains a separate confirmed edit. |
| `search` | Search meetings and rooms | Search filters the sample results locally. No matches gets its own recovery state. |
| `search-empty` | No search results | Search covers loaded date ranges, not every event ever stored by a provider. |
| `empty` | Empty day | Start and Schedule stay available. Last sync status remains visible. |
| `offline` | Offline with cached agenda | Cached rows are marked stale. Joining known URLs can still be attempted; writes wait for connectivity. |
| `rooms` | Saved rooms | Room entries remember a destination and host label. A URL may expire independently of the saved bookmark. |
| `room-editor` | Save or edit a room | The URL is validated before saving. Deleting a bookmark removes only the local entry. |
| `calendar-settings` | Calendar visibility and filtering | Read-only and duplicate calendars stay identifiable. Filters apply consistently to agenda, status item, and reminders. |
| `appearance` | Appearance and title privacy | Hidden titles affect the status item, system and full-screen alerts, and minimized UI. Names remain visible when explicitly browsing details. |
| `general` | General preferences | Primary click opens agenda. Instant creation has an explicit button or shortcut. Launch at login remains optional. |
| `privacy` | Privacy and local data | Tokens use Keychain. Provider requests necessarily send authorization to that provider. Diagnostics redact sensitive fields. |
| `diagnostics` | Sync health and redacted diagnostics | A support report lists provider, error category, timestamp, and app version. Exclude titles, attendees, tokens and meeting URLs by default. |
| `hidden-events` | Hidden events and restore | Restore brings back this occurrence. Modified or canceled provider events are reconciled on refresh. |
| `all-day` | All-day event layout | An all-day event uses inclusive display dates and a provider-specific exclusive end date. It does not become the next joinable call. |

## External inputs and ownership

- A test calendar with deliberately created sample events. No personal calendar contents are required in reports.

The implementation agent prepares and verifies the technical work within the authorized task. Account owners handle any required MFA, binding agreements, business verification, or provider decisions. Required release or financial authorization is obtained at the relevant action after the result is concrete.

## Deliverables and completion evidence

- Real EventKit agenda demo
- Local persistence and migration checks
- Permission and stale-data recordings

## Exit gate

The user-visible result and acceptance criteria have recorded evidence. A compile, a mock response, or a successful deployment alone does not complete this phase. Record unresolved defects and external review status.

## Handoff record

- Source revision and build or deployment tested.
- Implemented behavior and screenshots or a short demonstration.
- Checks run, their actual outcomes, and any limitations.
- Migration, configuration, and credential names without secret values.
- Open defects, external dependencies, and the next concrete action.
