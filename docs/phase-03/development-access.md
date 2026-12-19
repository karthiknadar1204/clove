# Development connection setup

Follow-up: Phase 06 now verifies Personal Team Debug signing, native Keychain, real Google read consent, and credential reuse after restart. See [current native acceptance](../phase-06/native-acceptance.md). The initial Phase 03 observations below remain historical evidence.

## Prepared Google registration

- Project: `morrow-clove-dev-6f81` (Morrow Development), created for this app on 2026-11-23.
- Calendar API: enabled. No billing account was linked by this work.
- OAuth audience: External, **Testing**. Not published or submitted for public verification.
- Consent name: Morrow Development.
- Desktop client: Morrow macOS Development.
- The account owner explicitly approved the User Data Policy and development registration in this chat.
- At the Phase 03 handoff, no Google Calendar grant had been completed. A dedicated Morrow read grant was subsequently verified in Phase 06; Magnify/Search Console credentials were not reused.

Downloaded client configuration is in the ignored `build/phase03/google-desktop-client.json`, with mode 0600. It must not enter Git, diagnostics, screenshots, or release assets. The Google-issued Desktop client value is public-client configuration rather than a confidential server credential; Morrow still imports the complete configuration into Keychain for development. No confidential web/server client is supported.

## Scope and disclosure register

| Scope | Purpose in Phase 03 | Where data goes |
| --- | --- | --- |
| `openid` | Stable provider subject from authenticated Google userinfo | Local connection record |
| `email` | Verified account label; never a license or app-login identity | Local connection record |
| `https://www.googleapis.com/auth/calendar.calendarlist.readonly` | List readable calendars and choose them per connection | Local calendar metadata |
| `https://www.googleapis.com/auth/calendar.events.readonly` | Check the event-list permission using `maxResults=1&fields=kind` | Only success/health is recorded |

No event title, attendee, notes, or meeting-link payload is requested by the connection probe. Credentials remain in device-bound Keychain; the local SQLite metadata contains only references, identity, calendar selection, health, and timestamps. The existing EventKit agenda cache remains local. Revoking a Google grant is a separate explicit action and can affect that Google account’s Morrow grants on other devices.

Later Phase 06 calendar/Meet capabilities must reassess scopes and disclosures. Public branding URLs, domain verification, privacy policy publication, and Google sensitive-scope review remain Phase 10. Google Testing grants for sensitive scopes can have limited lifetimes; expiry is a reconnect state, not an app-login failure.

## Reproduce development signing

The real native probe returned Keychain status **-34018** (`errSecMissingEntitlement`) for the ad-hoc build. `security find-identity -v -p codesigning` reported no valid identities. Xcode showed no Apple account. The user chose to defer adding one; no Apple account or signing certificate was created.

1. Open `Morrow.xcodeproj` in Xcode.
2. Click the blue Morrow project at the top of the Project navigator.
3. Select **TARGETS → Morrow → Signing & Capabilities**.
4. Add your Apple developer account through **Add Account…**; handle its credentials, MFA, and agreements yourself.
5. Enable automatic signing and choose your actual development team. Use the existing development bundle ID unless Xcode reports a registration conflict.
6. Let Xcode produce an **Apple Development** signed build with its real `com.apple.application-identifier` entitlement. If it needs an explicit Keychain capability/profile, use Xcode’s supported signing configuration. Do not invent a Team ID, disable protections, or fall back to plaintext/legacy Keychain.
7. Re-run the native probe below. All three Keychain checks must pass before real OAuth.

This is development signing, not App Store submission, notarization, or release qualification.

## Resume the real Google acceptance check

1. Build Debug after signing, and run the native probe in an isolated data directory:

   ```sh
   build/Phase03DerivedData/Build/Products/Debug/Morrow.app/Contents/MacOS/Morrow \
     --local-test-backend --data-directory /tmp/clove-phase03-keychain-check \
     --provider-probe "$PWD/build/phase03/native-provider-probe.json"
   ```

2. Read the report. `keychain_add_read`, `keychain_update_read`, and `keychain_scoped_delete` must all be true. The probe uses only disposable credentials under a unique test service; it never enumerates user credentials.
3. Quit other Morrow development copies. Launch the signed app with `--provider-setup`, or open Settings → Provider connections → Add Google connection.
4. Choose **Import Desktop client JSON**, selecting the ignored downloaded file. Importing it writes only to Keychain. This development setup is not a customer onboarding requirement for a finished distribution build.
5. Choose **Connect Google**. The app opens the system browser and listens on a random loopback port for at most three minutes.
6. The account owner approves the new grant at that point: verified email/subject and the two read-only Calendar permissions, no calendar changes. Use the registered test account. A Google unverified-app security interstitial, if presented, must be handled by the account owner.
7. Confirm the app returns to its compact Accounts popover with the expected identity and calendar list. No app account/login is created.
8. Select a calendar, quit normally, reopen the **same signed app/data directory**, and use **Check**. Record successful reuse/refresh without another consent page. Do not save private calendar contents as evidence.
9. Verify a second eligible Google identity, reconnect with the original identity, Google-side revocation and recovery, cancellation, denied/partial scopes, and offline retry. The controlled tests cover these state transitions, but cannot replace real provider evidence.
10. Test local disconnect separately from upstream revocation. Preserve other sources, saved links, drafts, and cached data. Do not revoke a real grant as part of unattended tests without the account owner’s approval.

The app’s normal agenda still reads EventKit. Full direct Google synchronization/Meet creation belongs to Phase 06. Stop before Phase 04 unless separately authorized.

## Primary implementation references

- [Google Desktop OAuth](https://developers.google.com/identity/protocols/oauth2/native-app): supported client, PKCE, loopback redirect, and refresh/revocation.
- [CalendarList.list](https://developers.google.com/workspace/calendar/api/v3/reference/calendarList/list): page size, readable access roles, and calendar-list scope.
- [Events.list](https://developers.google.com/workspace/calendar/api/v3/reference/events/list): read-only event permission and response kind.
- [Google scope registry](https://developers.google.com/identity/protocols/oauth2/scopes#calendar): the granular read-only scopes.
- [AppAuth 3.0.0](https://github.com/openid/AppAuth-iOS/releases/tag/3.0.0): the pinned native OAuth library.
- [Apple TN3137](https://developer.apple.com/documentation/technotes/tn3137-on-mac-keychains): macOS data-protection Keychain and code-signing identity.
