# Native Google and license acceptance

Follow-up on 24 November 2026. Phase 06 stays active; Phase 07 is not started.

## Verified with the actual app

| Check | Observed result |
| --- | --- |
| Development signing | Apple Development certificate, real Personal Team, automatic Debug signing, and Xcode-managed provisioning profile |
| Keychain capability | `MorrowDebug.entitlements`; the signed app contains its real application identifier and team identifier |
| Native storage probe | Add/read, update/read, and scoped delete all pass against the data-protection Keychain |
| AppAuth boundaries | PKCE S256, fresh state, loopback port, invalid-state/redirect rejection, and valid callback handling pass |
| Dodo activation | The previously purchased $9 sandbox key activates in the signed app without a license bypass |
| Google authorization | Two registered test accounts return to Morrow; the primary host grants Calendar reads, Meet creation, and owned-event writes |
| Calendar data | Four direct Google calendar snapshots refresh successfully across two accounts |
| Process restart | A fresh signed process reuses the Google connection and active Dodo license from Keychain without another sign-in |
| Account separation | The sandbox buyer identity differs from the connected Google identity |
| Test cleanup | The sandbox key is active; only the previous disposable revocation-probe instance was deactivated |
| Standalone Meet | The native compact creation flow returns a real Meet link without creating an event or inviting guests |
| Calendar event | A labelled disposable event is created with a ready Meet conference and the user's other account as its reviewed guest |
| Invitations | Google accepts the send request; the same test event appears in both accounts' calendar reads. Email delivery is not asserted |
| Edit | The native editor reloads and changes the test event title; a fresh Google GET confirms the new title, original event ID, and original Meet link |
| Wrong-account upgrade | A grant returned for another account is rejected without replacing the primary host connection |
| Cancelled reconnect | Cancelling preserves both connections, grants, cached data, and the existing event |
| Revocation and restoration | Google-side revocation disconnects only the secondary account; its own new consent restores it while the primary stays active |
| Forced real refresh | The Debug acceptance check marks only the local expiry as expired, then the normal connection manager performs a real Google token exchange and validates the account |
| Lost insert response | One real guest-free event is inserted; the test discards its successful response locally. The journal records unknown, refuses a duplicate retry, and recovers the same event using Google's GET |

The signing certificate alone did not fix storage. Xcode initially signed an app with only `get-task-allow`. Adding the Keychain capability produced the required managed profile and real application identifier. The same native storage probe then passed. No legacy Keychain, plaintext fallback, fabricated Team ID, app login, or license bypass was introduced.

Only Debug signing changed. The development profile expires on **1 December 2026**; automatic signing must reprovision it when needed. This is development testing, not a signed distribution release.

## Access error and resolution

The supplied screenshot showed `403 access_denied` for the secondary account, while only the primary account was in the development test-user list. Both accounts were added under **Google Auth Platform → Audience → Test users**, keeping the project **External / Testing**. Public verification was not required to resolve this development-account error.

The first retry returned the secondary account while replacing the primary connection. Morrow rejected that identity change. Retrying with the original host succeeded; adding the other account separately then established the two-account connection.

The earlier note that the user deferred creation consent is historical and has been superseded. The user has now completed both capability grants and the secondary-account restoration.

## Remaining acceptance and release work

The complete reviewer recording remains pending. Scope denial is covered by controlled tests; a live granular-scope denial has not been claimed. Choosing Google's **Back to safety** on a later test warning did not return a callback in the observed interval; cancelling the native attempt preserved both existing grants. Record this as cancellation, not a successful scope-denial check.

Public brand/domain verification, sensitive-scope submission, and approval stay in Phase 10. Other physical runtime qualifications retain their previously recorded status. None of these are evidence that development Meet or owned-calendar writes are still unapproved: those development grants are now active and exercised.

Labelled disposable Calendar events remain for inspection: the edited guest test and guest-free response-loss test runs. The standalone Meet space also exists. The checks did not delete or modify unrelated events.

## Evidence and reproduction

[The sanitized native acceptance record](native-acceptance.json) contains the tested binary hash, signing facts, and observed outcomes. Local screenshots and reports remain in ignored `build/phase06/`; they contain no credential values in the checked reports.

The Debug-only `--google-read-report` probe runs after normal app startup. It uses actual stored credentials, re-reads the edited test event from Google, records only status/count/timestamp fields, and exits. It performs no provider event writes. Adding `--google-force-refresh` changes only the local expiry metadata to exercise the normal refresh path; credentials remain in Keychain. No Google or licensing fixture is selected.

```sh
xcodebuild -project Morrow.xcodeproj -scheme Morrow -configuration Debug \
  -derivedDataPath build/Phase06Signed -allowProvisioningUpdates build \
  > build/phase06/signed-acceptance-build.log 2>&1

build/Phase06Signed/Build/Products/Debug/Morrow.app/Contents/MacOS/Morrow \
  --google-read-report "$PWD/build/phase06/native-read-restart.json" \
  --google-force-refresh \
  > build/phase06/native-read-restart.log 2>&1
```

Require an active usable license, both fixture flags false, two ready accounts, four direct calendar snapshots, both capability-grant flags true, the forced-refresh flag true, and the test-event reconciliation/identity flags true. The report separately distinguishes invitation request acceptance, the invited Calendar copy, and unverified email delivery.

`--google-timeout-report PATH` is an explicitly mutating Debug acceptance command: it inserts one new labelled, guest-free event. It must not be included in a routine read-only check. The command refuses to replace an unrelated or modified draft. It requires an unchanged receipt from an earlier labelled acceptance event and restores that prior test draft after the check. `NativeGoogleTimeoutProbe` calls the real API exactly once and injects response loss locally; its report must show one insert, the refused duplicate retry, a successful same-ID GET reconciliation, and restored prior draft. Both probes are excluded from Release.

The independent review found that status reconciliation could replace unrelated unsent work through the shared draft row. `saveGoogleOperation` now promotes only a matching retained draft. The regression runs `reconciliationPreservesUnsentDraft` with a new draft and unsent edits to the same event. Both cases fail before the fix and pass afterward. The complete core suite passes. The native read report also checks that its retained draft is unchanged.

The first preservation check exposed second-fraction normalization in the test draft comparison and reported failure. The probe now validates its input before storing the comparison value. The failed report remains in ignored `build/phase06/native-timeout-draft-failure.json`; it is not counted as a passing result.

The Phase 05 revocation result remains historical evidence. Its test key was deliberately restored for this follow-up, so do not describe that key as currently disabled.
