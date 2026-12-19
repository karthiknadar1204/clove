# Phase 01 shell architecture

The approved input is unchanged under `docs/spec/`. The product remains the working-name Morrow, inside the Clove repository.

## Presentation choice

Two shapes were considered. A SwiftUI `MenuBarExtra` could provide a compact scene with less lifecycle code. An AppKit `NSStatusItem` and `NSPopover` provide explicit ownership of pinning, Escape, geometry, status-item actions, and companion windows.

The implementation uses the second shape, as specified in Phase 01. `MenuBarController` owns the status item, popover, event monitor, display-change observer, and a `CompanionWindows` controller. The popover uses application-defined dismissal. Local Escape and mouse events and a mouse-only global monitor apply the explicit pinning policy. Opening makes the popover key and requests activation. An early open request waits for the status item’s visible anchor after layout; no activation-wait loop is used. No global event tap or accessibility permission is required by the app.

## State ownership

`ShellSession` is a main-actor observable object. It owns the shell model, in-memory drafts, preview state, appearance, and presentation callbacks. Views render state and send named actions. Closing a panel does not recreate that session.

The local `MorrowCore` package holds screen identities, phase ownership, pinning and dismissal policy, geometry, draft values, and calendar-grid presentation math. It uses no network client, cloud service, account, database, or provider credentials.

Companion windows retain their lifetime separately from the popover. Settings uses a native sidebar window. Forms and details use a reusable companion window, with drafts retained in the shared session. The DEBUG-only gallery has its own session so browsing sample states does not overwrite the main window's draft.

## Design and phase boundaries

The three main sections use native SwiftUI views at the approved 432-point reference width. The palette follows the approved light and dark colors. Popover height is constrained by the status item's actual display. Companion frames are clamped against the visible display rectangle, including negative origins.

All 64 approved IDs and 15 proposed license IDs are typed. The generated DEBUG catalog preserves the supplied screen names, purpose, and functional owner. Proposed commercial states remain marked for visual review.

Fixtures and feature previews are compiled only in DEBUG. Release has no gallery or sample meetings. Phase 01 provides no EventKit request, OAuth flow, SQLite persistence, live link opening, notification schedule, Dodo checkout, or license validation. Controls that would perform those actions explain their availability boundary.

Local storage, provider authorization, meeting operations, and licensing remain separate future responsibilities. No fake adapter or success-producing stub is introduced to impersonate them.

## Skills applied

The work uses SwiftUI Pro, architect, applicable native menu-bar guidance, Swift Concurrency Pro, Swift Testing Pro, and AppKit accessibility guidance from the repository-local library. The project uses the installed Xcode and Swift toolchain, no third-party runtime framework, and the provisional macOS 14 target. Tuist, SwiftData, Liquid Glass, and a notch interface are not introduced by reading their reference material.
