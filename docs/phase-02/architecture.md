# Phase 02 architecture and boundary

Phase 01's manual UI/VoiceOver and hardware checks remain pending. The user explicitly authorized Phase 02; no prior check is relabeled complete.

Two persistence shapes were considered: putting database and EventKit operations into the existing main-actor shell, or keeping native objects and SQLite behind separate serialized owners with Sendable value snapshots. The latter keeps fetching and disk I/O out of SwiftUI rendering and permits independent failure/migration tests.

- `EventKitCalendarSource` is an actor owning its EKEventStore. Only Sendable calendar/event values cross its boundary. Full access is requested only from the explanation screen. Reading uses bounded windows and no event mutations.
- `LocalStore` is an actor owning one native SQLite connection. Versioned transactions, migration backups, per-source last-good snapshots, and refresh generations prevent lost data and late results overwriting a newer selection.
- `LocalWorkspace` is the main-actor observable owner of loaded data, consent state, source health, local actions, and refresh lifetime. `ShellSession` retains presentation and drafts. Preferences use UserDefaults; no credentials exist in this phase, so no token or license data is written to SQLite or preferences.
- Date-only all-day intervals have an exclusive end and retain their source zone. Occurrence identities include source/account/calendar/provider ID and original recurrence anchor. Similar titles/times never merge. Explicit, fully qualified provider identities are required for cross-source canonical merging.
- DEBUG gallery sessions retain the approved fixtures and all 79 layouts. Ordinary Debug and Release launches use the real local workspace. Existing preview tests explicitly opt into fixtures.
- Source diagnostics contain safe categories, counts, timestamps, and versions. They exclude titles, attendees, meeting URLs, and provider tokens.

Basic default-browser opening and copying of validated links is local functionality. Custom app/browser/profile routing, global shortcuts, provider OAuth, meeting writes, Reminders consent, notifications, and licensing remain with their later functional owners. Calendar edit rights are displayed; editing is not falsely implemented here.

SQLite failure never silently resets the database. Retry, revealing the local files, and redacted diagnostics provide a recovery path. Backups preserve the prior schema before migration. Live test reports must never include personal calendar contents.
