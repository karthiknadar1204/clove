# Morrow complete context and implementation specification

Prepared: 18 November 2026. Updated: 23 November 2026. Working name: **Morrow**. Product form: **native Mac menu-bar app**.

**Current priority: build the menu-bar app first.** The portfolio website will use one shared brand domain with separate pages for each app. Domain setup, the website, launch SEO, and App Store work come later.

This is the portable specification for the MeetPaw-inspired meeting app discussed in this conversation. It preserves the selected features, source findings, approved redesign, commercial decisions, architecture, provider restrictions, service access, SEO workflow, and full phased implementation plan.

The native app and license integration have not been implemented. The research and clickable design prototype exist. Prototype navigation and layout checks do not prove live OAuth, calendar writes, payments, notifications, or release behavior.

The document records context relevant to this app. Other products in the broader build catalog remain separate projects.

## Contents

- [1. How to use this specification](#1-how-to-use-this-specification)
- [2. User intent and confirmed architecture](#2-user-intent-and-confirmed-architecture)
- [3. Current status and verified evidence](#3-current-status-and-verified-evidence)
- [4. Research references and lessons to retain](#4-research-references-and-lessons-to-retain)
- [5. Approved design and interaction requirements](#5-approved-design-and-interaction-requirements)
- [6. Complete selected feature scope](#6-complete-selected-feature-scope)
- [7. System architecture and data contracts](#7-system-architecture-and-data-contracts)
- [8. Provider connections and permissions](#8-provider-connections-and-permissions)
- [9. The $9 purchase and Dodo license flow](#9-the-9-purchase-and-dodo-license-flow)
- [10. Provider capabilities and correctness rules](#10-provider-capabilities-and-correctness-rules)
- [11. Implementation sequence and phase gates](#11-implementation-sequence-and-phase-gates)
- [Phase 00. Fix the product contract and prepare development access](#phase-00-fix-the-product-contract-and-prepare-development-access)
- [Phase 01. Build the native menu-bar shell](#phase-01-build-the-native-menu-bar-shell)
- [Phase 02. Make the local calendar and saved links work](#phase-02-make-the-local-calendar-and-saved-links-work)
- [Phase 03. Build local provider connections and authorization](#phase-03-build-local-provider-connections-and-authorization)
- [Phase 04. Finish joining, routing, and shortcuts](#phase-04-finish-joining-routing-and-shortcuts)
- [Phase 05. Prove Dodo checkout and license keys in sandbox](#phase-05-prove-dodo-checkout-and-license-keys-in-sandbox)
- [Phase 06. Connect Google Calendar and Google Meet](#phase-06-connect-google-calendar-and-google-meet)
- [Phase 07. Add Zoom and Microsoft without mixing their limits](#phase-07-add-zoom-and-microsoft-without-mixing-their-limits)
- [Phase 08. Complete scheduling, editing, recurrence, and Reminders](#phase-08-complete-scheduling-editing-recurrence-and-reminders)
- [Phase 09. Finish reminders, attention controls, and native polish](#phase-09-finish-reminders-attention-controls-and-native-polish)
- [Phase 10. Build the shared brand website, provider approval, and SEO](#phase-10-build-the-shared-brand-website-provider-approval-and-seo)
- [Phase 11. Qualify the signed release and enable live license sales](#phase-11-qualify-the-signed-release-and-enable-live-license-sales)
- [Phase 12. Operate license support and improve from evidence](#phase-12-operate-license-support-and-improve-from-evidence)
- [12. Proposed purchase and license UI states](#12-proposed-purchase-and-license-ui-states)
- [13. Complete approved screen inventory](#13-complete-approved-screen-inventory)
- [14. Provider approval, Dodo setup, checks, and SEO walkthrough](#14-provider-approval-dodo-setup-checks-and-seo-walkthrough)
- [15. Full read-only GumCLI client setup](#15-full-read-only-gumcli-client-setup)
- [16. Release, privacy, and operations rules](#16-release-privacy-and-operations-rules)
- [17. Handoff instructions for implementation](#17-handoff-instructions-for-implementation)
- [18. Sources and package contents](#18-sources-and-package-contents)

## 1. How to use this specification

1. Read the current decisions and design rules before implementation.
2. Start with the build-focused Phase 00 and native app foundation. Domain, website, and App Store tasks are deferred to the later launch stage.
3. Use the individual files in `phases/` for focused execution. The master document includes their full specifications as well.
4. Keep the approved violet design as the visual reference. The archived report's earlier green palette is historical.
5. Complete each phase's acceptance criteria and record its evidence before declaring it done.
6. Treat Google, provider, payment, and signing instructions as dated technical references. Check the current supported APIs when implementation begins.
7. Use the service guide for credentials and setup. Never add secret values, real calendar content, or personal meeting URLs to these notes.

The package includes Markdown, research, screenshots, the approved interactive design, JSON inventories, and a verification report. Relative links work when the folder structure is preserved.

## 2. User intent and confirmed architecture

The user wants a polished MeetPaw-inspired native Mac meeting utility, informed by the additional MeetingBar, Calendr, Itsycal, and Punctual research. The revised violet design and 64-screen feature set were approved. The final form is **Menu-bar app, as designed**, not a notch interface.

On 23 November 2026 the user replaced the earlier Neon and Better Auth proposal with **Dodo-managed license keys, no cloud app database, and no app login**. That supersedes earlier app-profile, purchase-owner, session, custom-device-portal, and signed-license-receipt requirements. Installed developer integrations are not part of the app architecture and are not removed by this document revision.

### Confirmed requirements

- Preserve the approved Meetings, Calendar, Saved links, settings, and recovery experience, including all 64 approved screens.
- Charge $9 once and use Dodo License Key entitlements for issuance and status.
- No Morrow signup, app-account Google login, cloud user profile, cloud purchase database, or custom licensing backend.
- Keep local SQLite for calendar snapshots, rooms, drafts, and operations. Keep provider tokens and licensing secrets in Keychain, and preferences in UserDefaults.
- Keep calendar and hosting-provider connections. Their OAuth and permissions are independent of licensing.
- A key bought using one email can be used with a different calendar account. Dodo's customer record is not a Morrow account.
- Use Dodo-hosted checkout links and direct public activation, validation, and current-device deactivation from the Mac.
- Build one implementation phase at a time. Domain, shared brand website, SEO, and any App Store work remain later.
- Keep App Review, original user value, and code or asset rights in mind while building. Cosmetic changes alone are not the differentiation strategy.

The wider business context remains an organic product portfolio with no advertising budget. Revenue goals are motivation, not proof of paid demand or a promised outcome.

### Implementation choices

- Swift, SwiftUI, and AppKit for the native app.
- Public EventKit and supported native public-client provider OAuth.
- Dodo automatic License Key fulfillment with Keychain-held key and activation instance.
- Direct Mac distribution with signing, notarization, and signed updates. A later Mac App Store build needs a separate compatible approach.
- A provisional macOS 14-or-later baseline, verified against the chosen SDKs and supported hardware before launch claims.

### Policies still to decide

- Final product and brand name, domain, support identity, and release bundle identity. Morrow remains a working name.
- Suggested maximum of two active Macs per key, configured in Dodo after agreement.
- Suggested 30-day grace for eligible network failures after successful validation. This is a local product policy, not a signed receipt or a Dodo key expiry.
- License duration. Choose No expiration only if perpetual access is the approved offer.
- Trial behavior, refunds, included major versions, support commitments, and retention policies.
- Exact hardware support, minimum macOS, and the eventual distribution channels.

Record these proposals in Phase 00 and resolve licensing terms before Phase 05. They do not block building the native UI. No domain or website is required for the initial local foundation.

## 3. Current status and verified evidence

| Area | Actual state |
| --- | --- |
| Research | Pinned source audit and later publisher-documentation checks exist. Review depth and runtime limits remain explicit. |
| Approved design | Violet menu-bar prototype, 64 screens, and 406 checked navigation targets. |
| Native app and Dodo integration | Not implemented. This revision changes planning documents only. |
| Source of license truth | Dodo Payments. Sandbox business, product, entitlement, and merchant access must be checked before Phase 05. |
| Cloud database and app login | Removed from the approved plan. No app-account service or cloud database is to be provisioned. Local SQLite stays. |
| Local tools | Xcode, Codex CLI, Vercel CLI, and GitHub CLI were found during earlier checks. Their presence does not establish account permissions. |
| Provider integration | Still in scope. Real OAuth, write, permission-revocation, and provider approval tests remain work for their phases. |
| Current revision | 23 November 2026. No live resource, charge, deployment, or application code change. |

Prototype checks covered all approved screens, light and dark views, narrow layouts, dismissal, and local simulated interactions. They do not establish native accessibility, real licensing, calendar writes, Focus behavior, sleep and wake, signing, or update correctness.

## 4. Research references and lessons to retain

| Reference | Pinned source | License at reviewed revision | Main contribution |
| --- | --- | --- | --- |
| [MeetPaw](https://github.com/meetnazreen/meetpaw) | `3ad513107c24bd43f97191fbaa931cbbad694f04` | MIT | Direct Meet, Zoom, and Teams creation, multiple hosting accounts, basic scheduling. |
| [MeetingBar](https://github.com/leits/MeetingBar) | `c8deee4907933883ba2bd08f5f425844d5611efd` | Apache-2.0 | Joining, service routing, filters, reminders, saved rooms, and source health. |
| [Calendr](https://github.com/pakerwreah/Calendr) | `aaabf76d8161d979918ee535432ee0c4b3d17808` | MIT | Month calendar, agenda, local parsing, Reminders, and full-screen alerts. |
| [Itsycal](https://github.com/sfsam/Itsycal) | `287576c50d81574b465039119acad3fca2a5d9da` | MIT | Compact calendar, recurrence creation, alarms, keyboard behavior, and URL recognition. |
| [Punctual](https://github.com/Chykalophia/Punctual) | `3c3b6d50150b236d806596f192658c601743d107` | Apache-2.0 with upstream notice | Simultaneous EventKit and Google sources, search, native writes, optional device preview reference. |

The main audits inspected application source and selected setup, privacy, and release paths. Punctual received a targeted audit of the named capabilities. The review did not build or run the reference apps against live user accounts. Preserve license and notice requirements for code actually reused. Our app needs its own branding, icon, bundle ID, provider registrations, support identity, and policy pages.

The commercial visual references include [Dato](https://sindresorhus.com/dato), [Notion Calendar](https://www.notion.com/product/calendar), [Raycast snippets](https://manual.raycast.com/snippets), and [Fantastical](https://flexibits.com/fantastical). They are design references, not assumed sources of reusable code. Join!, Galopen, and Slapss were secondary repository-documentation references for reminders and automatic opening.

### Lessons from MeetPaw

- An instant call URL is separate from a scheduled calendar event and from an invitation.
- Its audited agenda paths are bounded: Google primary calendar, Microsoft default calendar, and Zoom hosted meetings. Secondary calendars and pagination need deliberate implementation.
- The audited Google path reads only a short window. Conflict checks against that window cannot establish availability on another date.
- Existing-event Edit is offered across providers while update dispatch is Google-specific. Our UI must derive actions from the actual adapter and calendar rights.
- Failed-account refreshes must not clear the last good agenda.
- A failed standalone Meet request must not silently create an unexpected calendar event as a fallback.
- Consumer distribution needs our own provider setup. Customers should not edit local credential configuration files.

### Lessons from MeetingBar

- Events visible in the agenda and events eligible as the next meeting need different selection rules.
- Preserve alternate call destinations and keep link detection separate from the browser or app opener.
- Preserve successful snapshots and reject late results after source changes.
- Reconnection starts from an explicit user action, not a surprise browser opening during background refresh.
- Full-screen alerts, system notifications, and automatic opening are separate settings.
- Hidden-title mode must apply to every alert type. Hiding a title only in a system notification leaves a privacy gap.

### Lessons from Calendr and Itsycal

- EventKit uses calendars already configured in macOS. That does not give the app independent Google or Microsoft OAuth grants.
- Reading the agenda on macOS 14 or later requires full event access. Write-only access cannot supply the agenda.
- Public EventKit is the boundary. Calendr's private KVC RSVP setter and private ReminderKit internals are not foundations to copy.
- EventKit save success does not prove that a remote provider has finished synchronization.
- Recurrence creation and recurring-event editing are different capabilities. Expose only supported edit and cancellation scopes.
- Local natural-language input must produce an editable preview before any write.

### Lessons from Punctual

- Combined sources and command search already exist in the category. Their presence alone does not establish a unique product or paid demand.
- Matching events by normalized title and start minute can merge distinct meetings.
- A richer Google copy must not discard the writable EventKit identity needed for editing.
- Its direct Google grant is read-only. A connected EventKit source does not make every merged row writable.
- Camera and microphone preview is a real implementation reference but is outside our selected design. It cannot guarantee the devices used by another meeting app.

### Storage findings from the references

The audited apps primarily use local preferences, EventKit or provider data, local caches, and Keychain for relevant OAuth secrets. Our explicit persistence choices are SQLite, Keychain, and UserDefaults. Paid access is added through Dodo-managed license keys, without introducing an app-account or cloud purchase database.

The [complete archived research report](references/Research-Archive.md) retains the comparison tables, evidence links, original workflows, source architecture walkthrough, and review limitations.

## 5. Approved design and interaction requirements

The **violet redesign** is the implementation reference. The original green design remains an archive only. The app is anchored to the macOS menu bar, not the notch.

| Design property | Reference |
| --- | --- |
| Default popover width | 432 in the prototype. Translate to a native point-based layout and constrain it to the visible screen. |
| Agenda height | Approximately 677 in the reference, adjusted for display height and content. |
| Calendar height | Approximately 707 in the reference, adjusted for display height and content. |
| Light accent | `#6b57cf` |
| Dark accent | `#bcaaff` |
| Typography | System and SF-style text with clear hierarchy. |
| Main navigation | Meetings, Calendar, Saved links. |
| Window style | Opaque native panels, subtle borders, rounded cards, readable secondary text. |
| Longer work | Native companion windows for settings, editing, scheduling, and longer details. |

Primary status-item click opens the agenda. Outside click closes it unless pinned. Escape dismisses the current transient panel. Drafts survive popover closure. Creating a call is an explicit action, not an accidental primary click on the status item.

Saved links are named meeting-room bookmarks. The user's earlier phrase "saved snippets" refers to this screen, not a requirement for a general text-snippet manager.

Keyboard actions must respect text-field focus. Provide VoiceOver names, visible focus, Full Keyboard Access, sufficient contrast, usable larger text, and reduced motion. Check multi-display placement, Spaces, screen height, long names, empty states, and both themes on the real Mac.

![Approved Meetings design](assets/meetings-dark.jpg)

![Approved Calendar design](assets/calendar-light.jpg)

![Approved Saved links design](assets/saved-links-light.jpg)

The [approved interactive prototype](design/Approved-Menu-Bar-Prototype.html) is packaged with these notes. It uses fictional data and simulated outcomes. Native integration must implement the behaviors rather than reproduce fake success.

## 6. Complete selected feature scope

- Next eligible meeting, compact countdown, ongoing scheduled block, later meetings, and a distinction between visible events and joinable calls.
- Day and month browsing, Today reset, all-day events, locale-aware formatting, and source freshness.
- System calendars through EventKit and optional direct provider connections.
- Multiple calendar and hosting accounts, selected calendars, capability labels, connection health, reconnect, and disconnect.
- Validated conference detection, alternate links, ordinary-link labels, explicit destination selection, and supported browser or native-app routing.
- Google Meet, Zoom, and supported Microsoft Teams instant creation, with an explicit host account and separate copy, open, and save-room actions.
- Named saved rooms with validation, duplicate checks, editing, removal, and appropriate routing.
- Full event composition with title, writable calendar, start and end, date, time zone, all-day mode, location, notes, guests where supported, and a video or existing URL.
- Conflicts over the requested range of selected readable calendars, incomplete-data labels, alternative slots, and an explicit override.
- Capability-aware editing and cancellation, recurring scopes, review, confirmed identities, draft retention, and partial-operation recovery.
- Supported recurrence rules and named IANA time-zone comparisons for the chosen event date.
- Search across loaded events and saved rooms with clear range limits, plus local quick-add with an editable preview.
- Notification permission recovery, lead times, sound, snooze, dismissal, per-occurrence behavior, opt-in full-screen alerts, and opt-in automatic opening.
- Private-title mode across status item and alert types, configurable shortcuts, launch at login, diagnostics, and signed updates.
- Optional Apple Reminders using public APIs and separate permission, including supported creation, completion, undo, and repeat behavior.
- One-time hosted checkout, license entry, activation, current-Mac deactivation, license recovery, and offline states added in the same visual system. There is no app login or account dashboard.

Excluded from the selected design are recording, transcription, meeting bots, public booking pages, CRM, weather, lunar calendars, camera or microphone preflight, AppleScript automation, meeting-end alerts, full week windows, and advanced date-format languages. Researching these upstream features did not add them to our scope.

## 7. System architecture and data contracts

```text
Native Mac menu-bar app
  SwiftUI and AppKit
  SQLite: calendar snapshots, rooms, drafts, operation state
  Keychain: provider tokens, license key, activation ID, validation cache
  UserDefaults: preferences
       |
       +-- EventKit and provider APIs for calendar and meeting work
       |
       +-- Dodo public license activate / validate / deactivate endpoints

Browser --> Dodo-hosted product checkout --> automatically emailed key

Later shared brand website --> download artifact and Dodo payment link
```

There is no customer-account server, app profile database, custom license API, payment-event ledger, fulfillment webhook, or server-issued license receipt. Dodo maintains its own billing and licensing records. Provider services still process the data their requested operations require.

### Native responsibilities

| Responsibility | Owner |
| --- | --- |
| Status item, popover, pinning, companion windows | Native presentation controller. |
| Snapshot, filtering, freshness, next occurrence | Agenda store. |
| Provider consent, tokens, calendar selection, refresh | Separate native provider adapters and Keychain store. |
| URL detection, alternatives, routing | Meeting-link service. |
| Drafts, mutations, recurring scope, partial recovery | Calendar-action service. |
| Alerts, snooze, full-screen, auto-open | Persisted occurrence-aware reminder planner. |
| License entry, binding, validation, deactivation | Native Dodo licensing client and Keychain store. |
| Purchase, key issuance, limit enforcement, status | Dodo-hosted services. |
| Remote support administration | Trusted Dodo merchant dashboard or operator tools. |
| Direct-release updates | Signed updater and artifact host. |

### Local data

| Record | Required meaning |
| --- | --- |
| Source connection | Provider account identity, granted capabilities, token reference, selected calendars, freshness, and safe errors. |
| Calendar | Source and account identity, calendar ID, name, color, time zone, permissions, selection, and reminder preferences. |
| Event occurrence | Provider ID, source, account, calendar, original recurrence start, date or timestamp values, status, links, and writable identity. |
| Canonical occurrence | An agenda item retaining reliable source identities. Similar title and time alone do not prove duplication. |
| Snapshot | Source, loaded range, last successful time, and partial or failed state. |
| Saved room | Local ID, label, validated URL, provider label, route, and optional host label. |
| Draft and operation | User-entered values, local operation reference, provider IDs, and reconciliation state. |
| Reminder state | Occurrence and rule, delivery, snooze, dismissal, and auto-open deduplication. |
| License activation | Key, license-key reference, Dodo activation instance ID, expected business and product binding, and environment. Stored in Keychain. |
| Validation cache | Last successful online check and state used by the approved offline policy. An invalid response must invalidate cached access. |

No raw license key is stored in SQLite, ordinary preferences, logs, URLs, analytics, or diagnostics. Use a privacy-conscious device label for activation, with clear disclosure. Do not send hardware identifiers unnecessarily.

### External API contracts

| Operation | Contract | Required behavior |
| --- | --- | --- |
| Checkout | Dodo-hosted static link for the correct product and environment. | Dodo controls price and delivery. A return URL cannot unlock access. |
| Activate | `POST /licenses/activate`, with `license_key` and `name`. | Require the expected returned business and product, then retain the instance ID. |
| Validate | `POST /licenses/validate`, with key and `license_key_instance_id`. | Verify both the key and this activation. Do not use a validity boolean to infer product identity. |
| Deactivate | `POST /licenses/deactivate`, with key and instance ID. | Free this installation when confirmed. Preserve a recovery path for unknown outcomes. |
| Merchant administration | Privileged Dodo dashboard or API. | Operator-only. No merchant API key in the native app. |
| Provider APIs | Public EventKit and provider-supported native OAuth. | Capability checks, pagination, correct identities, and explicit user actions for writes. |

Test APIs use `https://test.dodopayments.com`; live APIs use `https://live.dodopayments.com`. Initial activation requires connectivity. Validation and deactivation are not reasons to silently allocate another activation.

## 8. Provider connections and permissions

**There is no Google app-account login.** The approved provider authorization screen remains because Google Calendar, Google Meet, Zoom, and Microsoft need their own permission grants. Apple Calendar uses the user's configured system accounts through EventKit.

1. Choose a calendar source or an optional hosting provider.
2. Explain the requested capability and permission before the system prompt or provider consent.
3. Run the supported system-browser native flow with state, PKCE where supported, the exact redirect, and a cancel path.
4. Confirm the provider identity used to label the connection and store its tokens in Keychain.
5. Load selected calendars and granted capabilities. Retain their source and account identities.
6. Refresh and rotate tokens safely. A revoked grant requests explicit reconnect for that source, retaining drafts and other connections.
7. Local disconnect and upstream revocation are separate actions. Neither removes remote calendar events or changes the Dodo license.

Google uses the supported Desktop-client loopback flow for this direct integration. Do not retain the old app-login SDK, Web server client, app-auth callback, session-token exchange, or cloud-user schema from the superseded architecture.

Zoom's current public-client PKCE flow provides a separate public client ID and does not require a client secret or backend token exchange. Microsoft uses its supported native public-client registration and delegated Graph permissions. If a later capability cannot use a secure native flow, record the constraint before introducing any infrastructure.

The license purchase email and the connected provider identities are independent. Calendar work can use a different account from the Dodo buyer email. Provider verification, scope approval, public privacy pages, and organization restrictions still apply even though customer signup was removed.

## 9. The $9 purchase and Dodo license flow

### Customer path

1. The app offers Buy, Enter license key, and recovery help. Final trial or preview behavior remains undecided.
2. Buy opens the environment-correct Dodo-hosted product link in the browser. No checkout server is required for this selected static-link flow.
3. The automatically fulfilled License Key entitlement generates and emails the key after payment. Dodo retains the order and license records.
4. The user pastes the key into the native app. The app calls the public activation endpoint online.
5. The response must belong to the configured business and product. A valid key for another product does not unlock Morrow.
6. Store the key, license reference, activation ID, environment, product binding, and validation metadata in Keychain.
7. Validate the existing key and activation instance on launch and the agreed periodic schedule. Do not activate again on each launch.
8. Provide Deactivate this Mac. Keep the key and instance available until the result is confirmed or an unknown outcome has a clear recovery path.
9. After a reinstall or on another Mac, re-enter the key and activate subject to the entitlement's limit. Recover missing keys or inaccessible devices through support and verified merchant records.
10. When Dodo disables a key after refund or revocation, the next successful online validation rejects it. Offline revocation is bounded by the local grace policy.

### Dodo configuration and trust

Attach one Automatic License Key entitlement to the $9 one-time product. Configure the agreed activation limit and License Length. Do not confuse a permanent key with an unlimited offline grace period, a trial, or a promise of all future major versions.

The public activation, validation, and deactivation endpoints need no merchant API key. Native Swift can call their HTTPS API contracts directly. Merchant key lookup, remote device listing, administrative resets, and refunds remain privileged operator operations. Never ship an API key to implement a device portal.

Dodo manages issuance, email delivery, limits, and license status. This architecture does not mirror them into our own database or add a custom fulfillment webhook. A success redirect or an emailed-looking key string alone is insufficient. Activation and subsequent validation prove the state.

Validation's `valid` result does not include the product binding needed to establish ownership. Establish the expected business and product from activation and keep the matching key and instance together. Use a separate sandbox product for wrong-product tests.

### Offline behavior and failure recovery

Initial activation is online. After a successful check, an agreed bounded grace can cover eligible network failures. The suggested 30 days is still a policy proposal. Only successful validation advances its timestamp. Explicit invalidation, wrong product, expiry, or revocation cannot use grace.

Store the validation cache in Keychain and detect clock rollback. Require online verification when the cache or time state cannot be trusted. This is a practical local cache, not a custom signed offline receipt or an unbreakable anti-piracy system.

Handle activation and deactivation timeouts as unknown outcomes. Do not enable automatic retry of a mutating request without proving safe behavior. A lost activation response can leave a consumed slot without a local instance ID, so recovery may require support using Dodo merchant records.

Full remote device listing and self-service resets are not assumed capabilities of the public endpoints. Initially, support handles an inaccessible Mac after verifying the purchase. License problems never delete calendars, rooms, or drafts.

### Environments and release scope

Use sandbox first. Test and live businesses, products, entitlements, IDs, keys, and checkout hosts must not be mixed. A sandbox purchase proves the integration path, not a real live charge. Live configuration and genuine transactions require their relevant future authorization.

This licensing design is for direct Mac distribution. A later Mac App Store build needs its own compliant purchase and update approach. The current app requirement remains no app signup or cloud account.

## 10. Provider capabilities and correctness rules

| Integration | Reads and writes | Required limitation |
| --- | --- | --- |
| EventKit | Selected system calendars and public API-supported mutations. | Full event access for reading. Calendar visibility does not prove invitation or organizer rights. |
| Google Calendar | Selected calendars, pagination, sync, and granted event operations. | Read and write scopes differ. Requested-range availability must be fetched and freshness reported. |
| Google Meet | Standalone meeting-space creation where authorized. | Creating a space does not schedule a calendar event or invite guests. |
| Zoom | Supported hosting operations and meeting URLs. | Hosted-meetings lists do not contain every meeting the user was invited to. |
| Microsoft Graph | Supported Outlook calendar operations and Teams hosting. | Standalone onlineMeeting creation uses supported work or school accounts and tenant permissions. Personal-account support cannot be assumed. |
| Recognized URL services | Validated existing call links and safe opening. | Recognition does not imply API creation support. |

The initial Google Calendar scope candidates are `calendar.calendarlist.readonly` and `calendar.events.readonly`. A supported write capability may require `calendar.events` or a narrower owned-events scope if the product deliberately restricts that behavior. Direct Meet creation uses the documented `meetings.space.created` scope. Check classification and scope definitions at implementation time.

Recurring writes must expose only supported occurrence scopes. Conflict checks describe the selected readable calendars, not all guests' availability. Time-zone comparison is not a free/busy lookup.

Write outcomes distinguish an event saved, conference pending, conference ready, invitation-request accepted, rejected write, and unknown outcome. Reconcile an unknown operation before allowing repeat creation. Cross-provider operations retain both provider IDs and retry only the failed part.

Opening success means the OS accepted a destination. It does not establish attendance, login identity, microphone use, or waiting-room admission. Browser-profile routing is limited to integrations actually implemented and tested. Safari uses its current session.

Keep a last-good snapshot and a source-specific error. Generation tracking or equivalent cancellation must stop a late result from overwriting a newly selected account. Disconnect explains local removal and separates it from optional upstream grant revocation. It never deletes remote meetings as an incidental effect.

## 11. Implementation sequence and phase gates

One phase is active at a time. Reviews can continue independently. Phases 00 through 04 produce a useful internal build. Phase 05 proves payment and restore behavior in sandbox. Phases 06 through 09 complete the selected provider and interaction scope. Phase 11 qualifies the signed public release. Phase 12 defines ongoing operations.

Phase 00 records the native build scope and development prerequisites. It does not require a domain purchase or a public site. Build the shared brand website and perform public launch checks in Phase 10. App Store submission is a later distribution decision. Development OAuth tests remain separate from public approval.

This is a dependency and acceptance plan, not a promise to finish every integration in a weekend. Assign calendar dates after real implementation progress and external prerequisites are known. Do not mark approval pending as approval received.

| Phase | Specification | User-visible result |
| --- | --- | --- |
| 00 | [Fix the product contract and prepare development access](phases/Phase-00.md) | The native scope and license-key decision are recorded. Website, domain, and App Store work remain later tasks. |
| 01 | [Build the native menu-bar shell](phases/Phase-01.md) | A real Mac app opens from the status bar and matches the approved visual design using clearly marked development fixtures. |
| 02 | [Make the local calendar and saved links work](phases/Phase-02.md) | The app displays real Apple Calendar events, remembers saved meeting links, and remains useful during a temporary connection failure. |
| 03 | [Build local provider connections and authorization](phases/Phase-03.md) | A user connects a calendar provider directly, with tokens in Keychain and no Morrow account. |
| 04 | [Finish joining, routing, and shortcuts](phases/Phase-04.md) | The local app is useful day to day: users can find a meeting, choose its destination, and open it from the menu bar. |
| 05 | [Prove Dodo checkout and license keys in sandbox](phases/Phase-05.md) | A customer pays $9, receives a Dodo-issued key, and activates the native app without signup or a licensing backend. |
| 06 | [Connect Google Calendar and Google Meet](phases/Phase-06.md) | Users can connect a work Google account independently, read its calendars, create a Meet link, and perform the writes supported by the granted permissions. |
| 07 | [Add Zoom and Microsoft without mixing their limits](phases/Phase-07.md) | Zoom and supported Microsoft work or school accounts can host calls, with explicit provider capabilities and recovery states. |
| 08 | [Complete scheduling, editing, recurrence, and Reminders](phases/Phase-08.md) | The full scheduling UI performs real capability-aware operations and preserves user work through partial failures. |
| 09 | [Finish reminders, attention controls, and native polish](phases/Phase-09.md) | Reminders arrive predictably, private titles stay private, and optional automatic behavior respects the user's preferences. |
| 10 | [Build the shared brand website, provider approval, and SEO](phases/Phase-10.md) | After the native app works, its brand page explains the app, offers download and Dodo checkout, and publishes accurate support and privacy information. |
| 11 | [Qualify the signed release and enable live license sales](phases/Phase-11.md) | The signed download works on a clean Mac, and a live product can issue and validate the correct license keys after authorized go-live. |
| 12 | [Operate license support and improve from evidence](phases/Phase-12.md) | Support handles license recovery through Dodo, and product and organic-search work follows observable evidence without a custom account backend. |


## Phase 00. Fix the product contract and prepare development access

Status: **not started**. Dependencies: approved product and design context.

### Objective and user-visible result

The native scope and license-key decision are recorded. Website, domain, and App Store work remain later tasks.

### Entry criteria

- The approved scope and this phase's external inputs are available.

### Implementation sequence

1. Record the working product name, development bundle ID, supported hardware targets, and available local tools. Morrow remains a working name.
2. Keep the approved violet menu-bar design and all 64 calendar, meeting, settings, and recovery screens. Provider authorization is still required for connected services.
3. Record the confirmed $9 one-time price, Dodo-managed license keys, and no app signup or cloud profile database. Keep local SQLite, Keychain, and UserDefaults.
4. Record proposed activation and offline policies. Two active Macs and a 30-day network-failure grace period are recommendations, not approved commercial terms. Resolve them, trial behavior, and update rights before licensing copy is finalized.
5. Record the intended user benefit and the overlapping alternatives. Original interaction design and working user value must support later differentiation claims.
6. Inventory developer access for Google, Zoom, Microsoft, Dodo test mode, and Apple signing when their phases need it. Do not provision a cloud database or an app-auth service.
7. Keep one shared brand domain with separate app pages as the later website strategy. Domain purchase, production provider review, live sales, and App Store submission do not block the native foundation.
8. Preserve applicable licenses, notices, and provenance for reused code and assets. Keep the approved prototype and original research unchanged.

### Technical requirements and boundaries

- Dodo is the source of license status and activation limits. The app stores a key, its activation instance, and a minimal validation cache locally.
- There is no Morrow account, profile, account session, purchase database, custom license server, or custom signed receipt in this architecture.
- Provider OAuth connections belong to calendar and meeting features. Removing app login does not remove their scopes, consent, or production approval requirements.
- Basic licensing uses Dodo-hosted payment links, automatic License Key fulfillment, and public licensing endpoints. Merchant API keys remain in trusted operator tools only.
- Direct distribution is the first licensing design. A later Mac App Store release requires a separate store-compatible payment and update assessment.

### Acceptance criteria

- The product contract distinguishes confirmed architecture from unresolved commercial policies.
- Native development can start without a domain, public website, or app-account registration.
- The initial differentiation brief names the intended user benefit and the evidence still needed, without promising approval or uniqueness.
- The access inventory identifies the required environments and permissions without containing secrets.

### UI integration

This phase extends the existing screens and shared services. It does not introduce a separate dashboard or replace the approved menu-bar navigation.

### External inputs and ownership

- Approved UI and local development tools. Provider accounts and Dodo test access are checked only when their implementation phases need them.

The implementation agent prepares and verifies the technical work within the authorized task. Account owners handle any required MFA, binding agreements, business verification, or provider decisions. Required release or financial authorization is obtained at the relevant action after the result is concrete.

### Deliverables and completion evidence

- Product and architecture decision
- Development access inventory
- Commercial-policy decisions to resolve
- Source-license register

### Exit gate

The user-visible result and acceptance criteria have recorded evidence. A compile, a mock response, or a successful deployment alone does not complete this phase. Record unresolved defects and external review status.

### Handoff record

- Source revision and build or deployment tested.
- Implemented behavior and screenshots or a short demonstration.
- Checks run, their actual outcomes, and any limitations.
- Migration, configuration, and credential names without secret values.
- Open defects, external dependencies, and the next concrete action.


## Phase 01. Build the native menu-bar shell

Status: **not started**. Dependencies: 00.

### Objective and user-visible result

A real Mac app opens from the status bar and matches the approved visual design using clearly marked development fixtures.

### Entry criteria

- Phase 00 has its completion evidence, or an independent prerequisite is explicitly tracked as pending.
- Existing working behavior remains usable. External review may continue separately, but an unapproved integration cannot be described as production-ready.

### Implementation sequence

1. Create the Xcode app and a small domain module. Separate native UI, local storage, calendar providers, provider authorization, and licensing responsibilities.
2. Implement NSStatusItem and an AppKit-hosted SwiftUI popover. Primary click opens the agenda. Outside click and Escape close it unless pinned.
3. Reproduce the approved spacing, typography, colors, cards, calendar grid, saved-link rows, and light and dark modes. The reference width is 432 points, with height constrained to the actual screen.
4. Implement native companion windows for settings, forms, and longer details. Preserve drafts when the popover closes. Avoid a large dashboard window as the default experience.
5. Create previews for every approved screen. Route real actions only when their owning phase is implemented. Development fixtures must never appear as customer calendar data.
6. Add proposed purchase, license-entry, activation, deactivation, offline, and recovery states in the same visual system. These are additions to the 64 approved screens and need visual review. Do not add app-signup or app-login screens.
7. Add keyboard navigation, VoiceOver labels, visible focus, reduced-motion behavior, and usable layouts for smaller displays and long event titles.

### Technical requirements and boundaries

- UI state is explicit: loading, empty, ready, stale, permission denied, and failed are different states.
- MenuBarController owns status-item and popover lifetime. Feature views render state and send actions. Provider requests do not block opening the popover.
- Fixtures are restricted to previews and development builds. A shipping control must perform its stated action or explain a real capability limit.

### Acceptance criteria

- Open and close the app from the status item, click outside, pin it, unpin it, and press Escape.
- Move between monitors and Spaces. Check visible placement with a crowded menu bar and both light and dark appearance.
- Compare native Meetings, Calendar, and Saved links screenshots with the approved design at the same size.
- Navigate the main flow without a mouse and read primary actions with VoiceOver.
- The screen inventory contains all 64 approved IDs plus a separately labeled list of proposed license states.

### Design coverage

All 64 approved screens receive native development previews. Real behavior belongs to the functional owners in the master screen inventory. Previews do not prove live provider behavior.

### External inputs and ownership

- Xcode is present. Apple account and release-signing credentials have not been checked.

The implementation agent prepares and verifies the technical work within the authorized task. Account owners handle any required MFA, binding agreements, business verification, or provider decisions. Required release or financial authorization is obtained at the relevant action after the result is concrete.

### Deliverables and completion evidence

- Runnable native development build
- Screenshot comparison
- Navigation and accessibility checklist

### Exit gate

The user-visible result and acceptance criteria have recorded evidence. A compile, a mock response, or a successful deployment alone does not complete this phase. Record unresolved defects and external review status.

### Handoff record

- Source revision and build or deployment tested.
- Implemented behavior and screenshots or a short demonstration.
- Checks run, their actual outcomes, and any limitations.
- Migration, configuration, and credential names without secret values.
- Open defects, external dependencies, and the next concrete action.


## Phase 02. Make the local calendar and saved links work

Status: **not started**. Dependencies: 01.

### Objective and user-visible result

The app displays real Apple Calendar events, remembers saved meeting links, and remains useful during a temporary connection failure.

### Entry criteria

- Phase 01 has its completion evidence, or an independent prerequisite is explicitly tracked as pending.
- Existing working behavior remains usable. External review may continue separately, but an unapproved integration cannot be described as production-ready.

### Implementation sequence

1. Create versioned SQLite migrations for sources, selected calendars, event snapshots, saved rooms, drafts, sync state, hidden occurrences, and reminder state. Store preferences in UserDefaults and secrets in Keychain.
2. Add the calendar usage descriptions and request EventKit full access only after the explanation screen. On macOS 14 or later, write-only access cannot power the agenda.
3. Load selected calendars and a bounded date range. Show day and month navigation, details, all-day events, local hiding, and search across the loaded range.
4. Persist the last successful snapshot per source. Display its age when refresh fails. A failing account must not erase another account's events.
5. Implement saved-link create, edit, delete, validation, and persistence. A saved room is a bookmark, separate from a scheduled calendar event.
6. Apply calendar visibility and local title-privacy preferences consistently. Exclude all-day events from the next joinable call.
7. Implement source diagnostics and permission recovery. Keep a useful saved-links experience when calendar access is denied.

### Technical requirements and boundaries

- A source occurrence keeps its source, account, calendar, provider event ID, and original occurrence start. A canonical occurrence can reference several source records.
- Deduplication uses reliable provider identifiers and provenance. Similar title and start time alone do not establish that two events are the same.
- A merged row retains the writable source identity. Date-only all-day values remain distinct from timestamps and use provider-specific end-date conversion.
- Local payloads remain local by default. Diagnostics omit event titles, attendees, meeting URLs, and tokens unless a user deliberately includes them.

### Acceptance criteria

- Allow, deny, and later restore Calendar permission on the real Mac. Each path remains navigable.
- Create two distinct events with the same title and start time. Both remain visible unless a reliable shared identity proves duplication.
- Create a saved room, restart the app, edit it, and delete it. No remote calendar item changes.
- Disconnect networking or fail one source refresh. Cached events remain visible with a stale label.
- Check a recurring event, a multi-day all-day event, a future date, an empty day, and a calendar with no edit rights.
- Migrate a prior SQLite fixture and verify records survive. Corruption or migration failure produces a recovery path, not silent data loss.

### Approved screens completed in this phase

| Screen ID | Name | Required behavior |
| --- | --- | --- |
| `welcome` | Welcome | Continue to choose a calendar source. Instant-call setup can be completed independently. |
| `source` | Choose a source | Apple Calendar uses macOS accounts. Direct Google access is a separate optional connection. |
| `permission` | Calendar permission | Continue simulates approval in this design. Denied leads to a repair screen. |
| `permission-denied` | Calendar permission denied | Show the exact system settings location and let the user continue with saved rooms or instant calls. |
| `calendar-pick` | Choose calendars | Source tags explain where an account came from. The same provider calendar is imported once. |
| `ready` | Ready and optional reminders | Notification permission is requested only after the user selects Enable reminders. |
| `today` | Today agenda | Join, Details, Calendar, Search, Start a call, and Schedule open their respective wireframes. |
| `month` | Expanded calendar | Select a date to view that day. Today restores the main agenda. |
| `tomorrow` | Another day | The selected date changes the list, while the menu bar retains the real next event. |
| `event` | Meeting details | Join opens the selected destination. Edit and Delete are available only for a writable event. |
| `read-only` | Read-only or unsupported event | Show the provider action for invited/read-only events and list the available local actions. |
| `no-link` | Event without a call link | A call link can be pasted locally. Updating the shared calendar remains a separate confirmed edit. |
| `search` | Search meetings and rooms | Search filters the sample results locally. No matches gets its own recovery state. |
| `search-empty` | No search results | Search covers loaded date ranges, not every event ever stored by a provider. |
| `empty` | Empty day | Start and Schedule stay available. Last sync status remains visible. |
| `offline` | Offline with cached agenda | Cached rows are marked stale. Joining known URLs can still be attempted; writes wait for connectivity. |
| `rooms` | Saved rooms | Room entries remember a destination and host label. A URL may expire independently of the saved bookmark. |
| `room-editor` | Save or edit a room | The URL is validated before saving. Deleting a bookmark removes only the local entry. |
| `calendar-settings` | Calendar visibility and filtering | Read-only and duplicate calendars stay identifiable. Filters apply consistently to agenda, status item, and reminders. |
| `appearance` | Appearance and title privacy | Hidden titles affect the status item, system and full-screen alerts, and minimized UI. Names remain visible when explicitly browsing details. |
| `general` | General preferences | Primary click opens agenda. Instant creation has an explicit button or shortcut. Launch at login remains optional. |
| `privacy` | Privacy and local data | Tokens use Keychain. Provider requests necessarily send authorization to that provider. Diagnostics redact sensitive fields. |
| `diagnostics` | Sync health and redacted diagnostics | A support report lists provider, error category, timestamp, and app version. Exclude titles, attendees, tokens and meeting URLs by default. |
| `hidden-events` | Hidden events and restore | Restore brings back this occurrence. Modified or canceled provider events are reconciled on refresh. |
| `all-day` | All-day event layout | An all-day event uses inclusive display dates and a provider-specific exclusive end date. It does not become the next joinable call. |

### External inputs and ownership

- A test calendar with deliberately created sample events. No personal calendar contents are required in reports.

The implementation agent prepares and verifies the technical work within the authorized task. Account owners handle any required MFA, binding agreements, business verification, or provider decisions. Required release or financial authorization is obtained at the relevant action after the result is concrete.

### Deliverables and completion evidence

- Real EventKit agenda demo
- Local persistence and migration checks
- Permission and stale-data recordings

### Exit gate

The user-visible result and acceptance criteria have recorded evidence. A compile, a mock response, or a successful deployment alone does not complete this phase. Record unresolved defects and external review status.

### Handoff record

- Source revision and build or deployment tested.
- Implemented behavior and screenshots or a short demonstration.
- Checks run, their actual outcomes, and any limitations.
- Migration, configuration, and credential names without secret values.
- Open defects, external dependencies, and the next concrete action.


## Phase 03. Build local provider connections and authorization

Status: **not started**. Dependencies: 02.

### Objective and user-visible result

A user connects a calendar provider directly, with tokens in Keychain and no Morrow account.

### Entry criteria

- Phase 02 has its completion evidence, or an independent prerequisite is explicitly tracked as pending.
- Existing working behavior remains usable. External review may continue separately, but an unapproved integration cannot be described as production-ready.

### Implementation sequence

1. Define source connection identity, granted capabilities, selected calendars, token references, health, and pending authorization state separately from licensing.
2. Implement system-browser OAuth with an audited native library, state, PKCE where supported, a bounded callback listener, cancellation, and clear retry behavior.
3. Start with a real Google Calendar test connection. Use the supported Desktop client and loopback redirect. Request only the scopes required for the implemented calendar features.
4. Read a stable provider account identity for source labels. Multiple connections remain separate. A checkout email or license key never selects or silently changes a calendar account.
5. Store provider tokens in Keychain. Rotate refreshed tokens safely, handle persistence errors, and prevent old authorization or refresh results from overwriting a new connection.
6. Implement account listing, reconnect, local disconnect, and explicit upstream revocation where supported. Retain other sources, rooms, drafts, and the last good cache.
7. Prepare development client registrations and test-user access. Record the data disclosure needed for later public provider verification. No basic app-login client or auth backend is required.

### Technical requirements and boundaries

- The approved auth screen is provider authorization. It is not a customer signup or purchase-owner session.
- Use public installed-app clients and supported redirects. Never place confidential client secrets or merchant API keys in the Mac binary.
- Request provider identity scopes only if needed for that integration. An identity used to label a calendar connection does not create a Morrow account.
- Purchase and licensing state is independent of provider tokens. Disconnecting a provider does not deactivate the product license.
- Public provider approval remains a phase 10 dependency. Eligible test-account flows are sufficient for this development phase.

### Acceptance criteria

- Connect a real test calendar and restore the connection after restarting the app without any app-login screen.
- Cancel consent, reject an invalid state or callback, deny a requested capability, and recover from revoked or expired access.
- Connect more than one provider identity without replacing the original connection or mixing calendars.
- Disconnect one source and confirm that other sources, saved rooms, and drafts remain intact.
- Verify provider tokens are in Keychain and absent from logs, exported diagnostics, and plain-text settings.

### Approved screens completed in this phase

| Screen ID | Name | Required behavior |
| --- | --- | --- |
| `provider-picker` | Connect a provider | Each provider connection uses the browser OAuth flow. Microsoft creation requires a supported work/school account. |
| `auth` | Browser authorization | Returning from the browser completes the account connection. A canceled flow returns here with an explanation. |
| `accounts` | Account management | Show source, capabilities, and reauthorization status. Disconnect affects the local connection, not provider events. |
| `reconnect` | Reconnect or admin approval | Differentiate an expired grant from an organization restriction. Preserve the original account identity. |
| `disconnect` | Disconnect a source | Removing a local connection leaves remote calendar events intact. Provider revocation is an explicit separate action. |

### External inputs and ownership

- Google development project, supported native OAuth client, eligible test accounts, and a test calendar. No app database or app-auth service.

The implementation agent prepares and verifies the technical work within the authorized task. Account owners handle any required MFA, binding agreements, business verification, or provider decisions. Required release or financial authorization is obtained at the relevant action after the result is concrete.

### Deliverables and completion evidence

- Real provider connection demo
- Native OAuth and Keychain checks
- Connection and permission recovery evidence
- Development client and scope register

### Exit gate

The user-visible result and acceptance criteria have recorded evidence. A compile, a mock response, or a successful deployment alone does not complete this phase. Record unresolved defects and external review status.

### Handoff record

- Source revision and build or deployment tested.
- Implemented behavior and screenshots or a short demonstration.
- Checks run, their actual outcomes, and any limitations.
- Migration, configuration, and credential names without secret values.
- Open defects, external dependencies, and the next concrete action.


## Phase 04. Finish joining, routing, and shortcuts

Status: **not started**. Dependencies: 03.

### Objective and user-visible result

The local app is useful day to day: users can find a meeting, choose its destination, and open it from the menu bar.

### Entry criteria

- Phase 03 has its completion evidence, or an independent prerequisite is explicitly tracked as pending.
- Existing working behavior remains usable. External review may continue separately, but an unapproved integration cannot be described as production-ready.

### Implementation sequence

1. Extract conference destinations from structured provider data, location, and descriptions. Label ordinary links as Open link rather than Join.
2. Validate HTTPS host and path rules. Reject executable schemes, misleading suffix matches, and unsupported destinations.
3. Support multiple links per event. Preserve the chosen destination and show which browser or meeting app receives it.
4. Implement browser routing and the supported browser-profile choices. Safari uses its current browser session. Keep a safe default-browser fallback.
5. Register global and in-app shortcuts. Detect conflicts without replacing a working binding with a failed one.
6. Implement local link overrides and reversible hiding. Make clear whether a link changes a local view or the shared provider event.
7. Create the first useful internal build. It combines the approved UI, real local events, saved links, local provider connections, and honest capability messages.

### Technical requirements and boundaries

- Opening a URL is the observable success. The app cannot claim that a person entered the call, authenticated to the correct provider account, or was admitted.
- Joining an existing Google Meet, Zoom, or Teams URL does not require hosting-provider OAuth. Creating new meetings does.
- Custom rules extend recognition and routing. They do not grant meeting-creation or calendar-write capabilities.

### Acceptance criteria

- Open real test Google Meet, Zoom, and Teams URLs using supported routes, including a missing native-app fallback.
- Check an ordinary URL, several meeting links, malformed input, a deceptive hostname, and a blocked URL scheme.
- Register a conflicting shortcut and confirm the previous shortcut still works.
- Use the app through sleep and wake, close the popover during navigation, and reopen without losing a draft.
- Verify the UI says Opened rather than Joined. It must not imply attendance tracking.

### Approved screens completed in this phase

| Screen ID | Name | Required behavior |
| --- | --- | --- |
| `opening` | Opening the right call | Opening the meeting URL does not prove the user joined the call. A fallback link remains available. |
| `routing` | Browser and app destinations | Only supported browser profiles are listed. Safari follows its current session; native meeting apps may ask for identity. |
| `link-rules` | Custom meeting-link rules | Match allowed HTTPS hosts and paths, then label and route the call link. Never open arbitrary script schemes. |
| `shortcuts` | Keyboard shortcuts | Record shortcuts explicitly. A conflict leaves the previous working binding in place. |
| `shortcut-conflict` | Shortcut conflict | Choose another binding or keep the old one. Shortcut labels in the product must update with the saved binding. |
| `link-choices` | Choose a detected call link | A trusted host/path match is labeled Join. Ordinary URLs are labeled Open link. |

### External inputs and ownership

- Installed browser and meeting-app combinations chosen for support. The support list must match what is actually tested.

The implementation agent prepares and verifies the technical work within the authorized task. Account owners handle any required MFA, binding agreements, business verification, or provider decisions. Required release or financial authorization is obtained at the relevant action after the result is concrete.

### Deliverables and completion evidence

- First useful internal build
- Link-recognition cases
- Routing and shortcut demo

### Exit gate

The user-visible result and acceptance criteria have recorded evidence. A compile, a mock response, or a successful deployment alone does not complete this phase. Record unresolved defects and external review status.

### Handoff record

- Source revision and build or deployment tested.
- Implemented behavior and screenshots or a short demonstration.
- Checks run, their actual outcomes, and any limitations.
- Migration, configuration, and credential names without secret values.
- Open defects, external dependencies, and the next concrete action.


## Phase 05. Prove Dodo checkout and license keys in sandbox

Status: **not started**. Dependencies: 04.

### Objective and user-visible result

A customer pays $9, receives a Dodo-issued key, and activates the native app without signup or a licensing backend.

### Entry criteria

- Phase 04 has its completion evidence, or an independent prerequisite is explicitly tracked as pending.
- Existing working behavior remains usable. External review may continue separately, but an unapproved integration cannot be described as production-ready.

### Implementation sequence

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

### Technical requirements and boundaries

- The native app calls public license activation, validation, and deactivation directly. All merchant management remains outside shipped code.
- Validate with license_key_instance_id as well as the key. Validation alone returns a validity result, so activation must establish the expected business and product binding.
- Initial activation requires connectivity. A local cached validation is not a custom cryptographically signed license. Keychain storage and offline rules are practical controls, not an unbreakable anti-piracy claim.
- The proposed 30-day grace applies only to eligible network failures after successful validation. Detect clock rollback and require online verification. Wrong-product, invalid, expired, or revoked keys do not qualify.
- Treat activation and deactivation timeouts as unknown outcomes. Do not blindly repeat an activation or enable an SDK's automatic mutation retry without proving that it cannot consume extra slots.
- License expiry, activation limits, trial availability, and included update rights must match the entitlement and approved customer-facing policy. The suggested two-Mac limit remains undecided until recorded.
- Direct-distribution licensing does not define the purchasing or copy-protection behavior of a later Mac App Store build.

### Acceptance criteria

- Buy the test product and verify that Dodo delivers the key by email. Activate it in the app without signup, an app-login session, or a custom API server.
- Try malformed, disabled, expired, and separate-sandbox-product keys. A valid key for a different business or product must not unlock the app.
- Restart repeatedly and confirm that the stored instance is validated rather than creating extra activations.
- Reach the configured activation limit, deactivate this Mac, and verify that the slot is freed when the result is confirmed.
- Interrupt activation and deactivation responses. Preserve the uncertainty and a recovery path without promising an idempotent API that has not been proved.
- Reinstall or remove local activation data and restore using the key, subject to Dodo's activation limit and the documented recovery path.
- Check offline launch inside and outside the approved grace period, first activation offline, clock rollback, and explicit invalid results. Preserve calendar data and drafts when access requires repair.
- Complete a sandbox refund or merchant revocation and confirm that the next online check disables the key. Never unlock from a payment-success URL alone.
- Inspect the artifact, logs, and diagnostics for merchant API keys, full license keys, tokens, checkout email, and unnecessary customer details.

### UI integration

This phase extends the existing screens and shared services. It does not introduce a separate dashboard or replace the approved menu-bar navigation.

Functional license states: `purchase`, `checkout-pending`, `checkout-canceled`, `checkout-failed`, `license-entry`, `license-activating`, `license-invalid`, `license-active`, `restore-license`, `device-limit`, `license-deactivate`, `offline-license`, `license-recheck-required`, `license-revoked`, `license-settings`.

### External inputs and ownership

- Dodo test business, product, automatic License Key entitlement, and a buyer email the operator controls. No production change or genuine charge is required.

The implementation agent prepares and verifies the technical work within the authorized task. Account owners handle any required MFA, binding agreements, business verification, or provider decisions. Required release or financial authorization is obtained at the relevant action after the result is concrete.

### Deliverables and completion evidence

- Sandbox purchase and emailed-key evidence
- Correct-product activation and instance-validation checks
- Device-limit and deactivation demo
- Offline and refund recovery results
- Secret-free native artifact check

### Exit gate

The user-visible result and acceptance criteria have recorded evidence. A compile, a mock response, or a successful deployment alone does not complete this phase. Record unresolved defects and external review status.

### Handoff record

- Source revision and build or deployment tested.
- Implemented behavior and screenshots or a short demonstration.
- Checks run, their actual outcomes, and any limitations.
- Migration, configuration, and credential names without secret values.
- Open defects, external dependencies, and the next concrete action.


## Phase 06. Connect Google Calendar and Google Meet

Status: **not started**. Dependencies: 05.

### Objective and user-visible result

Users can connect a work Google account independently, read its calendars, create a Meet link, and perform the writes supported by the granted permissions.

### Entry criteria

- Phase 05 has its completion evidence, or an independent prerequisite is explicitly tracked as pending.
- Existing working behavior remains usable. External review may continue separately, but an unapproved integration cannot be described as production-ready.

### Implementation sequence

1. Create the native provider OAuth client for direct provider access. Use a supported Desktop OAuth flow with the system browser, state, PKCE, and a loopback redirect on a random local port.
2. Enable the Calendar and Meet APIs needed by implemented features. Read the current scope definitions and request each permission when the user enables that capability.
3. Begin read access with calendar.calendarlist.readonly and calendar.events.readonly when sufficient. Escalate to calendar.events for supported shared-calendar writes, or a narrower owned-events scope if the product deliberately limits writes.
4. For direct instant Meet creation, use the documented meetings.space.created scope. Keep an instant meeting space separate from a scheduled calendar event and its conference data.
5. Implement account selection, refresh and revocation, calendar selection, pagination, sync cursors, invalid-cursor full resync, and last-good snapshots.
6. Implement a real minimal Google event create and edit path for scope verification. Preserve provider event IDs, permission errors, conference status, and the draft after failure.
7. Prevent duplication when the same Google calendar is also visible through EventKit. Retain both source identities where needed for a writable operation.
8. Record a complete OAuth demonstration for every requested sensitive capability. Prepare scope justifications and the review package. Submit during phase 10 after the public website and domain requirements are ready.
9. Complete development testing with eligible test accounts. Track brand verification, production publishing, sensitive-scope approval, and the public OAuth flow as later release checks.

### Technical requirements and boundaries

- Provider refresh tokens stay in the user's Keychain. No app backend stores customers' calendar refresh tokens for this desktop feature set.
- Each connection identifies its account and capabilities. Denied write permission preserves read and join behavior wherever the remaining grant permits it.
- For Calendar writes, event creation, conference readiness, and invitation send requests are separate observable outcomes. Never claim that invitees received an email.
- Only a proved, configured, and approved scope set can be advertised as publicly available. Testing-mode limits and Workspace admin restrictions are real error cases.
- Dodo licensing and Google provider access are independent. The purchase email does not need to match a connected calendar account.

### Acceptance criteria

- Use a key bought with one email and connect a different Google calendar account. License activation and provider identity remain independent across restart.
- Cancel consent, deny a scope, revoke a grant, and reconnect. Drafts and other connected sources survive.
- Load more than one response page, handle a cleared sync cursor, and show changed or canceled recurring occurrences.
- Create one Meet space without invitations, then create one test calendar event with a conference and a test guest through the appropriate API.
- Force a create timeout. Reconcile the operation before retrying so the provider receives only one logical event.
- Record development results and the prepared review package. Public approval and the non-test-account flow remain explicit phase 10 release dependencies.

### Approved screens completed in this phase

| Screen ID | Name | Required behavior |
| --- | --- | --- |
| `instant` | Start an instant call | Select provider and host account, create once, then choose Copy or Open. This flow sends no event invitations. |
| `generating` | Creating a meeting | The create button stays disabled until a definite outcome. Preview controls below represent provider outcomes. |
| `created` | Link created | The link can be copied without launching a browser. Saving a room is an explicit choice. |
| `creation-error` | Creation failure | Reconnect for an expired grant, choose another provider, or return to the draft. A timeout is reconciled before retry. |

### External inputs and ownership

- Google development project access, test calendars, test users, and API enablement. Domain ownership and public review are later phase 10 prerequisites.

The implementation agent prepares and verifies the technical work within the authorized task. Account owners handle any required MFA, binding agreements, business verification, or provider decisions. Required release or financial authorization is obtained at the relevant action after the result is concrete.

### Deliverables and completion evidence

- Google scope and client register
- Multi-account demo
- Prepared verification package
- Development results and deferred public-review status

### Exit gate

The user-visible result and acceptance criteria have recorded evidence. A compile, a mock response, or a successful deployment alone does not complete this phase. Record unresolved defects and external review status.

### Handoff record

- Source revision and build or deployment tested.
- Implemented behavior and screenshots or a short demonstration.
- Checks run, their actual outcomes, and any limitations.
- Migration, configuration, and credential names without secret values.
- Open defects, external dependencies, and the next concrete action.


## Phase 07. Add Zoom and Microsoft without mixing their limits

Status: **not started**. Dependencies: 06.

### Objective and user-visible result

Zoom and supported Microsoft work or school accounts can host calls, with explicit provider capabilities and recovery states.

### Entry criteria

- Phase 06 has its completion evidence, or an independent prerequisite is explicitly tracked as pending.
- Existing working behavior remains usable. External review may continue separately, but an unapproved integration cannot be described as production-ready.

### Implementation sequence

1. Add Zoom first, finish its provider checks, and then add Microsoft. Share the domain model, not assumptions about provider permissions.
2. Register Zoom's supported Public Client OAuth with PKCE and its separate public client ID. Use the required user-level scopes and direct token, refresh, and revoke operations without a client secret. Request external distribution approval where required.
3. Implement Zoom account identity, token rotation, instant meeting creation, joining links, expiry, and reconnect behavior. A hosted-meetings list is not a user's complete calendar.
4. Register the Microsoft native app in Entra and use the provider-supported public-client flow. Add delegated Graph permissions only for the implemented calendar and Teams actions.
5. Restrict standalone Teams online-meeting creation to supported work or school accounts. Account licensing, tenant policy, and admin consent can still block an otherwise valid sign-in.
6. Keep Outlook calendar events separate from standalone onlineMeeting objects. Use a calendar event API when the feature promises calendar scheduling and invitations.
7. Represent supported calendar and conference-provider pairs explicitly. For a Zoom link inside a Google calendar event, record both operations and recover each independently.
8. Add provider-specific help text, admin-restriction errors, revoke and disconnect handling, and direct-provider fallbacks.

### Technical requirements and boundaries

- A provider adapter declares read, create, edit, delete, recurring-scope, invitation, and conference capabilities. The UI uses those capabilities.
- Standalone conference creation does not schedule an event or send invitations.
- A partially successful cross-provider operation retains the event and conference identities. Retrying does not create another room or event.
- Use Zoom's documented public-client PKCE and Microsoft's supported native public-client flow. Public IDs may ship. Confidential secrets do not. If a requested capability cannot use a secure native flow, record a separate architecture decision rather than adding an app-account backend implicitly.

### Acceptance criteria

- Create and open a Zoom test meeting. Revoke the grant and repair it without affecting a Google connection.
- Create a Teams test meeting with an eligible account. Check personal-account rejection, tenant denial, and missing-consent messages.
- Create an Outlook test calendar event through the calendar API and inspect the actual event and conference outcomes.
- Interrupt a two-provider write after one operation succeeds. Retry only the incomplete operation or offer a deliberate cleanup.
- Check provider pagination, refresh-token replacement, rate-limit handling, and account-scoped diagnostics.
- Confirm developer-portal and distribution status before calling either integration production-ready.

### UI integration

This phase extends the existing screens and shared services. It does not introduce a separate dashboard or replace the approved menu-bar navigation.

### External inputs and ownership

- Zoom developer account, Microsoft tenant and test accounts, and any required admin or distribution review. No blanket organization permissions are assumed.

The implementation agent prepares and verifies the technical work within the authorized task. Account owners handle any required MFA, binding agreements, business verification, or provider decisions. Required release or financial authorization is obtained at the relevant action after the result is concrete.

### Deliverables and completion evidence

- Per-provider capability matrix
- Zoom and Microsoft live-test recordings
- Provider distribution-status register

### Exit gate

The user-visible result and acceptance criteria have recorded evidence. A compile, a mock response, or a successful deployment alone does not complete this phase. Record unresolved defects and external review status.

### Handoff record

- Source revision and build or deployment tested.
- Implemented behavior and screenshots or a short demonstration.
- Checks run, their actual outcomes, and any limitations.
- Migration, configuration, and credential names without secret values.
- Open defects, external dependencies, and the next concrete action.


## Phase 08. Complete scheduling, editing, recurrence, and Reminders

Status: **not started**. Dependencies: 07.

### Objective and user-visible result

The full scheduling UI performs real capability-aware operations and preserves user work through partial failures.

### Entry criteria

- Phase 07 has its completion evidence, or an independent prerequisite is explicitly tracked as pending.
- Existing working behavior remains usable. External review may continue separately, but an unapproved integration cannot be described as production-ready.

### Implementation sequence

1. Implement schedule forms with destination calendar, conference host, title, time zone, start, duration, guests, and a review step. Validate rights before enabling a mutation.
2. Fetch the requested date range before checking conflicts. Distinguish a confirmed free slot from a partially loaded or stale result.
3. Use IANA time zones and the event date for daylight-saving conversion. Show local dates as well as times. Never present time conversion as guest availability.
4. Implement supported recurrence rules with an end condition and an occurrence preview. Expose single-occurrence, future-occurrence, or whole-series edits only where the provider supports them.
5. Implement create, edit, delete, saved-details, partial-success, and write-error paths. Preserve the original values and provider identity when reopening an existing event.
6. Add a bounded local quick-add grammar with an editable preview. An ambiguous date must ask for a choice rather than silently create an event.
7. Add optional Apple Reminders through public EventKit APIs with a separate permission request. Support the fields that the public API exposes and direct advanced operations to Apple's app.
8. Recheck the complete screen inventory. Previously created previews must now resolve to the real source data and operation outcomes.

### Technical requirements and boundaries

- Mutations have a durable local operation ID, a draft, provider IDs when known, and reconciliation state. Cancellation or a timeout is not automatically safe to retry.
- Conflict checks cover the user's selected, readable calendars over the requested interval. They do not claim all guests are free.
- EventKit operations use public capabilities. Where EventKit cannot create or manage guest invitations, the app offers the provider action instead of a fake invitation control.
- Recurring source IDs and original occurrence starts survive edits and exceptions. The chosen edit scope is repeated in the final confirmation.
- The Reminders integration is optional for the user. It still has a defined implementation phase in the full-scope plan.

### Acceptance criteria

- Create, reopen, edit, and delete a real event for every advertised writable provider. Check invited and read-only events too.
- Check a future date outside the default cache window, a stale calendar, an overlap, and a conflict override.
- Check daylight-saving transitions, a meeting spanning midnight, an all-day range, and two displayed time zones with different local dates.
- Edit and cancel a single recurring occurrence. Check supported series scopes and ensure unsupported scopes do not appear.
- Fail conference creation after saving an event. Recover using the existing event ID and preserve the draft after a rejected write.
- Parse supported quick-add phrases and ambiguous input. Review always precedes a provider write.
- Allow and deny Reminders permission, create and complete a reminder, and verify denial leaves calendar use intact.

### Approved screens completed in this phase

| Screen ID | Name | Required behavior |
| --- | --- | --- |
| `schedule` | New meeting | Invite details are reviewed before the provider write. Native changes are enabled only for a capable source. |
| `conflict` | Conflict detection | Fetch the requested date range. Offer a free slot or an explicit Schedule anyway path. |
| `timezones` | Compare time zones | Display a preview rather than claiming attendee availability. Daylight-saving offsets use the chosen event date. |
| `recurrence` | Repeat rule | Offer only rules supported by the destination. Show the next occurrences before saving. |
| `review` | Review and send invitations | The prototype simulates the outcome. Production tracks event creation, conference readiness, and invitation delivery separately. |
| `saved` | Meeting saved | Creation returns an event identity before further actions. Reopening goes to that event. |
| `editing` | Edit an owned meeting | Editing begins from a real writable source event. Unsupported provider edits are directed to the provider instead. |
| `series` | Choose recurrence scope | Only supported scopes appear. The selected scope is shown again before save or cancellation. |
| `delete` | Cancel a meeting | Only an organizer/writable calendar event exposes cancellation. A confirmation is required before the provider write. |
| `partial` | Partial creation recovery | Retry only the failed operation against the existing event ID. Never create a duplicate event to recover. |
| `quick-add` | Natural-language quick add | This sample parses one prepared phrase. Production would use a tested local grammar with an editable preview. |
| `saved-details` | Saved event receipt | Preserve the provider event ID and show the confirmed time, recurrence, source and request outcome. |
| `write-error` | Save rejected or outcome unknown | A timeout is reconciled against the operation/event ID before allowing a repeated create request. |
| `reminders` | Apple Reminders list | Uses public EventKit capabilities and a separate Reminders permission. Advanced unsupported fields remain in the Apple app. |
| `new-reminder` | Create a reminder | First use requests Reminders permission. Save, completion, and recurring changes use public API-supported semantics. |
| `reminder-permission` | Separate Reminders permission | Denied Reminders access leaves calendar meetings working. Recovery uses System Settings. |

### External inputs and ownership

- Dedicated provider test calendars, test guests who expect invitations, and a test Reminders list.

The implementation agent prepares and verifies the technical work within the authorized task. Account owners handle any required MFA, binding agreements, business verification, or provider decisions. Required release or financial authorization is obtained at the relevant action after the result is concrete.

### Deliverables and completion evidence

- Provider-by-operation acceptance matrix
- Recurrence and time-zone checks
- Partial-write recovery demo
- Public EventKit Reminders demo

### Exit gate

The user-visible result and acceptance criteria have recorded evidence. A compile, a mock response, or a successful deployment alone does not complete this phase. Record unresolved defects and external review status.

### Handoff record

- Source revision and build or deployment tested.
- Implemented behavior and screenshots or a short demonstration.
- Checks run, their actual outcomes, and any limitations.
- Migration, configuration, and credential names without secret values.
- Open defects, external dependencies, and the next concrete action.


## Phase 09. Finish reminders, attention controls, and native polish

Status: **not started**. Dependencies: 08.

### Objective and user-visible result

Reminders arrive predictably, private titles stay private, and optional automatic behavior respects the user's preferences.

### Entry criteria

- Phase 08 has its completion evidence, or an independent prerequisite is explicitly tracked as pending.
- Existing working behavior remains usable. External review may continue separately, but an unapproved integration cannot be described as production-ready.

### Implementation sequence

1. Request notification permission after the user enables reminders. Implement lead times, sound, snooze, dismissal, and a permission-repair screen.
2. Deduplicate notifications by canonical occurrence and reminder rule. Reschedule after edits, cancellation, time-zone changes, sleep, and wake.
3. Implement opt-in full-screen reminders with Escape and a visible dismiss action. Keep them separate from system notification permission.
4. Implement opt-in automatic URL opening per calendar. Prevent duplicate opens after wake or a source merge, and keep manual join available.
5. Apply private-title mode to the status item, system notifications, full-screen alerts, and compact states. Explicit detail browsing can reveal the title.
6. Show an ongoing block using scheduled times. Do not infer attendance, microphone state, or actual meeting duration.
7. Finish launch-at-login, compact status-item settings, pinning behavior, support diagnostics, and appearance checks across displays.

### Technical requirements and boundaries

- Notifications and auto-open actions use separate persisted deduplication records. A hidden or canceled occurrence must not trigger a stale action.
- Lock-screen presentation follows the OS and the user's privacy settings. The app cannot promise that Focus mode will deliver every notification.
- Background timers refresh after wake. They do not continuously poll remote providers to keep a countdown moving.

### Acceptance criteria

- Check authorized, denied, and later-disabled notification access. Join remains available in every state.
- Snooze one occurrence, edit its time, cancel it, and wake the Mac near its start. Check the expected reminder count.
- Import the same event from two sources and confirm one alert and one optional auto-open.
- Use private-title mode on the lock screen, status item, system alert, and full-screen alert.
- Test Escape, Return, reduced motion, multiple monitors, and a full-screen foreground app.
- Check idle CPU, refresh frequency, and battery impact on a real Mac. Record the workload and any limitation before making performance claims.

### Approved screens completed in this phase

| Screen ID | Name | Required behavior |
| --- | --- | --- |
| `reminder` | Small meeting reminder | Join uses the event route. Snooze applies to this occurrence. Dismiss does not cancel the meeting. |
| `full-alert` | Optional full-screen reminder | Opt-in presentation. Escape dismisses. Return opens the configured call. Titles follow the privacy setting. |
| `active` | Scheduled meeting in progress | Remaining time follows calendar times. Rejoin and the next event are always available. |
| `notification-blocked` | Notifications disabled | Provide the macOS settings path. Full-screen alerts have a separate explicit preference. |
| `auto-open` | Confirm automatic opening | The app opens the call URL at the configured time. The provider controls sign-in and admission. Opt-in per calendar. |
| `notifications` | Reminder preferences | Each escalation is opt-in. Deduplicate by canonical event occurrence across sources and recover after sleep. |
| `private-alert` | Reminder with hidden title | Show generic wording in alerts when privacy mode is enabled. Opening details is an explicit action that reveals the title. |

### External inputs and ownership

- A Mac that can be locked and put to sleep during testing. No bypass of Focus or system permission settings is assumed.

The implementation agent prepares and verifies the technical work within the authorized task. Account owners handle any required MFA, binding agreements, business verification, or provider decisions. Required release or financial authorization is obtained at the relevant action after the result is concrete.

### Deliverables and completion evidence

- Reminder and auto-open recordings
- Privacy and sleep-wake matrix
- Measured native-behavior notes

### Exit gate

The user-visible result and acceptance criteria have recorded evidence. A compile, a mock response, or a successful deployment alone does not complete this phase. Record unresolved defects and external review status.

### Handoff record

- Source revision and build or deployment tested.
- Implemented behavior and screenshots or a short demonstration.
- Checks run, their actual outcomes, and any limitations.
- Migration, configuration, and credential names without secret values.
- Open defects, external dependencies, and the next concrete action.


## Phase 10. Build the shared brand website, provider approval, and SEO

Status: **not started**. Dependencies: 09.

### Objective and user-visible result

After the native app works, its brand page explains the app, offers download and Dodo checkout, and publishes accurate support and privacy information.

### Entry criteria

- Phase 09 has its completion evidence, or an independent prerequisite is explicitly tracked as pending.
- Existing working behavior remains usable. External review may continue separately, but an unapproved integration cannot be described as production-ready.

### Implementation sequence

1. Choose one brand domain and separate app paths. Build the portfolio homepage and Morrow page with actual screenshots, features, $9 one-time pricing, system requirements, support, and policies.
2. Link Buy to the environment-correct Dodo payment link. Explain emailed-key delivery, where to enter it, how to deactivate this Mac, and how to get help with a missing key or lost device.
3. For direct release, link Download to the signed and notarized artifact. Any future App Store button must point to its separate listing and store-compatible build.
4. Publish an accurate privacy policy. Describe local calendars, local license data, provider requests, Dodo billing and activation data, diagnostic consent, and deletion or support contacts. There is no app-profile database or app-account deletion flow.
5. Complete canonical URLs, public HTML, metadata, internal links, sitemap, mobile layout, and private operator-resource protection.
6. Apply ScrollLaunch's AI-readable-site prompt first and citation-data-pages prompt second. Show the route and evidence plan before changes. Do not invent data or imply either prompt guarantees ranking.
7. Verify the domain in Search Console, submit the sitemap, and inspect priority pages. Submit Google provider branding and any necessary Calendar or Meet scope verification using the working development demonstrations.
8. Check Zoom and Microsoft public-distribution and consent requirements separately. No Google app-account signup client, server callback, or basic-login auth provider is configured.
9. Use available hosting health checks and Dodo dashboard or notification settings for operator oversight. Verify a harmless supported alert. Native permission and license failures remain actionable local UI unless a user deliberately shares diagnostics.
10. Reuse read-only GumCLI access for totals, pages, queries, and URL inspection. Save a baseline, distinguish empty data from failed access, and choose one useful page improvement.
11. Prepare original free distribution material and tagged links when requested. Domain, website, SEO, and submission work remain after the native build.

### Technical requirements and boundaries

- Static pages and Dodo-hosted payment links do not require our own checkout API, customer database, license webhook, or login service.
- Shared brand pages do not merge product licenses or provider credentials. Each app checks its own expected business and product identity.
- Provider OAuth approval remains necessary where applicable even though app login was removed. GumCLI is a separate operator grant.
- Do not log or expose a license key or buyer email in public pages, analytics, exported URLs, or diagnostics. Any return URL carrying sensitive values must be handled and redacted appropriately.
- Public support and privacy URLs must exist before any later App Store submission. Store rules and direct-sale behavior are separate.

### Acceptance criteria

- Open the brand page, app page, download, Dodo checkout, support, privacy, and terms while signed out. No app-login gate appears.
- Perform a sandbox purchase, receive the key, and activate the downloadable test build. The checkout return does not unlock the app.
- Verify ordinary canonical HTML remains indexable after the AI-readable exports, and private material is excluded.
- Record the actual Google provider-review state and test the public flow after approval. Do not mark a prepared submission as approved.
- Receive any configured harmless operator alert and verify that native license or provider error paths do not send secrets automatically.
- Capture the real Search Console baseline and first-page decision without treating sparse queries as an access error.

### UI integration

This phase extends the existing screens and shared services. It does not introduce a separate dashboard or replace the approved menu-bar navigation.

### External inputs and ownership

- Later domain, DNS, website hosting, Dodo dashboard access, provider-review contacts, and Search Console property access. No app database or customer-auth configuration.

The implementation agent prepares and verifies the technical work within the authorized task. Account owners handle any required MFA, binding agreements, business verification, or provider decisions. Required release or financial authorization is obtained at the relevant action after the result is concrete.

### Deliverables and completion evidence

- Shared-site route and download report
- Checkout-to-key-to-activation demo
- Public provider-review register
- Supported alert evidence
- GumCLI baseline and first page decision

### Exit gate

The user-visible result and acceptance criteria have recorded evidence. A compile, a mock response, or a successful deployment alone does not complete this phase. Record unresolved defects and external review status.

### Handoff record

- Source revision and build or deployment tested.
- Implemented behavior and screenshots or a short demonstration.
- Checks run, their actual outcomes, and any limitations.
- Migration, configuration, and credential names without secret values.
- Open defects, external dependencies, and the next concrete action.


## Phase 11. Qualify the signed release and enable live license sales

Status: **not started**. Dependencies: 10.

### Objective and user-visible result

The signed download works on a clean Mac, and a live product can issue and validate the correct license keys after authorized go-live.

### Entry criteria

- Phase 10 has its completion evidence, or an independent prerequisite is explicitly tracked as pending.
- Existing working behavior remains usable. External review may continue separately, but an unapproved integration cannot be described as production-ready.

### Implementation sequence

1. Run the full native feature matrix with real provider test accounts and Dodo sandbox keys, including permission, multi-source, recurrence, privacy, offline, and license repair paths.
2. Archive with Developer ID signing, hardened runtime, secure timestamp, and the required native entitlements. Remove fixtures, debug-only paths, and secrets.
3. Submit for notarization, inspect the result, staple the ticket where applicable, and assess the exact downloaded artifact with Gatekeeper.
4. Configure signed native updates and test an upgrade from a previous build. Preserve calendar data, provider grants, key, activation ID, and binding metadata.
5. Run a signed beta and prepare differentiation evidence using the actual app, original screenshots, accurate notes, and applicable code and asset notices.
6. Prepare the live $9 product, automatic License Key entitlement, agreed activation limit and license length, business and product identifiers, and hosted payment link. Test and live resources are distinct.
7. Review concrete live configuration before authorized live writes. Any genuine charge or refund requires the specific authorization for that action. If not tested, record real-transaction verification as pending.
8. After release authorization, publish the verified download, release notes, and appropriate checkout link. Retain a rollback artifact and support instructions for activation, lost keys, device limits, and failed updates.
9. If a Mac App Store release is selected later, assess the separate store build, payment, sandbox, and update rules. Do not submit the direct-download activation and updater design unchanged.

### Technical requirements and boundaries

- No app signup, cloud profile, database migration, custom fulfillment webhook, or signed-license-receipt server is part of release readiness.
- Dodo entitlement configuration determines key expiry and activation limits. A one-time price alone does not imply a perpetual key or lifetime future upgrades.
- Correct-business and correct-product binding is established during activation. Test licenses and live licenses never cross environments.
- Notarization, App Review, code and asset rights, and Google provider approval remain separate checks.

### Acceptance criteria

- Download onto a clean Mac, confirm signing and Gatekeeper acceptance, enter a test key, connect a test provider, and perform a real meeting action without app signup.
- Upgrade and reinstall using the documented license-recovery paths. Do not consume extra activations on an ordinary restart or update.
- Reject wrong-product and wrong-environment keys, revoked keys, tampered local state, and an untrusted update. Preserve user data when licensing fails.
- Check approved hardware and macOS targets, native accessibility, sleep and wake, and actual browser or meeting-app fallback.
- Confirm live entitlement and payment-link settings after authorization. Record separately whether a genuine payment and key delivery were tested.
- Demonstrate claimed differentiation in the real build and preserve the source-license register. The release checklist names any pending external review.

### Approved screens completed in this phase

| Screen ID | Name | Required behavior |
| --- | --- | --- |
| `update` | Updates and restart recovery | Production uses signed, verified updates and restores settings after restart. Release notes and license notices stay accessible. |

### External inputs and ownership

- Apple signing access, provider approvals, Dodo business readiness, and the specific future go-live and release authorization.

The implementation agent prepares and verifies the technical work within the authorized task. Account owners handle any required MFA, binding agreements, business verification, or provider decisions. Required release or financial authorization is obtained at the relevant action after the result is concrete.

### Deliverables and completion evidence

- Signed artifact and checksum
- Notarization and Gatekeeper evidence
- Clean-install, key activation, and update recordings
- Live configuration checklist and transaction status
- Differentiation and license provenance
- Rollback and support guide

### Exit gate

The user-visible result and acceptance criteria have recorded evidence. A compile, a mock response, or a successful deployment alone does not complete this phase. Record unresolved defects and external review status.

### Handoff record

- Source revision and build or deployment tested.
- Implemented behavior and screenshots or a short demonstration.
- Checks run, their actual outcomes, and any limitations.
- Migration, configuration, and credential names without secret values.
- Open defects, external dependencies, and the next concrete action.


## Phase 12. Operate license support and improve from evidence

Status: **not started**. Dependencies: 11.

### Objective and user-visible result

Support handles license recovery through Dodo, and product and organic-search work follows observable evidence without a custom account backend.

### Entry criteria

- Phase 11 has its completion evidence, or an independent prerequisite is explicitly tracked as pending.
- Existing working behavior remains usable. External review may continue separately, but an unapproved integration cannot be described as production-ready.

### Implementation sequence

1. Use Dodo as the authoritative source for orders, delivered license grants, activation instances, refunds, and revocations. Inspect merchant records through trusted tools only when support needs them.
2. Document lost-key assistance, purchase verification, a lost or inaccessible Mac, activation-limit resets, and unknown activation outcomes. Do not build a customer login portal just to provide these initial support paths.
3. Verify current-device deactivation, periodic validation, offline grace, provider reconnection, and signed updates continue working in released artifacts.
4. Collect only necessary, consented diagnostics. Redact keys, tokens, billing details, event contents, meeting URLs, and raw provider bodies.
5. Back up source, signing and update material securely, and keep local SQLite migration recovery tested. A cloud profile-database backup or payment-event replay job is not part of this architecture.
6. Use supported hosting and Dodo operator notifications and checks. Do not assume a central server sees every local app failure.
7. Measure minimal consented funnel events such as download, checkout click, successful activation, and first useful action. Confirm revenue from Dodo, not client success flags. Account creation is not a funnel step.
8. Review indexing in week one, early search signals around day 14, and finalized comparable 28-day data. Choose one product or page improvement at a time.
9. Prepare original guides, demonstrations, and free distribution when requested. Scheduled work needs an explicitly configured runner; this plan schedules nothing.

### Technical requirements and boundaries

- Dodo, calendar providers, and artifact hosts still process the data their operations require. No app-login database does not mean no third parties or no privacy disclosure.
- Merchant-side operations, including listing remote devices and resetting activations, require privileged access and must never be enabled by embedding an API key in the app.
- Explicitly revoked or invalid licenses do not regain access through offline grace. Network-only grace is bounded and cannot prove immediate offline revocation.
- Support and licensing repairs do not delete remote meetings or local calendar drafts.

### Acceptance criteria

- Complete a recovery exercise for a lost key and an inaccessible Mac using verified merchant records without asking for passwords or payment-card details.
- Check that restart, upgrade, and supported recovery preserve the correct Dodo activation identity and product binding.
- Exercise local storage migration recovery and verify the signed update path on the released build.
- Produce one redacted diagnostic report and one Search Console comparison tied to an actual page or product change.
- Any configured operator check or alert has actual execution and receipt evidence.

### UI integration

This phase extends the existing screens and shared services. It does not introduce a separate dashboard or replace the approved menu-bar navigation.

### External inputs and ownership

- Actual launch date, support contact, and authorized Dodo merchant access for support. No user account or cloud database is required.

The implementation agent prepares and verifies the technical work within the authorized task. Account owners handle any required MFA, binding agreements, business verification, or provider decisions. Required release or financial authorization is obtained at the relevant action after the result is concrete.

### Deliverables and completion evidence

- Dodo-based support runbook
- License and local-storage recovery evidence
- First organic-search review
- Signed-update operations guide

### Exit gate

The user-visible result and acceptance criteria have recorded evidence. A compile, a mock response, or a successful deployment alone does not complete this phase. Record unresolved defects and external review status.

### Handoff record

- Source revision and build or deployment tested.
- Implemented behavior and screenshots or a short demonstration.
- Checks run, their actual outcomes, and any limitations.
- Migration, configuration, and credential names without secret values.
- Open defects, external dependencies, and the next concrete action.


## 12. Proposed purchase and license UI states

The 64 approved screens remain unchanged. The following 15 proposed licensing additions use the same visual system and require visual review in Phase 01. Their real behavior belongs to Phase 05. Phase 03 implements provider connections, not app signup. No custom device portal is added.

| State | Functional phase | Behavior |
| --- | --- | --- |
| `purchase` | 05 | Offer the $9 Dodo-hosted purchase and Enter license key. No signup or mandatory Google app login. |
| `checkout-pending` | 05 | Explain that the key arrives from Dodo after payment. Return to key entry; do not poll a nonexistent app entitlement endpoint. |
| `checkout-canceled` | 05 | Return to the app without access or an automatic repeat purchase. |
| `checkout-failed` | 05 | Explain the failed checkout and allow a deliberate retry of the hosted link. |
| `license-entry` | 05 | Collect a pasted key, explain Dodo verification, and keep it out of logs and ordinary preferences. |
| `license-activating` | 05 | Show activation in progress and prevent duplicate actions. Preserve an unknown outcome after timeout. |
| `license-invalid` | 05 | Distinguish malformed, nonexistent, expired, disabled, and wrong-product keys where the API provides evidence. |
| `license-active` | 05 | Show active access and this installation's status. Mask the key and retain its activation instance. |
| `restore-license` | 05 | Re-enter the original key or get purchase-recovery help. Do not offer app-account sign-in or email-only automatic ownership. |
| `device-limit` | 05 | Explain the activation limit. Offer current-device deactivation or support for a lost or inaccessible device. Do not promise remote device listing from public APIs. |
| `license-deactivate` | 05 | Confirm Deactivate this Mac and use its key and instance ID. Preserve recovery information if the result is unknown. |
| `offline-license` | 05 | Use the approved bounded grace after a prior successful check. Explain when online verification is next required. |
| `license-recheck-required` | 05 | Require a valid online check when grace expires, no valid cache exists, or time rollback is detected. Preserve app data. |
| `license-revoked` | 05 | Explain confirmed invalidation or refund status and offer recovery or support. No offline-grace override. |
| `license-settings` | 05 | Show masked license status, last successful check, current-Mac deactivation, and support. Provider connections remain a separate settings area. |


## 13. Complete approved screen inventory

Every approved screen has one functional phase owner. Phase 01 supplies native previews for all of them. A preview's owner is not evidence that its live implementation is complete.

### Screen `welcome`

**Welcome** · First launch · Functional phase 02.

Purpose: Introduce the product without asking for every permission at once.

Behavior: Continue to choose a calendar source. Instant-call setup can be completed independently.

Origin: Proposed onboarding · MeetPaw + EventKit app patterns

### Screen `source`

**Choose a source** · First launch · Functional phase 02.

Purpose: Separate reading a calendar from granting conference-creation access.

Behavior: Apple Calendar uses macOS accounts. Direct Google access is a separate optional connection.

Origin: MeetPaw direct providers · MeetingBar source choice · Calendr/Itsycal EventKit

### Screen `permission`

**Calendar permission** · First launch · Functional phase 02.

Purpose: Explain the macOS permission before displaying the system prompt.

Behavior: Continue simulates approval in this design. Denied leads to a repair screen.

Origin: EventKit integration · capability-aware proposed flow

### Screen `permission-denied`

**Calendar permission denied** · First launch · Functional phase 02.

Purpose: Give a concrete recovery path without trapping the user in onboarding.

Behavior: Show the exact system settings location and let the user continue with saved rooms or instant calls.

Origin: Proposed recovery state

### Screen `provider-picker`

**Connect a provider** · First launch · Functional phase 03.

Purpose: Show exactly what each optional account connection enables.

Behavior: Each provider connection uses the browser OAuth flow. Microsoft creation requires a supported work/school account.

Origin: MeetPaw provider APIs + official provider restrictions

### Screen `auth`

**Browser authorization** · First launch · Functional phase 03.

Purpose: Provide cancel, waiting, and retry states while authorization happens externally.

Behavior: Returning from the browser completes the account connection. A canceled flow returns here with an explanation.

Origin: MeetPaw OAuth · proposed cancellation and retry UX

### Screen `calendar-pick`

**Choose calendars** · First launch · Functional phase 02.

Purpose: Limit visible events and prevent duplicate imports before the first agenda.

Behavior: Source tags explain where an account came from. The same provider calendar is imported once.

Origin: Calendr/Itsycal visibility · Punctual source merging · proposed safer deduplication

### Screen `ready`

**Ready and optional reminders** · First launch · Functional phase 02.

Purpose: Allow an immediately useful agenda before optional notification permissions.

Behavior: Notification permission is requested only after the user selects Enable reminders.

Origin: Proposed staged onboarding

### Screen `today`

**Today agenda** · Daily use · Functional phase 02.

Purpose: Keep the next meaningful action prominent while retaining the rest of the day.

Behavior: Join, Details, Calendar, Search, Start a call, and Schedule open their respective wireframes.

Origin: Combined default · MeetPaw instant actions + MeetingBar joining + Calendr agenda

### Screen `month`

**Expanded calendar** · Daily use · Functional phase 02.

Purpose: Expose date navigation on demand without occupying the default agenda.

Behavior: Select a date to view that day. Today restores the main agenda.

Origin: Calendr + Itsycal date grid

### Screen `tomorrow`

**Another day** · Daily use · Functional phase 02.

Purpose: Distinguish browsing a future day from the real next meeting in the menu bar.

Behavior: The selected date changes the list, while the menu bar retains the real next event.

Origin: Proposed date browsing behavior

### Screen `event`

**Meeting details** · Daily use · Functional phase 02.

Purpose: Display identity, calendar, call destination, and organizer rights before action.

Behavior: Join opens the selected destination. Edit and Delete are available only for a writable event.

Origin: MeetPaw event actions + MeetingBar browser routing + proposed permission gating

### Screen `read-only`

**Read-only or unsupported event** · Daily use · Functional phase 02.

Purpose: Avoid offering a native edit that the source cannot perform.

Behavior: Show the provider action for invited/read-only events and list the available local actions.

Origin: Proposed capability gating prompted by MeetPaw edit mismatch

### Screen `no-link`

**Event without a call link** · Daily use · Functional phase 02.

Purpose: Use an Open action for ordinary calendar items instead of a misleading Join label.

Behavior: A call link can be pasted locally. Updating the shared calendar remains a separate confirmed edit.

Origin: Proposed explicit no-link handling

### Screen `search`

**Search meetings and rooms** · Daily use · Functional phase 02.

Purpose: Make a known event or recurring room accessible without scanning dates.

Behavior: Search filters the sample results locally. No matches gets its own recovery state.

Origin: Calendr search + Punctual command search + proposed room search

### Screen `search-empty`

**No search results** · Daily use · Functional phase 02.

Purpose: Explain search scope and provide a useful next step.

Behavior: Search covers loaded date ranges, not every event ever stored by a provider.

Origin: Proposed search boundary

### Screen `empty`

**Empty day** · Daily use · Functional phase 02.

Purpose: Show an intentional quiet day without suggesting a connection failure.

Behavior: Start and Schedule stay available. Last sync status remains visible.

Origin: MeetPaw empty agenda + proposed full-day scope

### Screen `offline`

**Offline with cached agenda** · Daily use · Functional phase 02.

Purpose: Keep known meetings visible through temporary source failures.

Behavior: Cached rows are marked stale. Joining known URLs can still be attempted; writes wait for connectivity.

Origin: Proposed improvement over MeetPaw clearing failed-account results

### Screen `instant`

**Start an instant call** · Start and share · Functional phase 06.

Purpose: Make the host account visible and separate link creation from opening a call.

Behavior: Select provider and host account, create once, then choose Copy or Open. This flow sends no event invitations.

Origin: MeetPaw provider creation · proposed explicit host selection

### Screen `generating`

**Creating a meeting** · Start and share · Functional phase 06.

Purpose: Represent the in-flight operation and prevent accidental duplicate creation.

Behavior: The create button stays disabled until a definite outcome. Preview controls below represent provider outcomes.

Origin: Proposed idempotent-operation UX

### Screen `created`

**Link created** · Start and share · Functional phase 06.

Purpose: Acknowledge link creation and offer separate copy/open actions.

Behavior: The link can be copied without launching a browser. Saving a room is an explicit choice.

Origin: MeetPaw LinkWidget + MeetingBar bookmarks

### Screen `creation-error`

**Creation failure** · Start and share · Functional phase 06.

Purpose: Keep a failed operation understandable and avoid silently creating a different calendar item.

Behavior: Reconnect for an expired grant, choose another provider, or return to the draft. A timeout is reconciled before retry.

Origin: Proposed recovery for provider and account errors

### Screen `opening`

**Opening the right call** · Start and share · Functional phase 04.

Purpose: Make the chosen browser or native app visible and offer recovery.

Behavior: Opening the meeting URL does not prove the user joined the call. A fallback link remains available.

Origin: MeetingBar opening policy + proposed join recovery

### Screen `rooms`

**Saved rooms** · Start and share · Functional phase 02.

Purpose: Keep recurring room URLs separate from scheduled calendar events.

Behavior: Room entries remember a destination and host label. A URL may expire independently of the saved bookmark.

Origin: MeetingBar bookmarks · proposed room management

### Screen `room-editor`

**Save or edit a room** · Start and share · Functional phase 02.

Purpose: Let users name, validate, and route a persistent meeting bookmark.

Behavior: The URL is validated before saving. Deleting a bookmark removes only the local entry.

Origin: MeetingBar bookmarks + proposed bookmark editor

### Screen `schedule`

**New meeting** · Schedule and edit · Functional phase 08.

Purpose: Create one event with an explicit destination calendar, time zone, and host.

Behavior: Invite details are reviewed before the provider write. Native changes are enabled only for a capable source.

Origin: MeetPaw ScheduleForm + Itsycal event fields + proposed scheduling controls

### Screen `conflict`

**Conflict detection** · Schedule and edit · Functional phase 08.

Purpose: Show precisely which of the user’s selected calendars overlap the requested slot.

Behavior: Fetch the requested date range. Offer a free slot or an explicit Schedule anyway path.

Origin: MeetPaw conflict warning expanded beyond its cached 24-hour window

### Screen `timezones`

**Compare time zones** · Schedule and edit · Functional phase 08.

Purpose: Translate one meeting time across named IANA zones and show local dates.

Behavior: Display a preview rather than claiming attendee availability. Daylight-saving offsets use the chosen event date.

Origin: Dato time-travel inspiration · proposed native zone comparison

### Screen `recurrence`

**Repeat rule** · Schedule and edit · Functional phase 08.

Purpose: Expose recurrence as a reviewable rule, with a clear end condition.

Behavior: Offer only rules supported by the destination. Show the next occurrences before saving.

Origin: Itsycal recurrence + proposed provider-aware editor

### Screen `review`

**Review and send invitations** · Schedule and edit · Functional phase 08.

Purpose: Make the calendar write and outgoing invitations an explicit final step.

Behavior: The prototype simulates the outcome. Production tracks event creation, conference readiness, and invitation delivery separately.

Origin: Proposed review step for provider mutations

### Screen `saved`

**Meeting saved** · Schedule and edit · Functional phase 08.

Purpose: Confirm the calendar event while reporting the conference and invitation states accurately.

Behavior: Creation returns an event identity before further actions. Reopening goes to that event.

Origin: Proposed operation receipt

### Screen `editing`

**Edit an owned meeting** · Schedule and edit · Functional phase 08.

Purpose: Preserve original dates, durations, and guests while showing writable capabilities.

Behavior: Editing begins from a real writable source event. Unsupported provider edits are directed to the provider instead.

Origin: MeetPaw edit UX corrected with explicit source capabilities

### Screen `series`

**Choose recurrence scope** · Schedule and edit · Functional phase 08.

Purpose: Prevent an occurrence edit from silently changing an entire series.

Behavior: Only supported scopes appear. The selected scope is shown again before save or cancellation.

Origin: Itsycal recurrence semantics + proposed provider constraints

### Screen `delete`

**Cancel a meeting** · Schedule and edit · Functional phase 08.

Purpose: Explain whether an action cancels for guests, removes a local item, or deletes a bookmark.

Behavior: Only an organizer/writable calendar event exposes cancellation. A confirmation is required before the provider write.

Origin: Proposed recovery and rights check over immediate swipe deletion

### Screen `partial`

**Partial creation recovery** · Schedule and edit · Functional phase 08.

Purpose: Retain a successful event when only conferencing or notification fails.

Behavior: Retry only the failed operation against the existing event ID. Never create a duplicate event to recover.

Origin: Proposed correction for MeetPaw provider fallback/retry ambiguity

### Screen `reminder`

**Small meeting reminder** · Join and reminders · Functional phase 09.

Purpose: Give the user one clear join action without taking over the screen.

Behavior: Join uses the event route. Snooze applies to this occurrence. Dismiss does not cancel the meeting.

Origin: MeetingBar notifications + MeetPaw lead time + proposed snooze

### Screen `full-alert`

**Optional full-screen reminder** · Join and reminders · Functional phase 09.

Purpose: Provide a deliberate prominent reminder with an obvious escape action.

Behavior: Opt-in presentation. Escape dismisses. Return opens the configured call. Titles follow the privacy setting.

Origin: MeetingBar + Calendr + Dato full-screen alert reference

### Screen `active`

**Scheduled meeting in progress** · Join and reminders · Functional phase 09.

Purpose: Show the scheduled ongoing block without implying microphone or attendance monitoring.

Behavior: Remaining time follows calendar times. Rejoin and the next event are always available.

Origin: MeetingBar countdown · proposed explicit scheduled-time semantics

### Screen `notification-blocked`

**Notifications disabled** · Join and reminders · Functional phase 09.

Purpose: Show why a system reminder did not appear and retain manual joining.

Behavior: Provide the macOS settings path. Full-screen alerts have a separate explicit preference.

Origin: Proposed notification permission recovery

### Screen `auto-open`

**Confirm automatic opening** · Join and reminders · Functional phase 09.

Purpose: Explain precisely what the optional auto-open setting will do.

Behavior: The app opens the call URL at the configured time. The provider controls sign-in and admission. Opt-in per calendar.

Origin: MeetingBar auto-join capability · proposed explicit consent UI

### Screen `accounts`

**Account management** · Accounts and routing · Functional phase 03.

Purpose: Separate calendar-reading accounts from conference-hosting accounts.

Behavior: Show source, capabilities, and reauthorization status. Disconnect affects the local connection, not provider events.

Origin: MeetPaw multi-account + MeetingBar/Calendr source boundaries

### Screen `reconnect`

**Reconnect or admin approval** · Accounts and routing · Functional phase 03.

Purpose: Restore access without deleting cached meetings or losing drafts.

Behavior: Differentiate an expired grant from an organization restriction. Preserve the original account identity.

Origin: Proposed provider-specific authorization recovery

### Screen `disconnect`

**Disconnect a source** · Accounts and routing · Functional phase 03.

Purpose: Explain local token removal and optional upstream grant revocation.

Behavior: Removing a local connection leaves remote calendar events intact. Provider revocation is an explicit separate action.

Origin: MeetPaw sign-out + proposed accurate revocation semantics

### Screen `calendar-settings`

**Calendar visibility and filtering** · Accounts and routing · Functional phase 02.

Purpose: Control which events appear, which trigger alerts, and which accept new events.

Behavior: Read-only and duplicate calendars stay identifiable. Filters apply consistently to agenda, status item, and reminders.

Origin: Calendr + Itsycal visibility · MeetingBar filters

### Screen `routing`

**Browser and app destinations** · Accounts and routing · Functional phase 04.

Purpose: Reduce wrong-account joins by making destination selection explicit.

Behavior: Only supported browser profiles are listed. Safari follows its current session; native meeting apps may ask for identity.

Origin: MeetingBar per-service routing + proposed account rule precedence

### Screen `link-rules`

**Custom meeting-link rules** · Accounts and routing · Functional phase 04.

Purpose: Support additional joining services without implying they support native creation.

Behavior: Match allowed HTTPS hosts and paths, then label and route the call link. Never open arbitrary script schemes.

Origin: MeetingBar service detection · Dato custom services · proposed safe rule editor

### Screen `shortcuts`

**Keyboard shortcuts** · Preferences and support · Functional phase 04.

Purpose: Provide discoverable configurable shortcuts with conflict detection.

Behavior: Record shortcuts explicitly. A conflict leaves the previous working binding in place.

Origin: MeetPaw fixed provider shortcuts + MeetingBar/Calendr configurable hotkeys

### Screen `shortcut-conflict`

**Shortcut conflict** · Preferences and support · Functional phase 04.

Purpose: Explain a shortcut registration failure at the time it is chosen.

Behavior: Choose another binding or keep the old one. Shortcut labels in the product must update with the saved binding.

Origin: Proposed repair over ignored Carbon registration failures

### Screen `notifications`

**Reminder preferences** · Preferences and support · Functional phase 09.

Purpose: Control lead times, sound, snooze behavior, full-screen alerts, and automatic opening.

Behavior: Each escalation is opt-in. Deduplicate by canonical event occurrence across sources and recover after sleep.

Origin: MeetPaw reminders + MeetingBar/Calendr configurable alerts

### Screen `appearance`

**Appearance and title privacy** · Preferences and support · Functional phase 02.

Purpose: Customize a small menu-bar footprint and apply private-title mode to all surfaces.

Behavior: Hidden titles affect the status item, system and full-screen alerts, and minimized UI. Names remain visible when explicitly browsing details.

Origin: MeetingBar status controls + Itsycal compactness · proposed consistent privacy

### Screen `general`

**General preferences** · Preferences and support · Functional phase 02.

Purpose: Define a predictable menu-bar entry without accidental instant-call creation.

Behavior: Primary click opens agenda. Instant creation has an explicit button or shortcut. Launch at login remains optional.

Origin: Proposed entry behavior · MeetPaw launch-at-login

### Screen `privacy`

**Privacy and local data** · Preferences and support · Functional phase 02.

Purpose: Explain exactly where data is stored, sent, and deleted.

Behavior: Tokens use Keychain. Provider requests necessarily send authorization to that provider. Diagnostics redact sensitive fields.

Origin: MeetPaw local storage with corrected privacy copy · proposed data controls

### Screen `diagnostics`

**Sync health and redacted diagnostics** · Preferences and support · Functional phase 02.

Purpose: Show source-specific status and repair one broken account without erasing the whole agenda.

Behavior: A support report lists provider, error category, timestamp, and app version. Exclude titles, attendees, tokens and meeting URLs by default.

Origin: Proposed reliability UI + MeetingBar diagnostics patterns

### Screen `update`

**Updates and restart recovery** · Preferences and support · Functional phase 11.

Purpose: Make update state visible without interrupting an imminent meeting.

Behavior: Production uses signed, verified updates and restores settings after restart. Release notes and license notices stay accessible.

Origin: Proposed release-ready distribution

### Screen `reminders`

**Apple Reminders list** · Optional reminders · Functional phase 08.

Purpose: Offer a separate opt-in list alongside meetings without requiring it for calendar use.

Behavior: Uses public EventKit capabilities and a separate Reminders permission. Advanced unsupported fields remain in the Apple app.

Origin: Calendr + current Itsycal reminder support · later release

### Screen `new-reminder`

**Create a reminder** · Optional reminders · Functional phase 08.

Purpose: Use supported fields with a visible destination reminder list.

Behavior: First use requests Reminders permission. Save, completion, and recurring changes use public API-supported semantics.

Origin: Calendr reminder creation + Itsycal completion reference · later release

### Screen `quick-add`

**Natural-language quick add** · Schedule and edit · Functional phase 08.

Purpose: Preview a parsed date and destination before any save.

Behavior: This sample parses one prepared phrase. Production would use a tested local grammar with an editable preview.

Origin: Calendr EventTitleParser · proposed integrated quick add

### Screen `link-choices`

**Choose a detected call link** · Daily use · Functional phase 04.

Purpose: Keep multiple recognized conference destinations explicit.

Behavior: A trusted host/path match is labeled Join. Ordinary URLs are labeled Open link.

Origin: MeetingBar alternate candidates + Itsycal host validation

### Screen `hidden-events`

**Hidden events and restore** · Daily use · Functional phase 02.

Purpose: Make local dismissal reversible without changing the remote event.

Behavior: Restore brings back this occurrence. Modified or canceled provider events are reconciled on refresh.

Origin: MeetingBar dismissal and restore

### Screen `saved-details`

**Saved event receipt** · Schedule and edit · Functional phase 08.

Purpose: Reopen the actual draft values rather than another sample event.

Behavior: Preserve the provider event ID and show the confirmed time, recurrence, source and request outcome.

Origin: Proposed verifiable mutation receipt

### Screen `write-error`

**Save rejected or outcome unknown** · Schedule and edit · Functional phase 08.

Purpose: Keep the draft and distinguish a definite rejection from a network timeout.

Behavior: A timeout is reconciled against the operation/event ID before allowing a repeated create request.

Origin: Proposed safe write recovery

### Screen `reminder-permission`

**Separate Reminders permission** · Optional reminders · Functional phase 08.

Purpose: Ask for Reminders access only when this optional integration is enabled.

Behavior: Denied Reminders access leaves calendar meetings working. Recovery uses System Settings.

Origin: Calendr + Itsycal separate EventKit permissions · later release

### Screen `all-day`

**All-day event layout** · Schedule and edit · Functional phase 02.

Purpose: Keep calendar dates distinct from timed calls.

Behavior: An all-day event uses inclusive display dates and a provider-specific exclusive end date. It does not become the next joinable call.

Origin: Calendr + Itsycal all-day semantics · proposed composer state

### Screen `private-alert`

**Reminder with hidden title** · Join and reminders · Functional phase 09.

Purpose: Apply title privacy to prominent alerts as well as the menu bar.

Behavior: Show generic wording in alerts when privacy mode is enabled. Opening details is an explicit action that reveals the title.

Origin: Proposed consistent title privacy across all reminder types

## 14. Provider approval, Dodo setup, checks, and SEO walkthrough

This section preserves the full setup guide in the master document so it can be imported on its own. The separately exported [service guide](Service-Access-and-SEO.md) contains the same instructions.

Build the native app first. Configure test access when its phase needs it, and defer website and public release work until later.

The app has no customer signup, app-login service, cloud profile database, or custom licensing server. No setup command below has been executed by this document export.

### Access to prepare

- Xcode and Apple development signing for the native build. Release certificates and notarization are later prerequisites.
- Google developer access and test users for Calendar and Meet.
- Zoom developer access with Public Client OAuth and PKCE for native hosting.
- Microsoft Entra registration and eligible Graph test accounts.
- Dodo test business access, an automatically fulfilled License Key entitlement, and a $9 one-time test product.
- GitHub for source, and later website or artifact hosting. No app-auth or database provisioning is required.

### Configure Dodo in phase 5

1. In Dodo test mode, create a License Key entitlement with Automatic fulfillment. Choose the agreed activation limit and License Length. No expiration is appropriate only if the approved policy is perpetual access.
2. Attach that entitlement to the $9 one-time test product. Use quantity one for an individual purchase unless the customer deliberately buys more.
3. Record the expected business ID, product ID, environment, and checkout link. These identifiers are distinct from a secret merchant API key.
4. Use the hosted static payment link. No custom checkout-session endpoint or payment database is needed for this selected flow.
5. Complete a sandbox purchase and verify emailed-key delivery. A return URL is not proof of payment.
6. Enter the key in the native app. Activate through Dodo's public license endpoint and check the returned business and product before enabling access.
7. Store the key and returned instance in Keychain. Validate with both values on later launches, and offer current-device deactivation.
8. Check wrong-product keys, activation limits, unknown network outcomes, offline grace, and sandbox refund or revocation behavior.

```text
# URL shapes only. Replace PRODUCT_ID with the actual environment's product.
https://test.checkout.dodopayments.com/buy/PRODUCT_ID?quantity=1
https://checkout.dodopayments.com/buy/PRODUCT_ID?quantity=1

# Native public API contracts. Do not embed a merchant API key.
POST /licenses/activate
  license_key, name
POST /licenses/validate
  license_key, license_key_instance_id
POST /licenses/deactivate
  license_key, license_key_instance_id
```

Test public APIs use `https://test.dodopayments.com`; production uses `https://live.dodopayments.com`. Key issuance and refund status are managed by Dodo. Our app needs no fulfillment webhook or mirrored entitlement database. See [Dodo licensing](https://docs.dodopayments.com/features/license-keys) and the publisher's [static payment-link guide](https://github.com/dodopayments/skills/blob/main/dodo-payments/checkout-integration/SKILL.md).

### Keep merchant tools out of the shipped app

Remote device listing, administrative activation repair, key lookup, and refunds use privileged Dodo dashboard or operator access. Initially, support handles a lost key or inaccessible Mac after checking the purchase. Do not promise a customer device portal from the public licensing endpoints.

Dodo account MCP is an optional operator tool. Reuse an existing connection when available. A new connection needs browser consent for the intended business and test mode. Its authentication is developer access, not an app-login feature.

```text
# Optional operator setup, only if the connection is needed and not already present.
codex mcp add morrow-dodo-test --url 'https://mcp.dodopayments.com/mcp'
codex mcp login morrow-dodo-test
```

The [Dodo account MCP](https://mcp.dodopayments.com/) and documentation MCP are different. Start with test-mode access and the necessary permissions. Future live writes and genuine transactions require the relevant explicit authorization.

### Configure native provider access in phases 3, 6, and 7

1. Use macOS EventKit for system calendars and request full event access when the agenda needs to read them. Saved rooms remain usable when access is denied.
2. For direct Google access, create the supported Desktop OAuth client and use a system-browser flow with state, PKCE, and a loopback callback. Keep customer tokens in Keychain.
3. Request only the needed Calendar and Meet scopes. This is provider access, not basic Google login for a Morrow customer account.
4. For Zoom, enable Public Client OAuth, use its separate public client ID, and implement the supported PKCE token, refresh, and revoke flow. There is no client secret in this public-client flow.
5. For Microsoft, register the native public client and the required delegated Graph permissions. Confirm eligibility and organization restrictions with a test account.
6. Keep provider account IDs, selected calendars, refresh state, and capabilities separate from license-key state. A purchase email never determines the selected calendar.

See [Google desktop OAuth](https://developers.google.com/identity/protocols/oauth2/native-app), [Zoom public-client PKCE](https://developers.zoom.us/docs/integrations/PKCE/), and [Microsoft online-meeting eligibility](https://learn.microsoft.com/en-us/graph/api/application-post-onlinemeetings?view=graph-rest-1.0). If a future capability cannot use a secure native flow, record that architecture decision before adding infrastructure. Never hide a confidential secret in the binary.

### Use Google developer tools only where useful

Cloud CLI and Workspace CLI are optional operator tools. They do not replace the app's own OAuth registration or a user's provider consent. No tool connection is implied by these examples.

```text
# After installing gcloud, if project operations need it.
gcloud auth login
gcloud projects describe PROJECT_ID

# After installing gws and configuring a separate operator OAuth client.
gws auth login -s calendar
```

[gws](https://github.com/googleworkspace/cli) is useful for controlled API tests but states that it is not an officially supported Google product. Use a dedicated test calendar and narrow scopes. Google Cloud remote MCP is optional and has separate IAM, API, OAuth, and billing prerequisites.

### Complete public provider approval in phase 10

1. Build the later shared brand website, the app page, and accurate public privacy, support, and applicable terms pages.
2. Verify the domain and configure Google Branding with the actual product identity, monitored support address, public URLs, logo, authorized domains, and developer contact.
3. Check Audience and eligible test users during development. Do not describe a Testing-only flow as public production approval.
4. Review the exact Calendar and Meet scopes in Data Access. Prepare a justification and a working demonstration for each requested sensitive capability.
5. Use the native client and its supported callback. There is no app-auth callback, Web server client, app-user session exchange, or basic app-signup flow.
6. Publish and verify branding and submit scope review where required. Track actual statuses separately. After approval, test a clean production provider connection outside the test list.
7. Check Zoom distribution review and Microsoft tenant consent separately. Removing app login does not remove provider review.

Use the current [Google branding](https://developers.google.com/identity/protocols/oauth2/production-readiness/brand-verification) and [scope-review guidance](https://developers.google.com/identity/protocols/oauth2/production-readiness/sensitive-scope-verification). This approval work stays after the native development flow is proved.

### Prepare the shared website and SEO in phase 10

1. Use one brand domain with a separate path for each product. Morrow's page explains the working native app, compatibility, price, direct download, and Dodo key delivery.
2. Map actual search intent to useful public pages. Set canonical HTML, titles, internal links, robots rules, and the sitemap. Keep merchant and operator material private.
3. Run the first ScrollLaunch prompt below. Review its route inventory and plan before changes.
4. Run the second prompt and publish a data page only when its authorized evidence supports a useful claim.
5. Deploy, verify the Search Console property, submit the sitemap, and inspect priority pages.
6. Check the download-to-key-to-activation journey and public provider connections. Then save the GumCLI baseline and select one improvement.

```text
Fetch https://www.scrolllaunch.com/prompts/ai-readable-site.md and read its
Prompt section. Show the route inventory and plan before writing code.
Keep canonical HTML indexable and private material out of exports.

Then fetch https://www.scrolllaunch.com/prompts/ai-citation-data-pages.md.
Read its Prompt section. Show an authorized source, method, and useful
publishable finding before building a data page. If evidence is missing,
record that and continue independent launch work.
```

### Read actual Search Console data with GumCLI

Reuse an existing authorized read-only operator profile first. A new profile uses a separate Desktop OAuth client and `https://www.googleapis.com/auth/webmasters.readonly`. It is unrelated to customer calendar connections. Pass its client secret through secret-stdin as described in the full Markdown spec.

```text
gum --profile seo read searchconsole.sites.list --output json

# Only when the existing operator grant needs login after client setup.
gum --profile seo auth login --service searchconsole

# Replace the property, URLs, and dates with the actual launch window.
gum --profile seo read searchconsole.searchanalytics.query --args '{"siteUrl":"sc-domain:APP_DOMAIN","body":{"startDate":"2026-10-18","endDate":"2026-11-14","type":"web","dataState":"final","dimensions":["page","query"],"rowLimit":1000}}' --output json

gum --profile seo read searchconsole.urlInspection.index.inspect --args '{"body":{"siteUrl":"sc-domain:APP_DOMAIN","inspectionUrl":"https://APP_DOMAIN/"}}' --output json

python3 "$HOME"/.codex/skills/launch-app-seo/scripts/search_console_report.py --profile seo --site-url sc-domain:APP_DOMAIN --end-date 2026-11-14 --inspect https://APP_DOMAIN/
```

Query totals with dimensions omitted, pages with page, and search terms with query. Use finalized comparable windows in Pacific Time. The dates above are placeholders, not this app's launch baseline. An access error is not zero traffic, and rare queries may be omitted. Fix priority indexing failures before writing more pages. See [GumCLI reporting](https://gumcli.dev/search-console).

### Test operational checks without inventing a backend

Use available website and artifact-host health checks, supported Dodo merchant notifications, signed-update checks, and verified support procedures. Confirm any configured alert actually arrives. Native permission and activation failures need local recovery and redacted diagnostics; they do not require silently sending calendar details or keys to a central server.

### What can run while you are away?

During an authorized active run, the agent can build and test native features, prepare provider review material, and exercise sandbox licensing with granted operator access. Credentials do not create an always-running process. Local work needs an awake Mac, and scheduled work needs a configured runner. MFA, agreements, provider decisions, and live actions may still require your involvement.

## 15. Full read-only GumCLI client setup

Reuse an existing working profile before creating a new operator client. This setup is for the developer's Search Console reporting, not for customers logging into the Mac app. The property account must already have access to the chosen Search Console property.

If GumCLI is missing, the recorded qualified Homebrew formula is `brew install ehmo/tap/gum`. Check the current release and help before use. Enable Google Search Console API in the operator project. Configure only `https://www.googleapis.com/auth/webmasters.readonly`. For an External app in Testing, add the property account under Test users. Create a Desktop OAuth client.

The following shell prompts pass the client secret through standard input instead of a visible argument:

```bash
printf 'Paste the Desktop client ID and press Enter: '
read -r GUM_DESKTOP_ID
printf 'Paste the Desktop client secret and press Enter: '
read -rs GUM_DESKTOP_SECRET
printf '\n'

printf '%s' "$GUM_DESKTOP_SECRET" |
  gum --profile seo auth use-oauth-client \
    --client-id "$GUM_DESKTOP_ID" --secret-stdin

unset GUM_DESKTOP_ID GUM_DESKTOP_SECRET

gum --profile seo auth login --service searchconsole
gum --profile seo read searchconsole.sites.list --output json
```

Use the exact property from `sites.list`. Domain properties begin with `sc-domain:`. URL-prefix properties include the scheme and exact prefix. A 403 is an access problem, not evidence of zero impressions. Rare queries may be omitted even when property totals are nonzero.

The performance request forms in the guide were recorded with GumCLI 2.3.3. Use the current CLI's schema if it has changed. Dates in example commands are examples, not this product's launch window. Keep tokens, raw private reports, and client credentials out of a public notes repository.

## 16. Release, privacy, and operations rules

### Later shared brand website

Use **one brand domain for the app portfolio**, with a brand homepage and a separate product page for each app. There is no requirement to buy a separate domain for every product. The actual brand and domain are undecided.

Example paths on the future domain are:

| Page | Example path | Purpose |
| --- | --- | --- |
| Brand homepage | `/` | Introduce the brand and link to the available apps. |
| Morrow product page | `/apps/morrow` | Explain the menu-bar app and provide its download action. |
| Another app | `/apps/clipboard-shelf` | Give another released app its own features, screenshots, and download. |
| Keep-awake app | `/apps/keep-awake` | Provide a separate product page when that app is ready. |
| Morrow support | `/apps/morrow/support` | App-specific help and actual contact information. |
| Morrow privacy | `/apps/morrow/privacy` | Explain the app's actual data use, storage, providers, and deletion process. |
| Morrow terms | `/apps/morrow/terms` | State the applicable purchase and usage terms. |

These paths are examples, not approved product names. Build the brand homepage and Morrow page when needed. Other app pages follow their own product readiness.

Each product page needs real screenshots, a concise feature description, the applicable price, supported macOS versions, a clear download button, and links to its support and policies. Sharing a domain does not merge product licenses, Dodo product IDs, or provider OAuth registrations.

| Distribution route | Download action | Hosting responsibility |
| --- | --- | --- |
| Mac App Store | Open the app's Apple listing with a clearly labeled App Store button. | Apple hosts the store download. |
| Direct distribution | Download the signed, notarized `.dmg` or `.zip`. | We manage the artifact host, release integrity, and update path. |
| Both routes | Offer separately labeled buttons. | Verify the correct release artifact and policy for each channel. |

A full marketing site is optional for App Store distribution. Public support and privacy-policy URLs must be ready **before submission**. This is later release work, not a prerequisite to building the menu-bar UI. The $9 hosted checkout and emailed-key activation design applies to the direct-sale flow. App Store payment and licensing requirements are assessed when that channel is selected.

Implementation order: native app foundation and features first, then the shared brand website in Phase 10, followed by the chosen release route. No domain purchase, website implementation, or App Store submission is authorized by this note update.

### Release and operations requirements

- Public distribution uses our own Developer ID signing, hardened runtime, notarization, release artifact checks, and a signed update feed.
- Notarization, Google approval, and App Store review are separate processes. This plan begins with direct distribution.
- The actual downloaded build must pass clean-install and restore-purchase tests. A development build alone is insufficient.
- The website's claims, screenshots, supported accounts, and price must match the artifact.
- Logs and alerts omit tokens, attendee addresses, event titles, raw provider bodies, and meeting URLs by default.
- Provider disconnection, current-Mac deactivation, local deletion, and Dodo financial-record retention are distinct workflows. There is no Morrow account to delete.
- Key recovery, Dodo merchant support, local migration recovery, and secure signing-material backups are part of release reliability. No cloud-purchase reconciliation job is required.
- Use minimal, consented funnel events. A meeting URL opened is an action count, not attendance data.
- Website SEO uses real search intent, original helpful pages, relevant editorial links, and measured product actions. There is no ad budget or paid backlink scheme.
- No directory submission, social post, live charge, or scheduled automation has been performed by this export.

### App Review and differentiation guidance

Updated: 23 November 2026. These requirements inform the build. The positioning and comparisons below are a discussion proposal, not new approved features or evidence of App Store acceptance. The approved violet menu-bar design and selected feature scope remain unchanged. Website and submission work remain later tasks.

#### Review principles to retain

An established category can support another product with its own useful experience. A new name, palette, or codebase alone does not demonstrate that distinction. Open-source permission and store approval are separate. Neither a rewrite nor notarization guarantees approval or ownership rights. Apple publishes no percentage-difference or feature-count test. [Apple's copycat guidance](https://developer.apple.com/help/app-review/guideline-reference/4-1-prevent-copycat-rejection/).

| Rule | Concern to address |
| --- | --- |
| 4.1 | Copied experience, minor reskins, impersonation, or confusing branding. |
| 4.3(a) | Multiple bundle IDs for essentially the same app. |
| 4.3(b) | Indistinguishable submissions in established categories. |
| 4.2 | Inadequate utility or a repackaged website. |
| 5.2 | Missing rights for code, assets, branding, or other content. |

Apply these as independent checks. Preserve required license notices, use our own identity and assets, and show the actual product accurately. [App Review Guidelines](https://developer.apple.com/app-store/review/guidelines/).

#### Distribution is a separate decision

The Mac App Store uses App Review. A direct Mac release uses Developer ID signing and notarization. Notarization is a security check, not an App Review decision. [Apple notarization](https://developer.apple.com/documentation/security/notarizing-macos-software-before-distribution/).

The Dodo-hosted checkout, license-key activation, and signed-updater design describes direct distribution. Do not assume it is a store-compatible build. Before choosing the Mac App Store, assess the channel's sandbox, purchase-validation, and update requirements, including guideline 2.4.5. This is a later release check, not authorization to change the app's current auth or payment design. [Mac App Store requirements](https://developer.apple.com/app-store/review/guidelines/#hardware-compatibility).

#### What the alternatives already do

The source audit records pinned revisions. This discussion also checked the publishers' current repository or product pages on 19 November 2026. Documentation claims are not runtime proof, and an older source finding is not a claim about every later release.

| Reference | Existing strength | Consequence for our positioning |
| --- | --- | --- |
| [MeetPaw](https://github.com/meetnazreen/meetpaw) | Instant hosting across Meet, Zoom, and Teams, multiple accounts, scheduling, and joining. Its documented setup asks users to supply OAuth credentials. | A Create button and multiple providers are not new. A consumer-ready installation and managed provider setup are concrete benefits to demonstrate against that documented setup. |
| [MeetingBar](https://github.com/leits/MeetingBar) | Joining, reminders, routing, bookmarks, and broad existing-link recognition. It is free and open source. | Basic joining and saved-room bookmarks do not justify a unique-feature claim. |
| [Calendr](https://github.com/pakerwreah/Calendr) | Calendar interaction and local natural-language event entry. | Quick-add is useful, but already exists elsewhere. |
| [Itsycal](https://github.com/sfsam/Itsycal) | A compact calendar with event creation and deletion. | A native month grid or small footprint is not enough to distinguish our product. |
| [Punctual](https://github.com/Chykalophia/Punctual) | Combined EventKit and Google sources, search, native edits, reminders, saved rooms, and appearance choices. | Simultaneous sources, editing, search, and a polished popover cannot be advertised as our invention. |
| [Dato](https://sindresorhus.com/dato) | Calendar, world clocks, prominent meeting reminders, and a one-time purchase. | Premium visual polish and one-time pricing already have competition. |

We have not established a market-exclusive feature or a durable competitive advantage. The strongest current hypothesis is a better complete workflow for people juggling calendar identities and meeting hosts. Users need to experience that improvement before we claim it.

#### Proposed product position

**A compact meeting workspace for people juggling work and personal calendars: see what is next, choose the right account, join or create a call, and reuse meeting links from the menu bar.**

The audience describes a workflow, not a new industry niche. The design stays the approved Meetings, Calendar, and Saved links experience. The $9 one-time price supports the offer but is not proof of demand or an originality standard.

#### Benefits to deliver within the approved scope

##### 1. Consumer-ready setup

The user installs a signed release, enters a Dodo-issued key under the approved paid or trial policy, and connects supported providers through normal consent. There is no app signup. They do not create a Cloud project, import OAuth JSON, or edit configuration files to use our supported integrations.

EventKit and provider permissions remain distinct. The license purchase email can differ from the calendar account. Permission requests explain the feature they enable, and optional providers remain optional. Workspace or provider restrictions still need honest recovery states.

This is a concrete convenience advantage against MeetPaw's documented credential setup. Other competitors can already ship provider clients, so it is not an industry-first claim.

##### 2. Account clarity across actions

Joining, instant creation, scheduling, and edits show the account context relevant to that action. A scheduled event identifies the destination calendar. A new room identifies its host. A merged event retains the writable source identity.

For joining, show the source and configured browser or app route. A preferred browser profile helps where supported. It does not guarantee the provider's signed-in identity or admission to the call.

##### 3. One coherent daily workflow

Meetings answers what to join now. Calendar answers when something happens and what can be scheduled. Saved links answers which room to reuse. Existing design transitions carry the selected context and preserve drafts.

A user can create a call, copy it, save it as a named room, and later open the saved room. Saving a room does not silently create a recurring calendar event. The improvement is the complete interaction, not the existence of bookmarks.

##### 4. Scheduling with visible outcomes

Fetch the requested date range before displaying conflicts. Report incomplete data. Show time zones for the event date, the target calendar, the host account, and supported recurrence scope before a write.

After a write, distinguish event saved, conference pending, and invitation request accepted. A timeout retains the operation identity. Recover the missing part against the same event rather than creating another event.

These are observable product behaviors. Reliability also exists in competitors. We must implement and demonstrate our version rather than market static source findings as widespread competitor failures.

##### 5. A consistent native experience

Preserve the approved violet design, readable hierarchy, three main tabs, next-meeting card, and saved-link cards. Keep longer forms in companion windows. Choose a clear primary action in each state, preserve drafts, and make keyboard and permission recovery work.

Color and rounded cards are visual details. The product distinction comes from the original composition, task flow, and behavior users experience across those screens.

#### Shared features and claims we should avoid

- Native implementation, calendar access, reminders, search, bookmarks, and light or dark appearance are useful expectations, not standalone originality claims.
- Local storage and Keychain use matter, but other references already emphasize privacy. Disclose Dodo billing and activation requests and provider data flows accurately. No Morrow cloud profile service is used.
- There is no Morrow signup. License activation is still a step to make understandable. Removing app login does not remove provider accounts or Dodo's billing and licensing services. Avoid a misleading claim that no data ever leaves the Mac.
- $9 one-time pricing is the approved standard price. Trial, devices, offline duration, and update rights remain separate decisions.
- Avoid unproved promises such as fastest, most private, never duplicates, always uses the right Google identity, or guaranteed App Store approval.
- Do not add AI, transcription, or unrelated panels solely to create a longer feature list.
- Competitor names belong in accurate internal comparison and review evidence where appropriate, not confusing app branding or misleading store metadata.

#### Demonstrations to collect while building

These are our proposed product checks, not an Apple-mandated number of improvements.

| Demonstration | Expected observable result | Existing screens or phase |
| --- | --- | --- |
| Fresh install and connection | A permitted test user reaches a real agenda without creating provider developer credentials. | Onboarding, accounts, reconnect; phases 2, 3, and 6. |
| Independent license and provider identity | A key bought with one email works with a different work calendar, with no app-account signup. | License entry, accounts, instant, schedule; phases 3, 5, and 6. |
| Create and reuse a room | Create once, copy separately, save a named room, restart, and reopen it from Saved links. | instant, generating, created, rooms, room-editor; phases 2, 4, and 6. |
| Future-date scheduling | Fetch the selected calendars for that date, show a conflict or incomplete result, and confirm the actual calendar and host. | schedule, conflict, timezones, review; phase 8. |
| Partial write recovery | Preserve the saved event and draft when conference creation or network confirmation fails. Recover without another logical event. | partial, write-error, saved-details; phases 6 and 8. |
| Shared-source and privacy behavior | Preserve distinct events, reconcile verified duplicates, and hide titles consistently in alerts. | today, calendar-settings, private-alert; phases 2, 6, and 9. |

#### How to evaluate whether the position is working

Ask target users to perform those workflows using the real build. Record where they hesitate, choose the wrong account, abandon setup, or need a developer's help. Ask what they would choose this app for over their current tool. Preserve unfavorable answers as well as favorable ones.

If measuring task completion, define the task and environment and report the measured result. Do not invent click counts or time savings from a wireframe. A purchase or willingness-to-pay observation is business evidence; it is not App Review approval.

The build should produce our own screenshots, a short working demonstration, accurate review notes, and a license and asset register. Reassess the comparisons before publishing them. No new feature is approved by this discussion, and no website or App Store work moves ahead of the native app.

## 17. Handoff instructions for implementation

```text
Use Morrow-Complete-Spec.md and the next incomplete phase specification.
Build the approved native menu-bar app, not a notch interface.
Keep all 64 approved screens, provider connections, and the violet design.
Use Dodo-managed license keys and $9 one-time hosted checkout.
No cloud app database, customer signup, app login, or custom license backend.
Keep SQLite local data, provider tokens and license state in Keychain,
and preferences in UserDefaults.
Bind activation to the correct business and product. Validate the stored
key with its activation instance. Never embed a merchant API key.
Implement current-Mac deactivation, offline policy, and support recovery.
Do not add a custom device portal or server-signed license receipt.
Keep provider OAuth and production approval separate from licensing.
Build one phase at a time and record actual acceptance evidence.
Keep domain, website, SEO, and App Store work for the later launch stage.
Retain source notices and original user-value demonstrations.
Do not change the design or reintroduce an account architecture implicitly.
```

The handoff records the source revision, tested artifact, current phase, actual acceptance results, open defects, environment and public product IDs, provider review status, and next action. Never include secret values, raw keys, personal calendar data, or privileged merchant credentials.

## 18. Sources and package contents

- [Approved feature and source analysis](references/Research-Archive.md)
- [Approved screen inventory](references/screen-map.json)
- [MeetPaw](https://github.com/meetnazreen/meetpaw)
- [MeetingBar](https://github.com/leits/MeetingBar)
- [Calendr](https://github.com/pakerwreah/Calendr)
- [Itsycal](https://github.com/sfsam/Itsycal)
- [Punctual](https://github.com/Chykalophia/Punctual)
- [Google desktop OAuth](https://developers.google.com/identity/protocols/oauth2/native-app)
- [Calendar scope definitions](https://developers.google.com/workspace/calendar/api/auth)
- [Meet spaces.create](https://developers.google.com/workspace/meet/api/reference/rest/v2/spaces/create)
- [Google brand verification](https://developers.google.com/identity/protocols/oauth2/production-readiness/brand-verification)
- [Google sensitive-scope verification](https://developers.google.com/identity/protocols/oauth2/production-readiness/sensitive-scope-verification)
- [Microsoft online-meeting creation](https://learn.microsoft.com/en-us/graph/api/application-post-onlinemeetings?view=graph-rest-1.0)
- [Dodo account MCP](https://mcp.dodopayments.com/)
- [Dodo CLI](https://github.com/dodopayments/dodopayments-cli)
- [Google Cloud CLI MCP](https://docs.cloud.google.com/sdk/use-gcloud-mcp)
- [Google Workspace CLI](https://github.com/googleworkspace/cli)
- [Vercel MCP](https://vercel.com/docs/agent-resources/vercel-mcp)
- [Codex MCP configuration](https://developers.openai.com/codex/mcp)
- [Apple notarization](https://developer.apple.com/documentation/security/notarizing-macos-software-before-distribution/)
- [Apple copycat and impersonation guidance](https://developer.apple.com/help/app-review/guideline-reference/4-1-prevent-copycat-rejection/)
- [Apple App Review Guidelines](https://developer.apple.com/app-store/review/guidelines/)
- [Apple distribution routes](https://developer.apple.com/macos/distribution/)
- [App Store support and marketing URLs](https://developer.apple.com/help/app-store-connect/reference/app-information/platform-version-information/)
- [App Store privacy-policy URL](https://developer.apple.com/help/app-store-connect/reference/app-information/app-privacy/)
- [Sparkle](https://sparkle-project.org/documentation/)
- [ScrollLaunch AI-readable-site prompt](https://www.scrolllaunch.com/prompts/ai-readable-site.md)
- [ScrollLaunch citation-data prompt](https://www.scrolllaunch.com/prompts/ai-citation-data-pages.md)
- [Google SEO guide](https://developers.google.com/search/docs/fundamentals/seo-starter-guide)
- [GumCLI Search Console](https://gumcli.dev/search-console)
- [Dodo License Key entitlements and public licensing endpoints](https://docs.dodopayments.com/features/license-keys)
- [Dodo static payment links](https://github.com/dodopayments/skills/blob/main/dodo-payments/checkout-integration/SKILL.md)
- [Dodo license activation response schema](https://github.com/dodopayments/dodopayments-typescript/blob/main/src/resources/licenses.ts)
- [Zoom public-client PKCE](https://developers.zoom.us/docs/integrations/PKCE/)

Supporting files:

- [Source research archive](references/Research-Archive.md), preserving the full original comparison and findings.
- [Service setup and SEO guide](Service-Access-and-SEO.md), with Google approval and MCP/CLI instructions.
- [App Review and differentiation discussion](App-Review-and-Differentiation.md), with the rules, competitor overlap, proposed positioning, and evidence to collect.
- [Approved interactive prototype](design/Approved-Menu-Bar-Prototype.html), using fictional data.
- [Approved prototype source fragment](design/Approved-Menu-Bar-Fragment.html), copied without modifying the original.
- [Original design archive](design/Original-Wireframes-Archive.html), superseded visually.
- [Screen metadata](references/screen-map.json), containing all 64 original entries.
- [Structured plan](references/plan.json), including phase specs and the current Dodo license-key architecture.
- [Design revision evidence](references/design-revision.json), describing the approved revision.
- [Export validation](verification.json), reporting screen coverage, local links, and source hashes.

This is an export of the reviewed plan and conversation decisions. No app implementation, deployment, database migration, or account configuration is implied by the presence of specifications or command examples.
