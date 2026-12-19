# Phase 08. Complete scheduling, editing, recurrence, and Reminders

[Master specification](../Morrow-Complete-Spec.md) · [Service setup](../Service-Access-and-SEO.md)

Status: **not started**. Dependencies: 07.

## Objective and user-visible result

The full scheduling UI performs real capability-aware operations and preserves user work through partial failures.

## Entry criteria

- Phase 07 has its completion evidence, or an independent prerequisite is explicitly tracked as pending.
- Existing working behavior remains usable. External review may continue separately, but an unapproved integration cannot be described as production-ready.

## Implementation sequence

1. Implement schedule forms with destination calendar, conference host, title, time zone, start, duration, guests, and a review step. Validate rights before enabling a mutation.
2. Fetch the requested date range before checking conflicts. Distinguish a confirmed free slot from a partially loaded or stale result.
3. Use IANA time zones and the event date for daylight-saving conversion. Show local dates as well as times. Never present time conversion as guest availability.
4. Implement supported recurrence rules with an end condition and an occurrence preview. Expose single-occurrence, future-occurrence, or whole-series edits only where the provider supports them.
5. Implement create, edit, delete, saved-details, partial-success, and write-error paths. Preserve the original values and provider identity when reopening an existing event.
6. Add a bounded local quick-add grammar with an editable preview. An ambiguous date must ask for a choice rather than silently create an event.
7. Add optional Apple Reminders through public EventKit APIs with a separate permission request. Support the fields that the public API exposes and direct advanced operations to Apple's app.
8. Recheck the complete screen inventory. Previously created previews must now resolve to the real source data and operation outcomes.

## Technical requirements and boundaries

- Mutations have a durable local operation ID, a draft, provider IDs when known, and reconciliation state. Cancellation or a timeout is not automatically safe to retry.
- Conflict checks cover the user's selected, readable calendars over the requested interval. They do not claim all guests are free.
- EventKit operations use public capabilities. Where EventKit cannot create or manage guest invitations, the app offers the provider action instead of a fake invitation control.
- Recurring source IDs and original occurrence starts survive edits and exceptions. The chosen edit scope is repeated in the final confirmation.
- The Reminders integration is optional for the user. It still has a defined implementation phase in the full-scope plan.

## Acceptance criteria

- Create, reopen, edit, and delete a real event for every advertised writable provider. Check invited and read-only events too.
- Check a future date outside the default cache window, a stale calendar, an overlap, and a conflict override.
- Check daylight-saving transitions, a meeting spanning midnight, an all-day range, and two displayed time zones with different local dates.
- Edit and cancel a single recurring occurrence. Check supported series scopes and ensure unsupported scopes do not appear.
- Fail conference creation after saving an event. Recover using the existing event ID and preserve the draft after a rejected write.
- Parse supported quick-add phrases and ambiguous input. Review always precedes a provider write.
- Allow and deny Reminders permission, create and complete a reminder, and verify denial leaves calendar use intact.

## Approved screens completed in this phase

| Screen ID | Name | Required behavior |
| --- | --- | --- |
| `schedule` | New meeting | Invite details are reviewed before the provider write. Native changes are enabled only for a capable source. |
| `conflict` | Conflict detection | Fetch the requested date range. Offer a free slot or an explicit Schedule anyway path. |
| `timezones` | Compare time zones | Display a preview rather than claiming attendee availability. Daylight-saving offsets use the chosen event date. |
| `recurrence` | Repeat rule | Offer only rules supported by the destination. Show the next occurrences before saving. |
| `review` | Review and send invitations | The prototype simulates the outcome. Production tracks event creation, conference readiness, and invitation delivery separately. |
| `saved` | Meeting saved | Creation returns an event identity before further actions. Reopening goes to that event. |
| `editing` | Edit an owned meeting | Editing begins from a real writable source event. Unsupported provider edits are directed to the provider instead. |
| `series` | Choose recurrence scope | Only supported scopes appear. The selected scope is shown again before save or cancellation. |
| `delete` | Cancel a meeting | Only an organizer/writable calendar event exposes cancellation. A confirmation is required before the provider write. |
| `partial` | Partial creation recovery | Retry only the failed operation against the existing event ID. Never create a duplicate event to recover. |
| `quick-add` | Natural-language quick add | This sample parses one prepared phrase. Production would use a tested local grammar with an editable preview. |
| `saved-details` | Saved event receipt | Preserve the provider event ID and show the confirmed time, recurrence, source and request outcome. |
| `write-error` | Save rejected or outcome unknown | A timeout is reconciled against the operation/event ID before allowing a repeated create request. |
| `reminders` | Apple Reminders list | Uses public EventKit capabilities and a separate Reminders permission. Advanced unsupported fields remain in the Apple app. |
| `new-reminder` | Create a reminder | First use requests Reminders permission. Save, completion, and recurring changes use public API-supported semantics. |
| `reminder-permission` | Separate Reminders permission | Denied Reminders access leaves calendar meetings working. Recovery uses System Settings. |

## External inputs and ownership

- Dedicated provider test calendars, test guests who expect invitations, and a test Reminders list.

The implementation agent prepares and verifies the technical work within the authorized task. Account owners handle any required MFA, binding agreements, business verification, or provider decisions. Required release or financial authorization is obtained at the relevant action after the result is concrete.

## Deliverables and completion evidence

- Provider-by-operation acceptance matrix
- Recurrence and time-zone checks
- Partial-write recovery demo
- Public EventKit Reminders demo

## Exit gate

The user-visible result and acceptance criteria have recorded evidence. A compile, a mock response, or a successful deployment alone does not complete this phase. Record unresolved defects and external review status.

## Handoff record

- Source revision and build or deployment tested.
- Implemented behavior and screenshots or a short demonstration.
- Checks run, their actual outcomes, and any limitations.
- Migration, configuration, and credential names without secret values.
- Open defects, external dependencies, and the next concrete action.
