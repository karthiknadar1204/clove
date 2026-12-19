# Phase 11. Qualify the signed release and enable live license sales

[Master specification](../Morrow-Complete-Spec.md) · [Service setup](../Service-Access-and-SEO.md)

Status: **not started**. Dependencies: 10.

## Objective and user-visible result

The signed download works on a clean Mac, and a live product can issue and validate the correct license keys after authorized go-live.

## Entry criteria

- Phase 10 has its completion evidence, or an independent prerequisite is explicitly tracked as pending.
- Existing working behavior remains usable. External review may continue separately, but an unapproved integration cannot be described as production-ready.

## Implementation sequence

1. Run the full native feature matrix with real provider test accounts and Dodo sandbox keys, including permission, multi-source, recurrence, privacy, offline, and license repair paths.
2. Archive with Developer ID signing, hardened runtime, secure timestamp, and the required native entitlements. Remove fixtures, debug-only paths, and secrets.
3. Submit for notarization, inspect the result, staple the ticket where applicable, and assess the exact downloaded artifact with Gatekeeper.
4. Configure signed native updates and test an upgrade from a previous build. Preserve calendar data, provider grants, key, activation ID, and binding metadata.
5. Run a signed beta and prepare differentiation evidence using the actual app, original screenshots, accurate notes, and applicable code and asset notices.
6. Prepare the live $9 product, automatic License Key entitlement, agreed activation limit and license length, business and product identifiers, and hosted payment link. Test and live resources are distinct.
7. Review concrete live configuration before authorized live writes. Any genuine charge or refund requires the specific authorization for that action. If not tested, record real-transaction verification as pending.
8. After release authorization, publish the verified download, release notes, and appropriate checkout link. Retain a rollback artifact and support instructions for activation, lost keys, device limits, and failed updates.
9. If a Mac App Store release is selected later, assess the separate store build, payment, sandbox, and update rules. Do not submit the direct-download activation and updater design unchanged.

## Technical requirements and boundaries

- No app signup, cloud profile, database migration, custom fulfillment webhook, or signed-license-receipt server is part of release readiness.
- Dodo entitlement configuration determines key expiry and activation limits. A one-time price alone does not imply a perpetual key or lifetime future upgrades.
- Correct-business and correct-product binding is established during activation. Test licenses and live licenses never cross environments.
- Notarization, App Review, code and asset rights, and Google provider approval remain separate checks.

## Acceptance criteria

- Download onto a clean Mac, confirm signing and Gatekeeper acceptance, enter a test key, connect a test provider, and perform a real meeting action without app signup.
- Upgrade and reinstall using the documented license-recovery paths. Do not consume extra activations on an ordinary restart or update.
- Reject wrong-product and wrong-environment keys, revoked keys, tampered local state, and an untrusted update. Preserve user data when licensing fails.
- Check approved hardware and macOS targets, native accessibility, sleep and wake, and actual browser or meeting-app fallback.
- Confirm live entitlement and payment-link settings after authorization. Record separately whether a genuine payment and key delivery were tested.
- Demonstrate claimed differentiation in the real build and preserve the source-license register. The release checklist names any pending external review.

## Approved screens completed in this phase

| Screen ID | Name | Required behavior |
| --- | --- | --- |
| `update` | Updates and restart recovery | Production uses signed, verified updates and restores settings after restart. Release notes and license notices stay accessible. |

## External inputs and ownership

- Apple signing access, provider approvals, Dodo business readiness, and the specific future go-live and release authorization.

The implementation agent prepares and verifies the technical work within the authorized task. Account owners handle any required MFA, binding agreements, business verification, or provider decisions. Required release or financial authorization is obtained at the relevant action after the result is concrete.

## Deliverables and completion evidence

- Signed artifact and checksum
- Notarization and Gatekeeper evidence
- Clean-install, key activation, and update recordings
- Live configuration checklist and transaction status
- Differentiation and license provenance
- Rollback and support guide

## Exit gate

The user-visible result and acceptance criteria have recorded evidence. A compile, a mock response, or a successful deployment alone does not complete this phase. Record unresolved defects and external review status.

## Handoff record

- Source revision and build or deployment tested.
- Implemented behavior and screenshots or a short demonstration.
- Checks run, their actual outcomes, and any limitations.
- Migration, configuration, and credential names without secret values.
- Open defects, external dependencies, and the next concrete action.
