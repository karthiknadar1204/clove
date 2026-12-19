# Phase 03 — Local provider connections

Phase 03 is implemented and its available implementation checks pass. **Phase acceptance remains pending** because the account owner deferred Apple signing. The native data-protection Keychain returns `-34018` for the current ad-hoc build, so a real Google Calendar grant and its restart/recovery checks have not been completed. Phase 04 has not started.

## Implemented result

The five owned screens—provider picker, authorization, accounts, reconnect, and disconnect—stay inside the 432-point menu-bar popover and use the approved violet components. Settings links into that compact flow. No Morrow login, Neon database, authentication backend, or licensing dependency was added.

Google authorization uses pinned AppAuth 3.0.0, generated state and S256 PKCE, a random loopback port, a three-minute deadline, cancellation, and safe retry messages. The provider connection actor separates Google subjects and credential references, rejects the wrong reconnect identity, coalesces refreshes, and discards responses from obsolete grants. Credential pairs are written atomically through native Keychain add-or-update operations on a separate actor. There is no plaintext or legacy-Keychain fallback.

SQLite schema 4 adds provider metadata, explicit update revisions, selected calendar IDs, health, and a durable credential-cleanup queue. Disconnect keeps other sources, saved links, drafts, and the last successful cache. Local disconnect and upstream Google revocation are separate actions. Interrupted credential deletion can be retried. Existing migrations and local-data recovery tests remain in place.

The read-only Google client fetches verified account identity and readable calendar metadata, handles bounded pagination, and probes event-list permission using only the response kind. **Full direct Google agenda synchronization and Meet creation remain Phase 06.** Phase 04 routing/shortcuts and Phase 05 payments are untouched.

The dedicated Google development project, Calendar API, Desktop client, and test-user registration are prepared. See [development access and exact resume steps](development-access.md) for the scope register and setup details. The consent screen is in Testing mode. No public verification or real user Calendar authorization was submitted.

## Verification

[Machine-readable verification](verification.json) records 16 passing checks and two external gates. [Build evidence](build-evidence.json) records source/artifact hashes and the tested toolchain.

| Check | Actual result |
| --- | --- |
| Swift core suite | **62 tests in 10 suites passed** |
| Five Phase 03 native UI scenarios | **All passed**: two accounts/selection/disconnect, cancel, denied consent, wrong reconnect identity, missing client configuration |
| Five Phase 02 regression scenarios | **All verified across the combined run and focused search rerun**: the final combined bundle was 9/10; its search scenario passed in the focused rerun after the test helper stopped reopening an already visible popover |
| Native AppAuth boundaries | **Seven checks passed**: loopback, fresh state, S256 PKCE, invalid-state rejection, wrong-redirect rejection, valid callback acceptance, and no token exchange in the isolated probe |
| Native Keychain | **Blocked**: initial add returned `-34018`; update/delete could not be exercised |
| Real Google grant/restart/recovery | **Pending** Apple Development signing and account-owner consent |
| Native builds | **Debug and universal arm64 + x86_64 Release passed**, macOS 14 deployment target |
| Release isolation | Controlled providers, fixture credentials, probe flags, and fixture labels are excluded; ad-hoc signature verifies |
| Approved inputs and skills | 34 captured spec files unchanged; 121 installed skills and 1,227 locked files verified |
| Credential hygiene | Registered Desktop client value absent from Git-eligible repository files; downloaded configuration is ignored and mode 0600 |

UI result bundles remain in ignored `build/Phase03-Final.xcresult`, `build/Phase03-Search-Retry.xcresult`, and `build/Phase03-Auth-Return.xcresult`. The two authorization-return scenarios were also rerun after return-to-app handling was added. Earlier failed diagnostic runs are retained there as well. [Verification notes](verification-notes.md) explain the native disclosure and test-helper corrections. UI recordings and full desktop images are not checked in.

The provider UI scenarios use explicitly labeled **volatile in-memory fixtures**. They do not prove real Google authorization or credential durability. Core tests reopen SQLite with an isolated credential double; the real signed-app restart acceptance test remains pending.

Runtime UI checks were on arm64 macOS 27.2.1. Intel and older-macOS runtime qualification, VoiceOver, physical displays/Spaces, and earlier phases’ remaining manual checks are not promoted to passing by these results.

## Screenshots

These are actual native popovers with controlled data. Screenshot exports remove the surrounding desktop and preserve the test label.

- [Provider picker](screenshots/phase03-provider-picker.png)
- [Waiting for authorization](screenshots/phase03-auth.png)
- [Two separate accounts](screenshots/phase03-two-accounts.png)
- [Calendar selection](screenshots/phase03-expanded-calendars.png)
- [Reconnect](screenshots/phase03-reconnect.png)
- [Disconnect and explicit revocation](screenshots/phase03-disconnect.png)
- [Missing development configuration](screenshots/phase03-client-setup.png)

## Re-run and resume

```sh
python3 scripts/verify_phase03.py \
  --ui-result build/Phase03-Final.xcresult \
  --ui-result build/Phase03-Search-Retry.xcresult \
  --ui-result build/Phase03-Auth-Return.xcresult \
  --native-report build/phase03/native-provider-probe-final.json
```

This rebuilds/tests the implementation and reports the live-provider gates separately. Use a fresh result-bundle path for a new native UI run; see the root README. The skills inventory flag now verifies the installed library independently of the historical installation-only Phase 01 gate. The default installer verifier retains its original gate.

To finish this phase later, follow [development access](development-access.md): add an Apple account/team in Xcode, produce a properly signed development build, pass the scoped native Keychain probe, then approve Google’s read-only Calendar grant in the system browser. Record actual same-app restart reuse, multiple eligible identities, and live recovery before marking Phase 03 complete. Do not begin Phase 04 automatically.

[Architecture and loaded security references](architecture.md) describe the code boundaries. [AppAuth license](AppAuth-LICENSE.txt) preserves the new dependency’s terms.
