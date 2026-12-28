# Morrow for Mac 0.2.1 (4) · Private release check

**28 December 2026 · Hold public release.** Direct distribution with Developer ID. Meetpaw is the only Dodo business for this build. The planned license is US$9 once, without expiry, for two active Macs with 30 days offline after a successful check. Only test keys work.

[Verification results](compliance.json) · [Release notes](release-notes.md) · [Support and recovery](support-and-recovery.md) · [Artwork and dependency register](../source-license-register.md)

## Checks to complete before release

| Check | Evidence and next action |
| --- | --- |
| Google | Existing consent worked with real Calendar and Meet operations. Wait for sensitive-scope approval. Then connect a fresh non-tester account, confirm each grant separately, check scheduling and revoke access. |
| Alerts | macOS reported denied. The denial and recovery paths passed. After enabling Morrow in System Settings → Notifications, confirm a single OS alert, correct lead time, hidden title, snooze, cancellation and no duplicate after wake. |
| Desktop | Test physical sleep and wake, lock and unlock, a second display, full screen and Spaces. Leave a draft open across each transition. Verify its fields, the popover anchor, refresh, and no unintended meeting opening. The controlled wake tests passed. |
| Compatibility | The universal binary targets macOS 14. Run a first launch on macOS 14 and Intel hardware, including a small display and a slow connection. Repeat on battery for a longer interval. VoiceOver testing remains deferred. |
| Seller | [Meetpaw verification](https://app.dodopayments.com/verification) opens at the individual or registered entity choice. The owner must confirm their status and complete the applicable identity, business, payout and domain checks. Review the final price, terms and refund process on the sale website. [Dodo verification requirements](https://docs.dodopayments.com/miscellaneous/verification-process) |
| Final build | After authorization, verify the live product binding, key delivery and recovery in a new build. Repeat the permission, network, secret, screenshot, link and eligibility checks on that exact build. Use a new build number for different distributed bytes. |
| Distribution | Wait for explicit authorization to notarise. Verify the stapled app, ZIP hash and Gatekeeper from a clean Mac download before opening public downloads. The current build has no update feed. [Apple distribution](https://developer.apple.com/macos/distribution/) |

## Privacy and retention

- The Apple and Google permission screens now explain that readable calendars start selected. Google credentials and the Dodo key use separate Keychain entries. The browser flow uses PKCE. Disconnect stops Google sync and removes the grant locally. Check pending credential removal if Keychain was unavailable.
- Disconnect leaves local calendar copies, drafts, hidden events and links. SQLite files, sidecars and migration backups use macOS permissions without separate database encryption. No automatic expiry is promised. For removal, disconnect, deactivate if moving the license, reveal the folder in Settings → Privacy, quit and remove the entire data folder. Preferences and Keychain are separate. Provider records remain with the provider.
- Opening a meeting sends the link to the selected browser or profile. Profile discovery is local. Activation sends the key, device label and activation identifier to Dodo. The native app has no Morrow login. Check support retention, hosting logs, optional website analytics controls and update request disclosures against the final deployment. [Privacy](https://meetmorrow.space/privacy) · [Terms](https://meetmorrow.space/terms) · [Support](https://meetmorrow.space/support) · [Dodo privacy](https://dodopayments.com/legal/privacy-policy)

## Territory review

The owner requested all eligible Dodo territories. The [sandbox country list](https://docs.dodopayments.com/api-reference/misc/supported-countries) returned 227 distinct codes. No territories were enabled or cleared for sale. Refresh availability before launch and exclude any market without confirmed eligibility.

- Check seller, product and destination eligibility, applicable export classification and restricted parties. Do not infer an encryption exemption. Syria was absent from the sandbox list. [Dodo merchant policy](https://docs.dodopayments.com/miscellaneous/merchant-acceptance) · [BIS classification](https://www.bis.gov/licensing/classify-your-item) · [OFAC screening](https://ofac.treasury.gov/sanctions-list-search-tool)
- Review EU accessibility and data rights for the final purchase flow. Check US state privacy rights, including browser opt-out signals where applicable. Evaluate likely child access for the UK and US. Hold mainland China until local distribution, filing and data transfer requirements are resolved. Apply the same eligibility check to the remaining destinations. [European Commission](https://commission.europa.eu/strategy-and-policy/policies/justice-and-fundamental-rights/disability/european-accessibility-act-eaa_en) · [California](https://oag.ca.gov/privacy/ccpa) · [ICO](https://ico.org.uk/for-organisations/uk-gdpr-guidance-and-resources/childrens-information/childrens-code-guidance-and-resources/age-appropriate-design-a-code-of-practice-for-online-services/services-covered-by-this-code/) · [FTC](https://www.ftc.gov/business-guidance/resources/complying-coppa-frequently-asked-questions)

## Update hosting

Prepare a private staging directory containing only a signed `appcast.xml` with embedded plain-text notes and the signed `Morrow-<version>-<build>.zip`. Install the dependencies in `scripts/release-verification-requirements.txt`. Run this offline check with an independently verified final release report and the previous published build number, or zero for the initial release.

```sh
python3 -B scripts/verify_public_update.py "$STAGE" --verification "$RELEASE_REPORT" --previous-build "$PREVIOUS_BUILD"
```

The verifier rejects preview and test reports. The current packaging path only produces test reports. Leave the public endpoint inactive. Once separately authorized, upload the versioned ZIP first under `https://meetmorrow.space/updates/morrow/`. Verify its bytes and immutable caching, then publish the XML with revalidation. Compare both hashes to the staging check and run an upgrade from the prior version. If a rollout fails, stop serving the faulty feed, retain the last verified package and issue a corrected higher build. Follow the [recovery procedure](support-and-recovery.md) for affected installations. [Sparkle publishing](https://sparkle-project.org/documentation/publishing/)

## Store review

The generic scanner reported two critical matches. The release-source scan found the local updater test URL and a debug message for configuring Google OAuth. The preview has a disabled feed and no Morrow account creation. The full repository scan also includes development files. No scanner override was applied. TLS uses system trust with HTTPS for remote services and a loopback callback for desktop OAuth. The checklist asks for custom pinning, which the app does not implement.

A separate Mac App Store build would need App Sandbox, Store distribution and updates, and a purchase model without external license keys. Review the listing, privacy labels, age rating, export information, reviewer access and screenshots separately. [Apple guidelines 2.4.5 and 3.1.1](https://developer.apple.com/app-store/review/guidelines/)
