# Commercial decisions and open policies

The confirmed price is **$9 for a one-time purchase**, using Dodo-managed license keys. There is no subscription or mandatory app account in this plan.

| Policy | Current decision | Resolve before |
| --- | --- | --- |
| Price and billing | $9 once. | Confirmed. |
| License issuance | Dodo automatic License Key entitlement with emailed delivery. | Configure and test in Phase 05. |
| Device limit | Undecided. Two active Macs is a proposal. | Phase 05 entitlement configuration and customer copy. |
| Offline grace | Undecided. Thirty days for eligible network failures is a proposal. | Phase 05 validation behavior and customer copy. |
| License duration | Undecided. A non-expiring key requires an explicit perpetual-access offer. | Phase 05 entitlement configuration. |
| Trial or preview | Undecided. No trial length or free tier is promised. | Phase 05 purchase and access behavior. |
| Included updates | Undecided. No promise of every future major version. | Phase 05 terms and purchase copy. |
| Refunds and support | Policy and contact remain undecided. | Licensing copy and the later public checkout and support launch. |
| Final brand and release identity | Morrow is a working name. | Provider public review and release. |

The initial UI can be built while these policies remain open. Record the user's commercial decisions before configuring their final values. Do not silently treat the suggested limits as approved.

## License behavior already specified

- First activation needs an internet connection and a valid key for the configured Dodo business and product.
- Validate the existing key and activation instance. Store the result locally in Keychain.
- Any approved grace period covers eligible network failures after successful validation. An explicit invalid, revoked, expired, or wrong-product result does not qualify.
- Handle activation or deactivation timeouts as unknown outcomes. Blind retries can consume activation slots.
- Offer current-Mac deactivation. Support handles lost keys and inaccessible Macs using verified Dodo merchant records.
- A payment-success URL does not grant access. No merchant API key is embedded in the app.
- A refund or revocation is learned on an online check. Immediate revocation while offline is not promised.

Phase 05 proves this behavior in sandbox. It does not provision a cloud database, add app login, or require a custom fulfillment webhook.
