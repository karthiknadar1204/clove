# Phase 04. Finish joining, routing, and shortcuts

[Master specification](../Morrow-Complete-Spec.md) · [Service setup](../Service-Access-and-SEO.md)

Status: **not started**. Dependencies: 03.

## Objective and user-visible result

The local app is useful day to day: users can find a meeting, choose its destination, and open it from the menu bar.

## Entry criteria

- Phase 03 has its completion evidence, or an independent prerequisite is explicitly tracked as pending.
- Existing working behavior remains usable. External review may continue separately, but an unapproved integration cannot be described as production-ready.

## Implementation sequence

1. Extract conference destinations from structured provider data, location, and descriptions. Label ordinary links as Open link rather than Join.
2. Validate HTTPS host and path rules. Reject executable schemes, misleading suffix matches, and unsupported destinations.
3. Support multiple links per event. Preserve the chosen destination and show which browser or meeting app receives it.
4. Implement browser routing and the supported browser-profile choices. Safari uses its current browser session. Keep a safe default-browser fallback.
5. Register global and in-app shortcuts. Detect conflicts without replacing a working binding with a failed one.
6. Implement local link overrides and reversible hiding. Make clear whether a link changes a local view or the shared provider event.
7. Create the first useful internal build. It combines the approved UI, real local events, saved links, local provider connections, and honest capability messages.

## Technical requirements and boundaries

- Opening a URL is the observable success. The app cannot claim that a person entered the call, authenticated to the correct provider account, or was admitted.
- Joining an existing Google Meet, Zoom, or Teams URL does not require hosting-provider OAuth. Creating new meetings does.
- Custom rules extend recognition and routing. They do not grant meeting-creation or calendar-write capabilities.

## Acceptance criteria

- Open real test Google Meet, Zoom, and Teams URLs using supported routes, including a missing native-app fallback.
- Check an ordinary URL, several meeting links, malformed input, a deceptive hostname, and a blocked URL scheme.
- Register a conflicting shortcut and confirm the previous shortcut still works.
- Use the app through sleep and wake, close the popover during navigation, and reopen without losing a draft.
- Verify the UI says Opened rather than Joined. It must not imply attendance tracking.

## Approved screens completed in this phase

| Screen ID | Name | Required behavior |
| --- | --- | --- |
| `opening` | Opening the right call | Opening the meeting URL does not prove the user joined the call. A fallback link remains available. |
| `routing` | Browser and app destinations | Only supported browser profiles are listed. Safari follows its current session; native meeting apps may ask for identity. |
| `link-rules` | Custom meeting-link rules | Match allowed HTTPS hosts and paths, then label and route the call link. Never open arbitrary script schemes. |
| `shortcuts` | Keyboard shortcuts | Record shortcuts explicitly. A conflict leaves the previous working binding in place. |
| `shortcut-conflict` | Shortcut conflict | Choose another binding or keep the old one. Shortcut labels in the product must update with the saved binding. |
| `link-choices` | Choose a detected call link | A trusted host/path match is labeled Join. Ordinary URLs are labeled Open link. |

## External inputs and ownership

- Installed browser and meeting-app combinations chosen for support. The support list must match what is actually tested.

The implementation agent prepares and verifies the technical work within the authorized task. Account owners handle any required MFA, binding agreements, business verification, or provider decisions. Required release or financial authorization is obtained at the relevant action after the result is concrete.

## Deliverables and completion evidence

- First useful internal build
- Link-recognition cases
- Routing and shortcut demo

## Exit gate

The user-visible result and acceptance criteria have recorded evidence. A compile, a mock response, or a successful deployment alone does not complete this phase. Record unresolved defects and external review status.

## Handoff record

- Source revision and build or deployment tested.
- Implemented behavior and screenshots or a short demonstration.
- Checks run, their actual outcomes, and any limitations.
- Migration, configuration, and credential names without secret values.
- Open defects, external dependencies, and the next concrete action.
