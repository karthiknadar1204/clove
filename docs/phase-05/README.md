# Phase 05: Dodo sandbox checkout and native license keys

Follow-up: [Phase 06 native acceptance](../phase-06/native-acceptance.md) now verifies actual signed-app activation and license reuse after restart. The sandbox key was re-enabled for that check, and its old disposable revocation-probe instance was removed. Earlier revocation observations below are historical.

Phase 05 adds the $9 one-time license flow to the approved violet menu-bar app. The policy is no expiry, two active Macs, and 30-day offline grace after a successful check. All Dodo resources and native requests use Test Mode. Phase 06 has not started.

Implementation is available for internal testing. Real durable native activation remains pending Apple Development signing. The native data-protection Keychain probe still reports the signing failure. Controlled UI adapters and real Dodo API checks do not establish Keychain persistence.

## Implemented behavior

Buy opens the Dodo-hosted static sandbox checkout. The receipt and license email arrived in the operator's inbox. The native app accepts a Dodo key without an app account. A checkout return never grants access. Google provider connections remain independent of licensing.

Quick purchase, key entry, activation, repair, recovery, and deactivation use the existing 432-point popover. License preferences use the existing settings window. The 15 license screen IDs remain intact. No second dashboard, Neon service, login backend, fulfillment webhook, merchant credential, or custom license server is added.

One LicenseManager actor owns all operations. Before activation, it writes an intent to a separate Keychain record. It sends one activation request and checks the returned business and product identities. Wrong-product responses cannot unlock Morrow. The manager attempts to release the newly created foreign activation.

A successful activation stores the key, license reference, instance reference, environment, product binding, and validation metadata together. Restart and restore with the same stored key validate that instance. They do not activate another instance.

Before validation, the manager writes a checking state. An interrupted check or failed invalidation write cannot restore an older offline grant after restart. Explicit invalid results block access. Deactivation retains recovery references until Dodo confirms the result. Unknown activation outcomes require merchant recovery before another mutation. A false validity result does not establish slot release, because a disabled key can retain its instances. Unknown deactivation outcomes keep recovery references until confirmed deactivation or merchant-confirmed recovery. A still-valid instance can be checked before another explicit attempt.

Launch checks the stored instance. The app checks at six-hour intervals and checks whether validation is due after wake or foreground activation. Rollback and an expired offline deadline bypass that interval. The License preferences page also provides an explicit check.

Offline grace applies only to eligible connection errors after a successful online check. The deadline is 30 days after that success. Failures never advance it. Wrong-product responses, explicit rejection, malformed responses, server errors, missing cache, and clock rollback do not grant grace. Keychain caching is a practical control, without a claim of unbreakable piracy prevention.

License repair blocks paid navigation and meeting opening while preserving calendars, provider connections, saved links, and drafts. Privacy, diagnostics, preferences, and provider-disconnect recovery remain available. The native secure field clears its editor when removed. Full keys are excluded from diagnostics and local SQL storage.

## Test resources and developer tools

[Public sandbox configuration](dodo-test-resources.json) records the meetpaw business and product IDs. The product costs USD 9 once, with tax-inclusive pricing. Dodo can display a local currency at checkout. Its automatic License Key entitlement has no expiration and a limit of two activations.

The requested marketplace registration already exists. The Dodo Payments skill is available. Dodo CLI 3.7.4 is connected to meetpaw with test-only product, entitlement, and license-key management, and read-only test payment/customer access. No live resource was changed. The CLI replaced its prior Test Mode sign-in when meetpaw was authorized.

The CLI's product-create command opens Dodo's official product editor. That editor configured the product and automatic entitlement. The CLI then verified the product. The app calls only Dodo's public license endpoints. It does not use the merchant CLI grant.

The disposable purchased test key is intentionally disabled after the revocation check. Its previously valid instance fails validation, and another activation is rejected. The product remains configured for future sandbox purchases.

## Verification

[Verification results](verification.json) records the source hashes, builds, tests, and pending gates. [Policy and architecture](policy-and-architecture.md) records the user-approved policy and ownership decision. [Verification commands](verify.md) describes how to repeat the checks.

The real sandbox acceptance run verified the business/product response, two activations, third-activation refusal, repeated instance validation, confirmed deactivation, and successful reuse of the freed slot. A second check disabled a known valid instance and verified rejection through the native DodoLicenseClient. Dodo returns HTTP 403 with INACTIVE_LICENSE_KEY for disabled activation. The client handles that response as an invalid key.

Core tests cover activation uncertainty, concurrent calls, Keychain failures, crash recovery, wrong product/business, restart without new activations, explicit invalid results, offline boundaries, clock rollback, interval checks, deactivation uncertainty, and public HTTP requests. Eight native license scenarios and three prior-phase regressions passed across the final combined and focused runs. Controlled UI tests identify themselves with a visible fixture footer. Their volatile credential store is compiled only in Debug and never substitutes for a failed real Keychain.

Full test bundles and desktop recordings remain in ignored build/. They can contain unrelated desktop content. Public configuration and redacted verification records contain no license keys, customer records, or OAuth tokens. The actual sandbox key was absent from the inspected source, logs, reports, and universal Release executable.

## Remaining gates

- Apple Development signing and a real native Keychain activation/restart/deactivation run remain pending. The user deferred Apple account setup. No insecure storage fallback is added.
- A separately expired sandbox key has not been created. Invalid and disabled responses are checked, but they do not establish the expired-key acceptance case.
- Physical sleep/wake, other displays/Spaces, VoiceOver, an Intel Mac, and older supported macOS versions remain separate runtime checks.
- The earlier real Google authorization and restart checks retain their Phase 03 gate.

No live checkout, public website, provider approval, App Store submission, Google Meet creation, or Phase 06 implementation is included.
