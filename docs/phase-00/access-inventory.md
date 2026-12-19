# Development access inventory

Checked on 23 November 2026. Installed software, a cached CLI identity, and service permissions are separate facts. No account was created, no provider grant was requested, and no cloud resource was provisioned in Phase 00.

## Local readiness

The [environment report](environment.json) records tool versions, SDK selection, compiler checks, and signing-identity counts. It excludes account emails, tokens, certificate identities, and key material.

| Access | Evidence and limit | Needed by |
| --- | --- | --- |
| Clove Git repository | Public clone and matching origin verified. The repository was empty at intake. Remote push permission is not established by cloning. | Phase 00. |
| GitHub CLI | Repository metadata is readable. The CLI reported READ access. No write test, commit, or push was performed. | Later source publication, if requested. |
| Xcode and Swift | Full Xcode is selected. Framework import checks target the proposed architectures and macOS baseline. | Phase 01. |
| Apple signing | Zero valid code-signing identities were found. No certificate, profile, or private key was created or exported. Local development does not require a Developer ID release identity. | Signed release in Phase 11. |
| Python 3 | Available for the Phase 00 verification script. | Phase 00. |

## Provider and merchant setup

| Service | Current state | Later setup and permission boundary | Phase |
| --- | --- | --- | --- |
| macOS Calendar and Reminders | No app grant exists because no app exists. | Ask for EventKit access in the app when needed. Calendar reading needs the appropriate full-access permission. Keep Reminders separate. | 02, 08 |
| Google Calendar and Meet | `gcloud` is installed and has a cached active identity. Project permissions, app OAuth clients, scopes, and test-user access for this app are not verified. | Register the supported Desktop client, use a native system-browser flow, request required scopes, and keep tokens in Keychain. Do not reuse Magnify registrations implicitly. | 03, 06 |
| Zoom | Merchant or provider account access not checked. No client registered. | Use supported Public Client OAuth with PKCE and the separate public client ID. Check hosting eligibility and production distribution requirements. | 07 |
| Microsoft Graph | Tenant permissions and app registration not checked. | Register a native public client and required delegated permissions. Check Teams account and tenant eligibility. | 07 |
| Dodo Payments | No account connection, test product, entitlement, or API permission verified for this app. | Use test mode first. Configure the $9 product and automatic License Key entitlement in Phase 05. Merchant management stays outside the Mac binary. | 05 |
| Provider public review | Not submitted. Public identity and policy pages are deferred. | Publish accurate support and privacy pages, confirm current scopes, and complete provider-specific approval where applicable. | 10 |
| Website, Search Console, and GumCLI | Optional CLIs are present as recorded in the environment report. No app property, domain, hosting, or grant is configured. | Build later on the shared brand domain. GumCLI's operator grant is separate from customer calendar access. | 10 |
| App Store Connect and Developer ID | Membership, agreements, and release permissions not checked. | Verify at the release stage. A later store build needs a separate payment and update approach. | 11 |

Do not place downloaded client-secret files, merchant API keys, provider tokens, test license keys, private calendar data, or signing material in this repository. Public client IDs and environment-specific business or product IDs can be recorded later without their secrets.

None of the deferred service checks blocks Phase 01. They remain explicit dependencies of the phases that use them.
