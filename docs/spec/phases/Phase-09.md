# Phase 09. Finish reminders, attention controls, and native polish

[Master specification](../Morrow-Complete-Spec.md) · [Service setup](../Service-Access-and-SEO.md)

Status: **not started**. Dependencies: 08.

## Objective and user-visible result

Reminders arrive predictably, private titles stay private, and optional automatic behavior respects the user's preferences.

## Entry criteria

- Phase 08 has its completion evidence, or an independent prerequisite is explicitly tracked as pending.
- Existing working behavior remains usable. External review may continue separately, but an unapproved integration cannot be described as production-ready.

## Implementation sequence

1. Request notification permission after the user enables reminders. Implement lead times, sound, snooze, dismissal, and a permission-repair screen.
2. Deduplicate notifications by canonical occurrence and reminder rule. Reschedule after edits, cancellation, time-zone changes, sleep, and wake.
3. Implement opt-in full-screen reminders with Escape and a visible dismiss action. Keep them separate from system notification permission.
4. Implement opt-in automatic URL opening per calendar. Prevent duplicate opens after wake or a source merge, and keep manual join available.
5. Apply private-title mode to the status item, system notifications, full-screen alerts, and compact states. Explicit detail browsing can reveal the title.
6. Show an ongoing block using scheduled times. Do not infer attendance, microphone state, or actual meeting duration.
7. Finish launch-at-login, compact status-item settings, pinning behavior, support diagnostics, and appearance checks across displays.

## Technical requirements and boundaries

- Notifications and auto-open actions use separate persisted deduplication records. A hidden or canceled occurrence must not trigger a stale action.
- Lock-screen presentation follows the OS and the user's privacy settings. The app cannot promise that Focus mode will deliver every notification.
- Background timers refresh after wake. They do not continuously poll remote providers to keep a countdown moving.

## Acceptance criteria

- Check authorized, denied, and later-disabled notification access. Join remains available in every state.
- Snooze one occurrence, edit its time, cancel it, and wake the Mac near its start. Check the expected reminder count.
- Import the same event from two sources and confirm one alert and one optional auto-open.
- Use private-title mode on the lock screen, status item, system alert, and full-screen alert.
- Test Escape, Return, reduced motion, multiple monitors, and a full-screen foreground app.
- Check idle CPU, refresh frequency, and battery impact on a real Mac. Record the workload and any limitation before making performance claims.

## Approved screens completed in this phase

| Screen ID | Name | Required behavior |
| --- | --- | --- |
| `reminder` | Small meeting reminder | Join uses the event route. Snooze applies to this occurrence. Dismiss does not cancel the meeting. |
| `full-alert` | Optional full-screen reminder | Opt-in presentation. Escape dismisses. Return opens the configured call. Titles follow the privacy setting. |
| `active` | Scheduled meeting in progress | Remaining time follows calendar times. Rejoin and the next event are always available. |
| `notification-blocked` | Notifications disabled | Provide the macOS settings path. Full-screen alerts have a separate explicit preference. |
| `auto-open` | Confirm automatic opening | The app opens the call URL at the configured time. The provider controls sign-in and admission. Opt-in per calendar. |
| `notifications` | Reminder preferences | Each escalation is opt-in. Deduplicate by canonical event occurrence across sources and recover after sleep. |
| `private-alert` | Reminder with hidden title | Show generic wording in alerts when privacy mode is enabled. Opening details is an explicit action that reveals the title. |

## External inputs and ownership

- A Mac that can be locked and put to sleep during testing. No bypass of Focus or system permission settings is assumed.

The implementation agent prepares and verifies the technical work within the authorized task. Account owners handle any required MFA, binding agreements, business verification, or provider decisions. Required release or financial authorization is obtained at the relevant action after the result is concrete.

## Deliverables and completion evidence

- Reminder and auto-open recordings
- Privacy and sleep-wake matrix
- Measured native-behavior notes

## Exit gate

The user-visible result and acceptance criteria have recorded evidence. A compile, a mock response, or a successful deployment alone does not complete this phase. Record unresolved defects and external review status.

## Handoff record

- Source revision and build or deployment tested.
- Implemented behavior and screenshots or a short demonstration.
- Checks run, their actual outcomes, and any limitations.
- Migration, configuration, and credential names without secret values.
- Open defects, external dependencies, and the next concrete action.
