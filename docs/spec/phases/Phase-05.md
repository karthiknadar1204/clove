# Phase 05. Prove Dodo checkout and license keys in sandbox

[Master specification](../Morrow-Complete-Spec.md) · [Service setup](../Service-Access-and-SEO.md)

Status: **not started**. Dependencies: 04.

## Objective and user-visible result

A customer pays $9, receives a Dodo-issued key, and activates the native app without signup or a licensing backend.

## Entry criteria

- Phase 04 has its completion evidence, or an independent prerequisite is explicitly tracked as pending.
- Existing working behavior remains usable. External review may continue separately, but an unapproved integration cannot be described as production-ready.

## Implementation sequence

1. Create a non-recurring $9 test product and attach an automatically fulfilled License Key entitlement in Dodo. Configure the agreed activation limit and license duration. A perpetual key and an offline grace period are different policies.
2. Use the Dodo-hosted static payment link for the chosen environment. The Mac opens checkout in the browser. Price and product configuration are managed in Dodo, not trusted from a return URL.
3. Let Dodo generate and email the key after successful payment. The app presents Buy, Enter license key, and Help recovering a key. A success redirect only provides a return path.
4. Activate a pasted key directly through the public /licenses/activate endpoint. Check the returned business and product identities against the app's configured allowlist before granting access.
5. Store the key, license-key reference, activation instance ID, environment, product binding, and last successful validation metadata in Keychain. Handle storage failures explicitly.
6. Validate the existing key and activation instance on app launch, on an agreed periodic schedule, and after relevant recovery. Do not create another activation on every launch.
7. Use public /licenses/deactivate for the current installation. Distinguish confirmed deactivation from an unknown timeout before discarding the activation ID.
8. Implement network-only offline grace after a prior successful online validation. An explicit invalid or revoked result disables cached access immediately when learned. Do not silently extend grace on errors.
9. Restore by re-entering the key and using an existing valid local activation where available. For lost keys, lost Macs, or unknown activation outcomes, provide a support path using verified Dodo purchase records in the merchant dashboard.
10. Keep full device listing and administrative resets in trusted operator tools. The public activation endpoints do not provide a merchant-level device-management portal, and no merchant key may ship to supply one.
11. Test a Dodo sandbox refund or revocation and confirm that the next online validation rejects access. Dodo manages key issuance and status. No custom fulfillment webhook, purchase database, or signed-receipt server is needed for this flow.

## Technical requirements and boundaries

- The native app calls public license activation, validation, and deactivation directly. All merchant management remains outside shipped code.
- Validate with license_key_instance_id as well as the key. Validation alone returns a validity result, so activation must establish the expected business and product binding.
- Initial activation requires connectivity. A local cached validation is not a custom cryptographically signed license. Keychain storage and offline rules are practical controls, not an unbreakable anti-piracy claim.
- The proposed 30-day grace applies only to eligible network failures after successful validation. Detect clock rollback and require online verification. Wrong-product, invalid, expired, or revoked keys do not qualify.
- Treat activation and deactivation timeouts as unknown outcomes. Do not blindly repeat an activation or enable an SDK's automatic mutation retry without proving that it cannot consume extra slots.
- License expiry, activation limits, trial availability, and included update rights must match the entitlement and approved customer-facing policy. The suggested two-Mac limit remains undecided until recorded.
- Direct-distribution licensing does not define the purchasing or copy-protection behavior of a later Mac App Store build.

## Acceptance criteria

- Buy the test product and verify that Dodo delivers the key by email. Activate it in the app without signup, an app-login session, or a custom API server.
- Try malformed, disabled, expired, and separate-sandbox-product keys. A valid key for a different business or product must not unlock the app.
- Restart repeatedly and confirm that the stored instance is validated rather than creating extra activations.
- Reach the configured activation limit, deactivate this Mac, and verify that the slot is freed when the result is confirmed.
- Interrupt activation and deactivation responses. Preserve the uncertainty and a recovery path without promising an idempotent API that has not been proved.
- Reinstall or remove local activation data and restore using the key, subject to Dodo's activation limit and the documented recovery path.
- Check offline launch inside and outside the approved grace period, first activation offline, clock rollback, and explicit invalid results. Preserve calendar data and drafts when access requires repair.
- Complete a sandbox refund or merchant revocation and confirm that the next online check disables the key. Never unlock from a payment-success URL alone.
- Inspect the artifact, logs, and diagnostics for merchant API keys, full license keys, tokens, checkout email, and unnecessary customer details.

## UI integration

This phase extends the existing screens and shared services. It does not introduce a separate dashboard or replace the approved menu-bar navigation.

Functional license states: `purchase`, `checkout-pending`, `checkout-canceled`, `checkout-failed`, `license-entry`, `license-activating`, `license-invalid`, `license-active`, `restore-license`, `device-limit`, `license-deactivate`, `offline-license`, `license-recheck-required`, `license-revoked`, `license-settings`.

## External inputs and ownership

- Dodo test business, product, automatic License Key entitlement, and a buyer email the operator controls. No production change or genuine charge is required.

The implementation agent prepares and verifies the technical work within the authorized task. Account owners handle any required MFA, binding agreements, business verification, or provider decisions. Required release or financial authorization is obtained at the relevant action after the result is concrete.

## Deliverables and completion evidence

- Sandbox purchase and emailed-key evidence
- Correct-product activation and instance-validation checks
- Device-limit and deactivation demo
- Offline and refund recovery results
- Secret-free native artifact check

## Exit gate

The user-visible result and acceptance criteria have recorded evidence. A compile, a mock response, or a successful deployment alone does not complete this phase. Record unresolved defects and external review status.

## Handoff record

- Source revision and build or deployment tested.
- Implemented behavior and screenshots or a short demonstration.
- Checks run, their actual outcomes, and any limitations.
- Migration, configuration, and credential names without secret values.
- Open defects, external dependencies, and the next concrete action.
