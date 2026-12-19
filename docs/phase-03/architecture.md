# Phase 03 architecture

The compact menu-bar interaction update remains authoritative. The five screens are `provider-picker`, `auth`, `accounts`, `reconnect`, and `disconnect`. They use the existing violet components and 432-point popover. Preferences may link back into that popover.

Two structures were considered: adding provider authorization directly to `LocalWorkspace`, or a separate provider connection owner. The second keeps EventKit permission, Google grants, and licensing independent. It does not need an app account or backend.

- `ProviderWorkspace`: main-actor presentation and authorization lifetime; accepts a Desktop client JSON only into Keychain.
- `GoogleOAuthClient`: AppAuth 3.0.0 request, PKCE, state validation, token exchange/refresh, 180-second loopback lifetime, cancellation. A small external-user-agent adapter opens the system browser. AppAuth owns protocol validation and the loopback server.
- `ProviderConnectionManager`: actor coordinating stable Google subjects, independent credential references, refresh coalescing, reconnect identity checks, disconnect/revocation, and generation checks.
- `LocalStore`: SQLite connection metadata, selected calendar IDs, capabilities, health, and explicit revision checks. No credentials or license identities.
- `KeychainCredentialStore`: native Security operations on its own actor; data-protection Keychain, explicit device-only accessibility, exact service/account operations, add-or-update, no fallback to plaintext or the legacy Keychain.
- `GoogleCalendarConnectionAPI`: ephemeral URLSession, bounded timeouts, authenticated userinfo, paginated calendar list, and a read-only event-list capability probe requesting only the response kind. No event contents are logged or written by this demonstration.

The connection demonstration does not synchronize Google events into the agenda. Full direct Calendar synchronization and Google Meet creation remain Phase 06. Phase 04 joining/routing/shortcuts are untouched.

Reconnect uses the provider subject, never the email label or a purchase identity. Each replacement grant gets a new Keychain reference. Refresh results are rejected after disconnect, reconnect, or calendar-selection changes. Metadata updates use explicit revisions instead of comparing JSON encodings of unordered sets.

The selected scopes are `openid`, `email`, `calendar.calendarlist.readonly`, and `calendar.events.readonly`. No profile scope, calendar-write permission, Meet permission, Gmail, or search-console access is requested.

AppAuth is pinned exactly, with its upstream Apache 2.0 license preserved. The dependency’s relevant state/PKCE/loopback paths were inspected; no independent external security audit is claimed. Native boundary checks exercise that library directly.

## Security references used

- `.agents/skills/swift-security-expert/references/keychain-fundamentals.md`: exact-key CRUD, status handling, background actor, macOS data-protection routing.
- `credential-storage-patterns.md`: atomic token-pair storage and refresh coalescing. The delete-then-add sample contradicts the skill’s core rule; this implementation uses native update.
- `keychain-access-control.md`: AfterFirstUnlockThisDeviceOnly for background calendar checks.
- `testing-security-code.md`: disposable scoped Keychain probes and injected failure tests.

Keychain cleanup never enumerates or deletes unrelated entries. Reinstall cleanup based solely on a UserDefaults first-launch flag would remove valid grants and is not used.
