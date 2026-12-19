# Menu-bar interaction update — 23 November 2026

The user rejected the large detached saved-link form shown during Phase 02. This decision supersedes the captured spec's generic companion-window choice for quick tasks; `docs/spec/` stays an unchanged historical input.

- Saving/editing bookmarks, searching, reading event details, onboarding/Calendar consent explanations, calendar selection, and hidden-occurrence recovery stay inside the 432-point menu-bar popover.
- The saved-link editor has two primary fields: name and link. Optional host information uses More options. It uses a compact height, a Back action, and a clear Save action.
- Larger text and longer content scroll within the popover. Root state changes reset content scrolling. Drafts remain in session/local storage.
- Preferences and detailed diagnostics can use native companion windows. Quick meeting creation and scheduling must use compact in-popover steps with progressive disclosure when their owning phases are built.
- The intended provider flow is connect Google from the app once, consent in the system browser, then create the Meet link inside the app. Pasting a link remains an optional bookmark action; it is not the intended primary meeting-creation workflow.
- No Google grant or meeting-creation API is implemented in Phase 02. Provider work remains in its authorized later phases. No embedded credential webview or app-account login is introduced.

The violet design, native controls, 64 screen identities, and 15 separately proposed license states remain. The old design gallery is a reference artifact; this update controls current quick-task presentation.

Google references: [native-app OAuth and PKCE](https://developers.google.com/identity/protocols/oauth2/native-app) explains the system-browser authorization flow; [Calendar event creation](https://developers.google.com/workspace/calendar/api/guides/create-events) supports creating Meet conference details from an authorized client. These document the future implementation, not a completed integration.
