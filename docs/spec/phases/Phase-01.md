# Phase 01. Build the native menu-bar shell

[Master specification](../Morrow-Complete-Spec.md) · [Service setup](../Service-Access-and-SEO.md)

Status: **not started**. Dependencies: 00.

## Objective and user-visible result

A real Mac app opens from the status bar and matches the approved visual design using clearly marked development fixtures.

## Entry criteria

- Phase 00 has its completion evidence, or an independent prerequisite is explicitly tracked as pending.
- Existing working behavior remains usable. External review may continue separately, but an unapproved integration cannot be described as production-ready.

## Implementation sequence

1. Create the Xcode app and a small domain module. Separate native UI, local storage, calendar providers, provider authorization, and licensing responsibilities.
2. Implement NSStatusItem and an AppKit-hosted SwiftUI popover. Primary click opens the agenda. Outside click and Escape close it unless pinned.
3. Reproduce the approved spacing, typography, colors, cards, calendar grid, saved-link rows, and light and dark modes. The reference width is 432 points, with height constrained to the actual screen.
4. Implement native companion windows for settings, forms, and longer details. Preserve drafts when the popover closes. Avoid a large dashboard window as the default experience.
5. Create previews for every approved screen. Route real actions only when their owning phase is implemented. Development fixtures must never appear as customer calendar data.
6. Add proposed purchase, license-entry, activation, deactivation, offline, and recovery states in the same visual system. These are additions to the 64 approved screens and need visual review. Do not add app-signup or app-login screens.
7. Add keyboard navigation, VoiceOver labels, visible focus, reduced-motion behavior, and usable layouts for smaller displays and long event titles.

## Technical requirements and boundaries

- UI state is explicit: loading, empty, ready, stale, permission denied, and failed are different states.
- MenuBarController owns status-item and popover lifetime. Feature views render state and send actions. Provider requests do not block opening the popover.
- Fixtures are restricted to previews and development builds. A shipping control must perform its stated action or explain a real capability limit.

## Acceptance criteria

- Open and close the app from the status item, click outside, pin it, unpin it, and press Escape.
- Move between monitors and Spaces. Check visible placement with a crowded menu bar and both light and dark appearance.
- Compare native Meetings, Calendar, and Saved links screenshots with the approved design at the same size.
- Navigate the main flow without a mouse and read primary actions with VoiceOver.
- The screen inventory contains all 64 approved IDs plus a separately labeled list of proposed license states.

## Design coverage

All 64 approved screens receive native development previews. Real behavior belongs to the functional owners in the master screen inventory. Previews do not prove live provider behavior.

## External inputs and ownership

- Xcode is present. Apple account and release-signing credentials have not been checked.

The implementation agent prepares and verifies the technical work within the authorized task. Account owners handle any required MFA, binding agreements, business verification, or provider decisions. Required release or financial authorization is obtained at the relevant action after the result is concrete.

## Deliverables and completion evidence

- Runnable native development build
- Screenshot comparison
- Navigation and accessibility checklist

## Exit gate

The user-visible result and acceptance criteria have recorded evidence. A compile, a mock response, or a successful deployment alone does not complete this phase. Record unresolved defects and external review status.

## Handoff record

- Source revision and build or deployment tested.
- Implemented behavior and screenshots or a short demonstration.
- Checks run, their actual outcomes, and any limitations.
- Migration, configuration, and credential names without secret values.
- Open defects, external dependencies, and the next concrete action.
