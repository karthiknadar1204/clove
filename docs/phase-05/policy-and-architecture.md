# Phase 05 policy and architecture

The user approved this policy on 24 November 2026: $9 once, no expiry, two active Macs, and 30-day offline grace after a successful check. All Dodo work is test mode only. The requested Dodo project is meetpaw. Trial, included updates, refunds, and public support terms are not decided. No live sales, Phase 06, app login, database service, merchant secret in the app, or custom license server is authorized.

The captured docs/spec snapshot stays unchanged. This record supersedes its undecided duration, device-limit, and grace proposals. Google Meet remains the only supported meeting service. Existing calendar/provider flows and local data remain independent of license recovery.

## Selected shape

Shape A puts activation, HTTP, Keychain, and access flags in ShellSession. Multiple UI callbacks could race and turn stale replies into access. It also makes retry safety depend on view lifetimes.

Shape B gives one LicenseManager actor ownership of a durable license record and all operations. Pure policy values decide access. A DodoLicenseClient owns bounded HTTPS requests to the test host. The existing CredentialStore abstraction supplies a separate Keychain service for licenses. LicenseWorkspace presents only safe state to native views. Shape B is selected. There is no additional app server or SDK dependency.

Call sites: await manager.activate(input), await manager.validate(), and await manager.deactivate(). Start, wake, and periodic checks validate an existing instance. They never create another activation. Only explicit activation starts a new mutation.

Before a remote activation, persist an intent in Keychain. A lost response or interrupted save leaves an uncertain operation that cannot silently retry and consume another slot. Store a successful activation's business/product binding and instance together. Before validation, a checking marker prevents a crash or failed invalidation write from restoring an older offline grant. A confirmed invalid response immediately blocks cached access. If storing that invalidation fails, keep access blocked and expose the storage error.

Deactivation keeps the key and instance until confirmed. An uncertain result keeps recovery data. Validation can confirm that an instance is still valid. A false validity result cannot prove its slot was freed because a disabled key can retain instances. Only confirmed deactivation or merchant-confirmed recovery clears that uncertain record. Restoring the same locally stored key validates its instance. Reinstall or missing data needs deliberate activation, subject to Dodo's limit. No remote device portal is promised.

Offline grace applies only to eligible connection failures after a successful online check. Server rejection, malformed responses, wrong product/business, missing cache, uncertainty, and clock rollback do not grant grace. Failed checks never advance the last-success timestamp. The app does not claim an unbreakable offline license or a signed receipt.

## Verification boundaries

Use real Dodo sandbox data for checkout, key delivery, activation, instance validation, limits, deactivation, and revocation. Controlled adapters cover failures, timeouts, clock changes, and UI without contacts with Dodo. Mark those results separately.

The current Mac has zero valid signing identities. The earlier data-protection Keychain probe returned -34018. The user deferred Apple account/signing setup. Do not replace secure storage with plaintext or a legacy Keychain fallback. Build and verify the independent behavior, repeat the native storage probe, and preserve any remaining gate explicitly.

The Dodo marketplace command is an explicitly requested developer-tool operation. App implementation and all project artifacts stay in Clove. Merchant operations use the Dodo CLI and test-mode resources only.

## Progress

- [x] Read phase contract, prior gates, native owners, and selected skills.
- [x] Record approved policy and choose one state owner.
- [x] Confirm meetpaw test resources and connect the CLI to the correct business.
- [x] Implement native license flow and safe public API requests.
- [x] Verify domain behavior, native UI, real sandbox operations, and artifacts; record the blocked native Keychain check.
- [x] Record evidence and stop before Phase 06.
