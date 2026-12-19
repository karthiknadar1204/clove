# Phase 04 — Google Meet first

The user's 24 November 2026 instruction narrows this version to Google Meet. This overrides the multi-provider Phase 04 input without rewriting the historical `docs/spec/` snapshot. Zoom, Teams, native conference apps, their creation flows, and arbitrary custom provider hosts are deferred. Existing HTTPS bookmarks remain ordinary Open link actions. No provider OAuth or licensing work is started here.

## Execution order

- [x] Ground current calendar, saved-link, presentation, and storage owners.
- [x] Sketch two shapes and select one.
- [x] Apply the user's approved Google Meet scope; no additional checkpoint is required.
- [x] Implement the six Phase 04 screen identities and native opening/shortcut adapters.
- [x] Verify available domain, native API, browser opening, UI, build, and persistence checks. Keep physical runtime qualification pending.
- [x] Record evidence and stop before Phase 05.

## Selected architecture

Shape A adds browser preferences, pending-open state, choices, and shortcut registration to LocalWorkspace. It makes calendar reads own presentation and OS routing, and repeats opener decisions across rooms, rows, and keyboard commands.

Shape B gives the meeting service one owner: pure URL/rule/route values in MorrowCore; MeetingWorkspace owns choices, opening state, and persisted routing; BrowserCatalog/BrowserLauncher handle macOS; GlobalShortcuts owns Carbon registrations and recording. All entry points call the same meeting service. LocalWorkspace retains calendars, room drafts, hiding, and local overrides. Shape B is selected.

Usage: `session.openMeeting(event)` gathers all destinations; several links show the compact chooser. `meetings.open(link, route:)` validates again, resolves a saved/default route, opens via a native adapter, and reports Opened only after OS acceptance. No call admission or Google identity claim is made.

The six screens remain: opening, routing, link-rules, shortcuts, shortcut-conflict, link-choices. Quick choices, opening feedback, and conflicts stay in the 432-point popover. Detailed preferences may use the existing settings window. Rules can label and route valid Google Meet paths; they cannot turn another host into a supported meeting provider.

Calendar reading through EventKit stays available. Phase 03 Apple signing/Keychain and real Google grants remain explicitly pending. They are independent of opening existing URLs. Google Meet creation remains Phase 06, and Phase 05 licensing is not started.

Native validation covers supported installed browsers and available Chrome profiles, conservative missing-destination fallback, actual shortcut conflict retention, and wake refresh/draft preservation. Physical sleep, VoiceOver, alternate hardware, or browser combinations not actually exercised remain qualified separately.
