# Phase 00 product decisions

Recorded on 23 November 2026 against the [updated specification](../spec/Morrow-Complete-Spec.md).

## Identity and development targets

The working product name remains Morrow. Clove is the repository name. Final branding, the app icon, the support identity, and the release bundle ID remain undecided.

The local development bundle ID is `com.karthiknadar.clove.dev`. This choice does not register an Apple identifier or establish ownership of a domain. No Xcode target is created in Phase 00.

The proposed deployment baseline is macOS 14.0. The proposed hardware targets are Apple Silicon `arm64` and Intel `x86_64`. The [environment report](environment.json) records the available toolchain. Compiler checks do not prove runtime support on either target or on macOS 14. A release needs that separate evidence.

## Product scope and approved design

Build a native menu-bar app with the approved Meetings, Calendar, and Saved links navigation. Preserve all 64 screen IDs in the [screen inventory](../spec/references/screen-map.json).

The reference popover width is 432 points. Keep the approved violet palette, spacing, typography, calendar grid, meeting cards, saved-link rows, companion windows, and light and dark appearances. The light accent is `#6b57cf` and the dark accent is `#bcaaff`.

Saved links are meeting-room bookmarks. A notch interface, generic snippet manager, extra dashboard, or unrelated feature is outside this approved scope. Purchase and license states extend the design only after their separate visual review.

The [interactive prototype](../spec/design/Approved-Menu-Bar-Prototype.html) is an unchanged design reference with fictional data. Its controls do not perform real provider or payment operations.

## Local architecture and licensing

Use Swift, SwiftUI, and AppKit. Keep calendar snapshots, rooms, drafts, and operations in local SQLite. Keep provider tokens, the license key, the activation instance, and minimal validation metadata in Keychain. Store preferences in UserDefaults.

The price is $9 once. Dodo issues and emails the license key through an automatic License Key entitlement. The app opens Dodo-hosted checkout, activates a key directly, verifies the expected business and product, and later validates the existing activation. It does not activate again on every launch.

There is no app signup, app login, Neon database, cloud user profile, mirrored purchase ledger, custom licensing server, or custom signed license receipt. Merchant API keys stay outside the shipped app. See the [commercial policy record](commercial-policy.md) for decisions still required before licensing implementation.

## Provider connections stay independent

Preserve EventKit and the planned Google Calendar, Google Meet, Zoom, and Microsoft integrations. Their authorization screens and provider accounts are required for their features. They do not create a Morrow account.

The Dodo buyer email does not select a calendar account. Disconnecting a provider does not deactivate the license. A license failure must not delete calendar snapshots, saved links, or drafts.

Use supported public APIs and native public-client authorization. Keep source identities, capabilities, writable-calendar rights, and provider health explicit. A call URL, a calendar event, and an invitation are different objects. Opening a call URL does not prove attendance or the identity used by the meeting app.

## Work that remains later

The shared brand website and app pages belong to Phase 10. Domain work, public provider review, SEO, live Dodo sales, release signing, and App Store submission do not block the local foundation.

Direct download is the initial licensing design. A future Mac App Store build needs its own compatible purchase, update, sandbox, and review decisions. Open-source permission does not guarantee App Review approval.

Phase 00 records these boundaries and verifies development readiness. Stop before the Phase 01 native shell and Xcode project.
