# App Review and differentiation for Morrow

Updated: 23 November 2026. These requirements inform the build. The positioning and comparisons below are a discussion proposal, not new approved features or evidence of App Store acceptance. The approved violet menu-bar design and selected feature scope remain unchanged. Website and submission work remain later tasks.

## Review principles to retain

An established category can support another product with its own useful experience. A new name, palette, or codebase alone does not demonstrate that distinction. Open-source permission and store approval are separate. Neither a rewrite nor notarization guarantees approval or ownership rights. Apple publishes no percentage-difference or feature-count test. [Apple's copycat guidance](https://developer.apple.com/help/app-review/guideline-reference/4-1-prevent-copycat-rejection/).

| Rule | Concern to address |
| --- | --- |
| 4.1 | Copied experience, minor reskins, impersonation, or confusing branding. |
| 4.3(a) | Multiple bundle IDs for essentially the same app. |
| 4.3(b) | Indistinguishable submissions in established categories. |
| 4.2 | Inadequate utility or a repackaged website. |
| 5.2 | Missing rights for code, assets, branding, or other content. |

Apply these as independent checks. Preserve required license notices, use our own identity and assets, and show the actual product accurately. [App Review Guidelines](https://developer.apple.com/app-store/review/guidelines/).

## Distribution is a separate decision

The Mac App Store uses App Review. A direct Mac release uses Developer ID signing and notarization. Notarization is a security check, not an App Review decision. [Apple notarization](https://developer.apple.com/documentation/security/notarizing-macos-software-before-distribution/).

The Dodo-hosted checkout, license-key activation, and signed-updater design describes direct distribution. Do not assume it is a store-compatible build. Before choosing the Mac App Store, assess the channel's sandbox, purchase-validation, and update requirements, including guideline 2.4.5. This is a later release check, not authorization to change the app's current auth or payment design. [Mac App Store requirements](https://developer.apple.com/app-store/review/guidelines/#hardware-compatibility).

## What the alternatives already do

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

## Proposed product position

**A compact meeting workspace for people juggling work and personal calendars: see what is next, choose the right account, join or create a call, and reuse meeting links from the menu bar.**

The audience describes a workflow, not a new industry niche. The design stays the approved Meetings, Calendar, and Saved links experience. The $9 one-time price supports the offer but is not proof of demand or an originality standard.

## Benefits to deliver within the approved scope

### 1. Consumer-ready setup

The user installs a signed release, enters a Dodo-issued key under the approved paid or trial policy, and connects supported providers through normal consent. There is no app signup. They do not create a Cloud project, import OAuth JSON, or edit configuration files to use our supported integrations.

EventKit and provider permissions remain distinct. The license purchase email can differ from the calendar account. Permission requests explain the feature they enable, and optional providers remain optional. Workspace or provider restrictions still need honest recovery states.

This is a concrete convenience advantage against MeetPaw's documented credential setup. Other competitors can already ship provider clients, so it is not an industry-first claim.

### 2. Account clarity across actions

Joining, instant creation, scheduling, and edits show the account context relevant to that action. A scheduled event identifies the destination calendar. A new room identifies its host. A merged event retains the writable source identity.

For joining, show the source and configured browser or app route. A preferred browser profile helps where supported. It does not guarantee the provider's signed-in identity or admission to the call.

### 3. One coherent daily workflow

Meetings answers what to join now. Calendar answers when something happens and what can be scheduled. Saved links answers which room to reuse. Existing design transitions carry the selected context and preserve drafts.

A user can create a call, copy it, save it as a named room, and later open the saved room. Saving a room does not silently create a recurring calendar event. The improvement is the complete interaction, not the existence of bookmarks.

### 4. Scheduling with visible outcomes

Fetch the requested date range before displaying conflicts. Report incomplete data. Show time zones for the event date, the target calendar, the host account, and supported recurrence scope before a write.

After a write, distinguish event saved, conference pending, and invitation request accepted. A timeout retains the operation identity. Recover the missing part against the same event rather than creating another event.

These are observable product behaviors. Reliability also exists in competitors. We must implement and demonstrate our version rather than market static source findings as widespread competitor failures.

### 5. A consistent native experience

Preserve the approved violet design, readable hierarchy, three main tabs, next-meeting card, and saved-link cards. Keep longer forms in companion windows. Choose a clear primary action in each state, preserve drafts, and make keyboard and permission recovery work.

Color and rounded cards are visual details. The product distinction comes from the original composition, task flow, and behavior users experience across those screens.

## Shared features and claims we should avoid

- Native implementation, calendar access, reminders, search, bookmarks, and light or dark appearance are useful expectations, not standalone originality claims.
- Local storage and Keychain use matter, but other references already emphasize privacy. Disclose Dodo billing and activation requests and provider data flows accurately. No Morrow cloud profile service is used.
- There is no Morrow signup. License activation is still a step to make understandable. Removing app login does not remove provider accounts or Dodo's billing and licensing services. Avoid a misleading claim that no data ever leaves the Mac.
- $9 one-time pricing is the approved standard price. Trial, devices, offline duration, and update rights remain separate decisions.
- Avoid unproved promises such as fastest, most private, never duplicates, always uses the right Google identity, or guaranteed App Store approval.
- Do not add AI, transcription, or unrelated panels solely to create a longer feature list.
- Competitor names belong in accurate internal comparison and review evidence where appropriate, not confusing app branding or misleading store metadata.

## Demonstrations to collect while building

These are our proposed product checks, not an Apple-mandated number of improvements.

| Demonstration | Expected observable result | Existing screens or phase |
| --- | --- | --- |
| Fresh install and connection | A permitted test user reaches a real agenda without creating provider developer credentials. | Onboarding, accounts, reconnect; phases 2, 3, and 6. |
| Independent license and provider identity | A key bought with one email works with a different work calendar, with no app-account signup. | License entry, accounts, instant, schedule; phases 3, 5, and 6. |
| Create and reuse a room | Create once, copy separately, save a named room, restart, and reopen it from Saved links. | instant, generating, created, rooms, room-editor; phases 2, 4, and 6. |
| Future-date scheduling | Fetch the selected calendars for that date, show a conflict or incomplete result, and confirm the actual calendar and host. | schedule, conflict, timezones, review; phase 8. |
| Partial write recovery | Preserve the saved event and draft when conference creation or network confirmation fails. Recover without another logical event. | partial, write-error, saved-details; phases 6 and 8. |
| Shared-source and privacy behavior | Preserve distinct events, reconcile verified duplicates, and hide titles consistently in alerts. | today, calendar-settings, private-alert; phases 2, 6, and 9. |

## How to evaluate whether the position is working

Ask target users to perform those workflows using the real build. Record where they hesitate, choose the wrong account, abandon setup, or need a developer's help. Ask what they would choose this app for over their current tool. Preserve unfavorable answers as well as favorable ones.

If measuring task completion, define the task and environment and report the measured result. Do not invent click counts or time savings from a wireframe. A purchase or willingness-to-pay observation is business evidence; it is not App Review approval.

The build should produce our own screenshots, a short working demonstration, accurate review notes, and a license and asset register. Reassess the comparisons before publishing them. No new feature is approved by this discussion, and no website or App Store work moves ahead of the native app.

