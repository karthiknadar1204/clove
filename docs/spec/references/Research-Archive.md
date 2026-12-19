# Research archive and original design rationale

> Historical source report. The violet redesign, Dodo license-key decision, and 13-phase sequence in the [master specification](../Morrow-Complete-Spec.md) supersede the earlier palette and rollout suggestions here. Source findings and review limits remain useful. This is a historical source report, not a current licensing architecture.

# A meeting app that creates calls as well as it helps you join them.

Combine MeetPaw's provider creation with MeetingBar's joining and recovery, then use Calendr and Itsycal for a compact calendar experience.

Morrow is the working name used in the wireframes. The name, domain, and trademark have not been checked. This document distinguishes existing source behavior from our proposed product.

This is a source audit and design package. No Mac app was built or launched. No personal calendars, OAuth grants, meeting links, or user accounts were accessed. The clickable wireframes use fictional data and make no network requests.

## 1. Which references matter

The closest open-source references have different strengths. Combining them means choosing a coherent workflow, rather than copying every setting into one menu.

| Reference | Useful contribution | Review depth | Pinned source and license |
| --- | --- | --- | --- |
| [MeetPaw](https://github.com/meetnazreen/meetpaw) | Instant Google Meet, Zoom, and Teams creation; multi-account hosting; basic scheduling. | All 22 application Swift files, setup, privacy, build, and release paths. | `3ad513107c24bd43f97191fbaa931cbbad694f04`<br>[MIT](https://github.com/meetnazreen/meetpaw/blob/3ad513107c24bd43f97191fbaa931cbbad694f04/LICENSE) |
| [MeetingBar](https://github.com/leits/MeetingBar) | Join destinations, filters, reminders, bookmarks, calendar-source health, and recovery. | Main calendar, joining, notification, onboarding, and settings modules. | `c8deee4907933883ba2bd08f5f425844d5611efd`<br>[Apache-2.0](https://github.com/leits/MeetingBar/blob/c8deee4907933883ba2bd08f5f425844d5611efd/LICENSE) |
| [Calendr](https://github.com/pakerwreah/Calendr) | Calendar and agenda, local natural-language new-event entry, Reminders, and full-screen alerts. | Calendar store, parser/editor, event actions, reminders, preferences, and alert flows. | `aaabf76d8161d979918ee535432ee0c4b3d17808`<br>[MIT](https://github.com/pakerwreah/Calendr/blob/aaabf76d8161d979918ee535432ee0c4b3d17808/LICENSE) |
| [Itsycal](https://github.com/sfsam/Itsycal) | Small month calendar, event creation with recurrence and alarms, careful call-link recognition. | Event store/cache, calendar navigation, creation, deletion, reminder completion, and preferences. | `287576c50d81574b465039119acad3fca2a5d9da`<br>[MIT](https://github.com/sfsam/Itsycal/blob/287576c50d81574b465039119acad3fca2a5d9da/LICENSE.txt) |
| [Punctual](https://github.com/Chykalophia/Punctual) | MeetingBar-derived competitor with merged sources, command search, native EventKit editing, and camera/mic preflight. | Targeted source audit of these four documented capabilities. | `3c3b6d50150b236d806596f192658c601743d107`<br>[Apache-2.0](https://github.com/Chykalophia/Punctual/blob/3c3b6d50150b236d806596f192658c601743d107/LICENSE), with upstream NOTICE. |
| [Dato](https://sindresorhus.com/dato) | Commercial reference for world clocks, time comparison, and prominent meeting reminders. | Official product documentation only. No source code audit. | Commercial product. No reusable source assumed. |

Other relevant public repos are [Join!](https://github.com/Poliuk/join) for prominent reminders and snooze, [Galopen](https://github.com/piro0919/galopen) for automatic URL opening, and [Slapss](https://github.com/theshiver/slapss-app) for full-screen reminders. These were screened through their repository documentation, not audited to the same depth. Their existence reinforces that countdowns and Join buttons alone are common capabilities.

The review describes these commits. It does not establish parity with downloaded binaries, App Store releases, or future commits. Source claims are implementation observations; product-site claims remain documentation claims.

## 2. Where the four main references overlap and differ

“Create a meeting” can mean generating a conference URL, saving a calendar event, or opening a website. The table keeps those outcomes separate.

| Capability | MeetPaw | MeetingBar | Calendr | Itsycal |
| --- | --- | --- | --- | --- |
| Main interaction | Primary click creates; secondary click opens drawer. | Agenda/menu; right click joins next. | Month calendar and agenda. | Compact month calendar and agenda. |
| Calendar source | Direct Google, Microsoft, and Zoom. | EventKit OR direct Google. | EventKit calendars on this Mac. | EventKit calendars on this Mac. |
| Multiple accounts | Up to five per provider. | Multiple system accounts through EventKit; one direct Google auth state. | System-configured accounts. | System-configured accounts. |
| Calendar coverage | Google primary; Microsoft default; Zoom hosted meetings. | Selected calendars from active source. | Selected EventKit calendars. | Selected EventKit calendars. |
| Instant conference API | Meet, Zoom, and Teams. | Opens provider creation websites. | No direct conference creation found. | No direct conference creation found. |
| New calendar event | Provider-backed scheduling with guests. | Opens external provider editor. | Native new-event form. | Native new-event form. |
| Existing event edit | Offered broadly, but update dispatch is Google-only. | External calendar app/provider. | External calendar app. | No internal existing-event editor found. |
| Recurrence creation | Not exposed in form. | External editor. | Not in audited creation contract. | Daily, weekly, biweekly, monthly, yearly; optional end date. |
| Call detection | Provider conference fields; limited fallback. | Structured fields, URL, location, notes, HTML, custom patterns. | Substring recognition and ordinary-link fallback. | Host/path matching and Safe Links unwrapping. |
| Opening destination | System URL opener. | Service-specific browser/native/PWA strategies. | Browser preference and native Zoom/Teams conversion. | Supported native conversion and browser fallback. |
| Reminders | Fixed 15-minute system reminder. | Start/end, snooze, full-screen, optional automatic opening. | Menu-bar attention/sound and opt-in full-screen. | Calendar-event alarms; imminent menu indicator. |
| Saved rooms | Latest created link in memory. | Named bookmarks, reorder, duplicate URL checks. | No equivalent room manager found. | No equivalent room manager found. |
| Search | No dedicated search UI. | Rich menu navigation; no audited unified command search. | Search fetched events, including notes and people. | Date picker and calendar navigation. |
| Natural-language entry | No. | No. | Local English/Czech parser for new events. | No. |
| Apple Reminders | No. | No integration in audited modules. | Create, complete, and reschedule. | Read and complete, with undo; no creation form found. |
| Timezones | Basic scheduling date/time. | Calendar event times. | Event timezone; custom menu format supports multiple zones. | System timezone and date formatting. |
| Offline and failures | Failed-account rows disappear on refresh error. | Preserves last good snapshot with source health. | Local EventKit cache; system owns provider sync. | Local EventKit range cache and refresh. |
| Keyboard | Fixed provider shortcuts. | Configurable menu/join/create/clipboard/privacy actions. | Configurable global actions and local date navigation. | Global popup shortcut and extensive local navigation. |

Evidence for the comparison is in [MeetPaw's action and account model](https://github.com/meetnazreen/meetpaw/blob/3ad513107c24bd43f97191fbaa931cbbad694f04/Sources/MeetPaw/AppModel.swift), [MeetingBar's website creation shortcuts](https://github.com/leits/MeetingBar/blob/c8deee4907933883ba2bd08f5f425844d5611efd/MeetingBar/Meetings/MeetingServices.swift), [Calendr's new-event editor](https://github.com/pakerwreah/Calendr/blob/aaabf76d8161d979918ee535432ee0c4b3d17808/Calendr/Editors/EventEditorViewModel.swift), and [Itsycal's creation form](https://github.com/sfsam/Itsycal/blob/287576c50d81574b465039119acad3fca2a5d9da/Itsycal/EventViewController.m).

## 3. Important implementation details

### MeetPaw is a useful creation reference, with limits to correct

Google instant creation first requests a standalone Meet space. If that request fails, it falls back to a one-hour calendar event. Zoom uses an instant hosted meeting. Microsoft uses a standalone online meeting. The returned URL is copied, and the user can then open it. A successful instant link is not necessarily a scheduled event.

Its Google agenda requests the primary calendar for the next 24 hours, with a maximum of 20 events. Zoom requests up to 30 hosted meetings, while Microsoft reads the default calendar view, also bounded. Pagination and secondary-calendar selection are absent in these paths. An invited Zoom meeting can still appear in a Google calendar, but the Zoom hosted-meetings endpoint is not a complete calendar.

Scheduling accepts a title, date/time, one of four durations, host account, and guest emails. Google can omit video. Zoom and Teams creation includes video. It lacks recurrence, a dedicated timezone picker, custom duration, and a full location/notes editor. Conflicts are checked against already-loaded events, so a short cached window cannot prove availability on another date.

The most important defect is existing-event edit dispatch. Rows expose Edit for Zoom and Teams, but `updateMeeting` calls the Google update implementation. The new app must enable writes only when its selected adapter supports them. Native editing also needs organizer/calendar rights, not merely a visible event.

MeetPaw keeps account metadata in preferences and tokens in Keychain. It has OAuth state and PKCE handling, fixed provider hotkeys, launch-at-login, swipe deletion, and a fixed reminder lead time. Missing provider credentials lead to local configuration files. A consumer release needs our own provider setup and a normal connection flow.

Sources: [Google reads and writes](https://github.com/meetnazreen/meetpaw/blob/3ad513107c24bd43f97191fbaa931cbbad694f04/Sources/MeetPaw/GoogleAPI.swift#L8), [Zoom/Microsoft requests](https://github.com/meetnazreen/meetpaw/blob/3ad513107c24bd43f97191fbaa931cbbad694f04/Sources/MeetPaw/ProviderAPI.swift#L8), [conflicts and mutation dispatch](https://github.com/meetnazreen/meetpaw/blob/3ad513107c24bd43f97191fbaa931cbbad694f04/Sources/MeetPaw/AppModel.swift#L256), [reminders](https://github.com/meetnazreen/meetpaw/blob/3ad513107c24bd43f97191fbaa931cbbad694f04/Sources/MeetPaw/Notifier.swift#L11), and [OAuth](https://github.com/meetnazreen/meetpaw/blob/3ad513107c24bd43f97191fbaa931cbbad694f04/Sources/MeetPaw/OAuthClient.swift#L63).

### MeetingBar has the deeper joining and reliability model

MeetingBar separates events visible in the agenda from events eligible to become the next meeting. All-day events, declined/canceled occurrences, dismissed items, and linkless events can follow different rules. That distinction keeps an ordinary reminder from taking over the menu-bar countdown.

Its link detector preserves primary and alternative destinations. The opener chooses an explicit override, then a service preference, then the default. Service support mostly means recognizing and opening existing meeting URLs. It does not imply API creation for every service.

The direct Google adapter is read-only and separate from EventKit. Switching providers uses generation tracking so late results cannot overwrite the new source. Failed refreshes keep the last good snapshot. Authentication failures request a user-initiated reconnect rather than opening login during background sync.

Start and end reminders, snooze, full-screen reminders, auto-open, and AppleScript hooks are implemented separately. Automatic opening is off by default. One source-level privacy gap remains: title hiding applies to system notifications, while the audited full-screen view renders the event title directly. Our title setting must cover every alert type.

Sources: [CalendarSync](https://github.com/leits/MeetingBar/blob/c8deee4907933883ba2bd08f5f425844d5611efd/MeetingBar/Calendar/CalendarSync.swift), [event selection](https://github.com/leits/MeetingBar/blob/c8deee4907933883ba2bd08f5f425844d5611efd/MeetingBar/Calendar/EventSelection.swift), [link detector](https://github.com/leits/MeetingBar/blob/c8deee4907933883ba2bd08f5f425844d5611efd/MeetingBar/Meetings/MeetingLinkDetector.swift), [opener](https://github.com/leits/MeetingBar/blob/c8deee4907933883ba2bd08f5f425844d5611efd/MeetingBar/Meetings/MeetingOpener.swift), and [full-screen view](https://github.com/leits/MeetingBar/blob/c8deee4907933883ba2bd08f5f425844d5611efd/MeetingBar/UI/Views/FullscreenNotification.swift).

### Calendr and Itsycal make the calendar useful without cloud accounts

Both read EventKit calendars already configured in macOS. They do not implement independent Google/Microsoft OAuth in the audited calendar stores. EventKit caching can preserve offline data, but the system provider owns remote synchronization.

Calendr adds search across loaded data, a new-event parser, reminder creation/rescheduling, pinning, and configurable alerts. Existing event editing opens the external calendar app. Its custom clock format can show multiple zones, but that is not a dedicated city-clock planner. Its local notification service is for app updates, not a separate meeting-banner subsystem.

Itsycal has a more complete recurrence and alarm creation form. It offers occurrence or future-occurrence deletion, local keyboard navigation, reminder completion with undo, and host/path-aware meeting URL parsing. It does not supply an internal editor for existing events or a reminder-creation form.

Calendr's RSVP mutation uses a private KVC setter, and some reminder tags/flags/URLs use private ReminderKit internals. Our design uses public EventKit or provider APIs. Unsupported RSVP or reminder fields open the source app instead of copying those internals.

Sources: [Calendr store and private API paths](https://github.com/pakerwreah/Calendr/blob/aaabf76d8161d979918ee535432ee0c4b3d17808/Calendr/Providers/CalendarServiceProvider.swift), [local parser](https://github.com/pakerwreah/Calendr/blob/aaabf76d8161d979918ee535432ee0c4b3d17808/Calendr/Editors/EventTitleParser/EventTitleParser.swift), [external editing](https://github.com/pakerwreah/Calendr/blob/aaabf76d8161d979918ee535432ee0c4b3d17808/Calendr/Providers/CalendarAppProvider.swift), and [Itsycal store and URL handling](https://github.com/sfsam/Itsycal/blob/287576c50d81574b465039119acad3fca2a5d9da/Itsycal/EventCenter.m).

### Punctual already combines several of these ideas

The additional source check matters. Punctual connects EventKit and direct Google simultaneously, searches loaded events through a command bar, performs native EventKit writes, and has a real live camera preview and audio-level meter. Merging calendar sources and adding search are already implemented elsewhere.

Its repository gathers calendars per connected source and keeps per-source selection. Deduplication prefers the richer Google copy. It matches shared external IDs, but also normalized title, start minute, and all-day status. That looser rule can collapse distinct meetings with the same title and minute. Our design preserves provenance and avoids treating title/time similarity as proof.

Command search ranks quick actions and loaded events using title, notes, location, and people. Native creation/update/deletion goes through an EventKit writer. Its direct Google grant remains read-only. The editor does not compose guests, generate conference URLs, or author recurrence rules.

A source-level risk appears in merged editing. The dropdown checks whether EventKit is an active provider, while deduplication can select a Google-backed event. The writer then looks up an EventKit identifier. Without a verified identifier mapping, a merged Google row is not safely writable merely because EventKit is connected. This is a static inference, not a reproduced runtime failure.

Camera/mic preflight uses AVFoundation, device pickers, an actual video layer, and a live microphone meter. Permissions are requested on use. Closing removes hardware inputs. That preview does not guarantee that the external meeting app uses the same devices. It is a useful optional reference, but outside our selected first design.

Pinned sources: [source repository](https://github.com/Chykalophia/Punctual/blob/3c3b6d50150b236d806596f192658c601743d107/Punctual/Calendar/CalendarRepository.swift), [deduplication](https://github.com/Chykalophia/Punctual/blob/3c3b6d50150b236d806596f192658c601743d107/Punctual/Calendar/EventDeduplication.swift), [command search](https://github.com/Chykalophia/Punctual/blob/3c3b6d50150b236d806596f192658c601743d107/Punctual/UI/CommandBar/CommandBarSearch.swift), [EventKit writes](https://github.com/Chykalophia/Punctual/blob/3c3b6d50150b236d806596f192658c601743d107/Punctual/Calendar/Providers/EventKit/EventKitEventWriter.swift), [edit visibility](https://github.com/Chykalophia/Punctual/blob/3c3b6d50150b236d806596f192658c601743d107/Punctual/UI/StatusBar/DropdownPanelView.swift#L1510), and [camera/mic controller](https://github.com/Chykalophia/Punctual/blob/3c3b6d50150b236d806596f192658c601743d107/Punctual/Meetings/CameraPreviewController.swift).

## 4. The combined product

The proposed app is a native menu-bar meeting companion. Its central promise is to show the next call, open it in the intended destination, and create a new call without breaking concentration. A separate scheduling window handles the longer forms.

This feature combination is a product hypothesis, not evidence that people will pay for it. Free alternatives already cover much of the category. The strongest direction is predictable creation, clear account identity, fewer interruptions, and reliable recovery, with a carefully designed default interface.

| Feature group | Proposed behavior | Origin and scope |
| --- | --- | --- |
| Next meeting | Compact title/countdown, clear Join, service and account label, ongoing-event handling, next event. | MeetingBar. First release. |
| Calendar and agenda | Today first; expandable month; date navigation; all-day section; optional pin; locale-aware date/time. | Calendr/Itsycal. First release. |
| Accounts and calendars | Start with system calendars. Optional direct connections show read/write/host capabilities and health. Explicit calendar selection. | Existing mechanisms combined. Simultaneous-source reconciliation is additional integration work. |
| Call links | Validate host/path, inspect conference fields and notes, preserve alternates, distinguish Join from Open event. | MeetingBar + Itsycal. First release. |
| Routing | Per-account or service destination; installed app fallback; supported browser profiles only; ordinary browser fallback. | MeetingBar plus proposed account rules. Browser login identity is never guaranteed. |
| Instant calls | Choose Meet, Zoom, or Teams and a host. Generate once, copy/open separately, optionally save a room. | MeetPaw. Provider rollout gated by credentials, scopes, and testing. |
| Saved rooms | Name, URL, destination, copy/open, edit, remove, duplicate detection. No implied recurring calendar series. | MeetingBar bookmarks. First release. |
| New events | Title, calendar, date, timezone, custom start/end, all-day, location, notes, guests, video or existing URL. | MeetPaw + Itsycal + proposed complete composer. Add after core joining works. |
| Availability | Check fetched requested-date ranges across selected calendars, show conflicts and alternative slot, allow explicit override. | Proposed correction to cached-window conflict checks. Guest free/busy is outside this design. |
| Edits and cancellation | Provider-specific writes, organizer/writable checks, recurrence scope, confirmation, draft retention, outcome receipts. | Proposed integration. Unsupported actions open provider. |
| Recurrence and time comparison | Supported repeat rules with end date; show named IANA zones at event date. | Itsycal recurrence and Dato product inspiration. Later extension. |
| Search and quick add | Search synced events and rooms with explicit range. Local parsed text opens an editable preview before a write. | Calendr plus proposed combined search. Later extension. |
| Reminders | Configurable start lead time; Join, snooze, dismiss, per-occurrence mute; opt-in full-screen and auto-open. | MeetingBar + Calendr. Start reminders first, escalations later. |
| Privacy and reliability | Keychain, local cache, per-source freshness, consistent hidden titles, redacted diagnostics, reconnect, safe retries. | MeetingBar patterns plus proposed corrections. Required throughout. |
| Apple Reminders | Separate permission; supported list, create, due date, complete/undo, and public-API repeat behavior. | Calendr creation + Itsycal completion. Optional later release. |

Weather, lunar calendars, custom menu-bar progress decorations, camera/mic preview, AppleScript automation, meeting-end alerts, full week windows, and advanced date-format syntax stay outside the first combined design. Recording, transcription, AI bots, public booking pages, and a CRM are separate products. This makes the selected feature set explicit; the app is not intended to reproduce every upstream preference.

## 5. How each workflow behaves

### First launch and account connection

1. Welcome explains the benefit. It does not immediately prompt for every permission.
2. Choose system calendars or a direct provider. System calendars need EventKit access. Hosting a Zoom call needs a Zoom grant even if its invitations appear in an EventKit calendar.
3. Explain calendar access before showing the macOS prompt. Reading calendars requires full event access on current macOS; write-only access is insufficient.
4. If denied, show the exact System Settings path. Allow saved rooms or instant calls without a calendar agenda.
5. For direct OAuth, launch the browser, show waiting/cancel/retry, validate state and redirect, then store the grant in Keychain.
6. Select calendars and show their source. Detect known duplicate imports. Do not merge events merely because title and time match.
7. Show the agenda immediately. Request notification permission only when the user enables reminders.

The production app needs its own OAuth registrations and verified publishing identity where required. Google scopes must match the shipped operations. Zoom connection must match the chosen app type and permissions. Teams standalone creation uses supported work/school accounts and can require organizational consent. Test cancellation, expired grants, missing scopes, revoked access, and admin restrictions independently.

Official references: [EventKit access](https://developer.apple.com/documentation/eventkit/accessing-the-event-store), [Google event creation](https://developers.google.com/workspace/calendar/api/guides/create-events), [Meet spaces](https://developers.google.com/workspace/meet/api/guides/manage-meeting-spaces), [Zoom OAuth](https://developers.zoom.us/docs/integrations/oauth/), and [Microsoft onlineMeeting creation](https://learn.microsoft.com/en-us/graph/api/application-post-onlinemeetings?view=graph-rest-1.0).

### Open the right call

Calendar snapshot → eligible next occurrence → validated conference candidates → chosen destination → URL opening result.

The UI labels the provider and source account before joining. With multiple candidates, the user can choose. A source-calendar URL is an Open event action, not a video-call Join action. An opening success means the operating system accepted the URL; it does not prove attendance, authentication, or waiting-room admission.

Route precedence is an explicit per-action override, then an account rule, then a service preference, then the system browser. A missing native app falls back to a supported browser route. Safari uses its current session. Browser-profile support is limited to integrations we implement and verify.

### Create and share an instant call

1. Choose provider and host account.
2. Show that this action creates a standalone call link without scheduling a calendar event or inviting guests.
3. Start one operation and disable repeated creation while it is pending.
4. Show Link created with Copy, Open, and Save as room.
5. If authorization fails, keep the selected account and reconnect. If the outcome is unknown after a timeout, reconcile before retrying.

A saved room is a local bookmark. A provider can expire or invalidate that URL. The app must not promise that a bookmarked room is permanent.

### Schedule, edit, or cancel an event

1. Choose a writable calendar. Show available video providers and eligible host accounts.
2. Enter event fields. A local natural-language preview may prefill them, but never saves silently.
3. Fetch the requested date range. Check overlaps in the user's selected calendars. If a source failed, label availability incomplete.
4. Show timezone, guests, recurrence, account, and write scope in review.
5. After confirmation, create or update through that source's adapter. Persist the operation/event identity so recovery cannot duplicate the event.
6. Show separate statuses for event save, conference readiness, and invitation-request acceptance.
7. For recurring edits/deletes, offer only supported scopes. An unsupported scope opens the provider editor.
8. Canceling for everyone requires organizer rights and confirmation. Hide locally remains a separate reversible action.

For a single-phase provider response, an event may be saved while a conference URL is pending. Keep the saved event and retry only the missing conference/status operation. Successful invitation submission is not proof of email delivery or guest RSVP.

### Reminders and automatic opening

System reminders, full-screen alerts, and automatic URL opening have separate settings. Automatic opening is off by default and opt-in per calendar. A pre-open countdown provides Cancel. Locked screens suppress intrusive in-process actions. Focus behavior needs real macOS validation; a custom overlay must not claim to inherit OS notification delivery controls automatically.

Refreshing, snoozing, waking, or reconnecting must not duplicate reminders. Use a source-qualified occurrence identity and reconcile modifications. Dismiss affects the reminder. Hide affects local agenda selection. Cancel affects the remote event. These actions have different labels and confirmations.

### Failure and recovery contract

| Condition | Visible response | Retained state |
| --- | --- | --- |
| Calendar permission denied/revoked | Settings path; allow other connected sources. | Preferences, rooms, and drafts. |
| One source offline | Stale timestamp on that source; retry. | Last successful events; other sources stay usable. |
| OAuth grant expired | Reconnect the affected account; no surprise browser login. | Draft and cached events. |
| Insufficient scope/admin restriction | Name the missing capability and an admin request. | Read/join actions that still work. |
| No conference URL | Open event, attach local URL, or choose saved room. | Original calendar event. |
| Several matching links | Choose destination with source/host labels. | All recognized candidates. |
| Save rejected | Provider error and editable draft. | Every entered field. |
| Write outcome unknown | Check status before repeat creation. | Operation key and possible event ID. |
| Event saved, link pending | View event or check link status. | Saved remote event; no duplicate fallback event. |
| Notification permission off | System Settings path; agenda still works. | Reminder preferences. |
| Shortcut registration fails | Record another binding. | Previous working shortcut. |
| Disconnect account | Explain local removal and separate provider revocation. | Remote events remain with provider. |

## 6. The visual and interaction direction

Morrow uses a restrained warm-paper and moss palette, system typography, a small lowercase wordmark, and opaque native-style windows. The default surface is a roughly 430-point popover. Scheduling and settings use a wider window so the main agenda stays compact. These wireframes use our own layout and visual direction.

PaperMossAttention

### Everyday use

The next meeting gets the largest title and one primary Join action. The rest of the day is a short chronological list. Calendar, Search, and Rooms reveal detail on demand. The primary menu-bar click opens the agenda. Creating a call is explicit, which avoids accidental provider writes.

### Progressive detail

Account identity appears where it affects an action. Settings group connections, calendars, destinations, shortcuts, reminders, appearance, privacy, and diagnostics. Rare controls belong there. Permission repair and provider errors use plain explanations beside a concrete recovery action.

Keyboard conventions stay consistent: arrows select dates or items according to focus, Return opens details, Escape closes/dismisses, and configurable global shortcuts handle agenda/join/create. Shortcuts must not intercept typing in text fields. Provide real VoiceOver names, Full Keyboard Access, larger text, sufficient contrast, and reduced motion. Source accessibility labels alone do not prove accessibility.

Location and notes stay collapsed in the scheduling window until needed. The prototype contains selectable flow and screen controls plus previous/next navigation. Main buttons follow the designed paths. Provider selection, calendar month navigation, sample event joins, draft title/date/time/zone, repeat frequency/end date, edit scope, local search, and timezone conversion have local behavior. All data is fictional.

Composer calendar/video choices, advanced guest chips, all-day transformations, arbitrary natural-language grammar, repeat weekdays/end modes, account permissions, custom route validation, settings persistence, destructive actions, diagnostics export, and update checks illustrate the layout or outcome only. They are not working integrations. The quick-add example intentionally parses one prepared sample phrase. The timezone comparison uses the chosen date and a Kolkata input; the production planner must handle arbitrary source zones and DST ambiguity.

## 7. Screen-by-screen specification

Each selected feature has a screen or state below. The interactive screen selector uses the same names. The machine-readable [screen map](screen-map.json) includes purpose, behavior, and origin for every entry.

### First launch · 8 screens

| Screen | Purpose and behavior | Origin |
| --- | --- | --- |
| Welcomewelcome | Introduce the product without asking for every permission at once.<br>Continue to choose a calendar source. Instant-call setup can be completed independently. | Proposed onboarding · MeetPaw + EventKit app patterns |
| Choose a sourcesource | Separate reading a calendar from granting conference-creation access.<br>Apple Calendar uses macOS accounts. Direct Google access is a separate optional connection. | MeetPaw direct providers · MeetingBar source choice · Calendr/Itsycal EventKit |
| Calendar permissionpermission | Explain the macOS permission before displaying the system prompt.<br>Continue simulates approval in this design. Denied leads to a repair screen. | EventKit integration · capability-aware proposed flow |
| Calendar permission deniedpermission-denied | Give a concrete recovery path without trapping the user in onboarding.<br>Show the exact system settings location and let the user continue with saved rooms or instant calls. | Proposed recovery state |
| Connect a providerprovider-picker | Show exactly what each optional account connection enables.<br>Each provider connection uses the browser OAuth flow. Microsoft creation requires a supported work/school account. | MeetPaw provider APIs + official provider restrictions |
| Browser authorizationauth | Provide cancel, waiting, and retry states while authorization happens externally.<br>Returning from the browser completes the account connection. A canceled flow returns here with an explanation. | MeetPaw OAuth · proposed cancellation and retry UX |
| Choose calendarscalendar-pick | Limit visible events and prevent duplicate imports before the first agenda.<br>Source tags explain where an account came from. The same provider calendar is imported once. | Calendr/Itsycal visibility · Punctual source merging · proposed safer deduplication |
| Ready and optional remindersready | Allow an immediately useful agenda before optional notification permissions.<br>Notification permission is requested only after the user selects Enable reminders. | Proposed staged onboarding |

### Daily use · 12 screens

| Screen | Purpose and behavior | Origin |
| --- | --- | --- |
| Today agendatoday | Keep the next meaningful action prominent while retaining the rest of the day.<br>Join, Details, Calendar, Search, Start a call, and Schedule open their respective wireframes. | Combined default · MeetPaw instant actions + MeetingBar joining + Calendr agenda |
| Expanded calendarmonth | Expose date navigation on demand without occupying the default agenda.<br>Select a date to view that day. Today restores the main agenda. | Calendr + Itsycal date grid |
| Another daytomorrow | Distinguish browsing a future day from the real next meeting in the menu bar.<br>The selected date changes the list, while the menu bar retains the real next event. | Proposed date browsing behavior |
| Meeting detailsevent | Display identity, calendar, call destination, and organizer rights before action.<br>Join opens the selected destination. Edit and Delete are available only for a writable event. | MeetPaw event actions + MeetingBar browser routing + proposed permission gating |
| Read-only or unsupported eventread-only | Avoid offering a native edit that the source cannot perform.<br>Show the provider action for invited/read-only events and list the available local actions. | Proposed capability gating prompted by MeetPaw edit mismatch |
| Event without a call linkno-link | Use an Open action for ordinary calendar items instead of a misleading Join label.<br>A call link can be pasted locally. Updating the shared calendar remains a separate confirmed edit. | Proposed explicit no-link handling |
| Search meetings and roomssearch | Make a known event or recurring room accessible without scanning dates.<br>Search filters the sample results locally. No matches gets its own recovery state. | Calendr search + Punctual command search + proposed room search |
| No search resultssearch-empty | Explain search scope and provide a useful next step.<br>Search covers loaded date ranges, not every event ever stored by a provider. | Proposed search boundary |
| Empty dayempty | Show an intentional quiet day without suggesting a connection failure.<br>Start and Schedule stay available. Last sync status remains visible. | MeetPaw empty agenda + proposed full-day scope |
| Offline with cached agendaoffline | Keep known meetings visible through temporary source failures.<br>Cached rows are marked stale. Joining known URLs can still be attempted; writes wait for connectivity. | Proposed improvement over MeetPaw clearing failed-account results |
| Choose a detected call linklink-choices | Keep multiple recognized conference destinations explicit.<br>A trusted host/path match is labeled Join. Ordinary URLs are labeled Open link. | MeetingBar alternate candidates + Itsycal host validation |
| Hidden events and restorehidden-events | Make local dismissal reversible without changing the remote event.<br>Restore brings back this occurrence. Modified or canceled provider events are reconciled on refresh. | MeetingBar dismissal and restore |

### Start and share · 7 screens

| Screen | Purpose and behavior | Origin |
| --- | --- | --- |
| Start an instant callinstant | Make the host account visible and separate link creation from opening a call.<br>Select provider and host account, create once, then choose Copy or Open. This flow sends no event invitations. | MeetPaw provider creation · proposed explicit host selection |
| Creating a meetinggenerating | Represent the in-flight operation and prevent accidental duplicate creation.<br>The create button stays disabled until a definite outcome. Preview controls below represent provider outcomes. | Proposed idempotent-operation UX |
| Link createdcreated | Acknowledge link creation and offer separate copy/open actions.<br>The link can be copied without launching a browser. Saving a room is an explicit choice. | MeetPaw LinkWidget + MeetingBar bookmarks |
| Creation failurecreation-error | Keep a failed operation understandable and avoid silently creating a different calendar item.<br>Reconnect for an expired grant, choose another provider, or return to the draft. A timeout is reconciled before retry. | Proposed recovery for provider and account errors |
| Opening the right callopening | Make the chosen browser or native app visible and offer recovery.<br>Opening the meeting URL does not prove the user joined the call. A fallback link remains available. | MeetingBar opening policy + proposed join recovery |
| Saved roomsrooms | Keep recurring room URLs separate from scheduled calendar events.<br>Room entries remember a destination and host label. A URL may expire independently of the saved bookmark. | MeetingBar bookmarks · proposed room management |
| Save or edit a roomroom-editor | Let users name, validate, and route a persistent meeting bookmark.<br>The URL is validated before saving. Deleting a bookmark removes only the local entry. | MeetingBar bookmarks + proposed bookmark editor |

### Schedule and edit · 14 screens

| Screen | Purpose and behavior | Origin |
| --- | --- | --- |
| New meetingschedule | Create one event with an explicit destination calendar, time zone, and host.<br>Invite details are reviewed before the provider write. Native changes are enabled only for a capable source. | MeetPaw ScheduleForm + Itsycal event fields + proposed scheduling controls |
| Conflict detectionconflict | Show precisely which of the user’s selected calendars overlap the requested slot.<br>Fetch the requested date range. Offer a free slot or an explicit Schedule anyway path. | MeetPaw conflict warning expanded beyond its cached 24-hour window |
| Compare time zonestimezones | Translate one meeting time across named IANA zones and show local dates.<br>Display a preview rather than claiming attendee availability. Daylight-saving offsets use the chosen event date. | Dato time-travel inspiration · proposed native zone comparison |
| Repeat rulerecurrence | Expose recurrence as a reviewable rule, with a clear end condition.<br>Offer only rules supported by the destination. Show the next occurrences before saving. | Itsycal recurrence + proposed provider-aware editor |
| Review and send invitationsreview | Make the calendar write and outgoing invitations an explicit final step.<br>The prototype simulates the outcome. Production tracks event creation, conference readiness, and invitation delivery separately. | Proposed review step for provider mutations |
| Meeting savedsaved | Confirm the calendar event while reporting the conference and invitation states accurately.<br>Creation returns an event identity before further actions. Reopening goes to that event. | Proposed operation receipt |
| Edit an owned meetingediting | Preserve original dates, durations, and guests while showing writable capabilities.<br>Editing begins from a real writable source event. Unsupported provider edits are directed to the provider instead. | MeetPaw edit UX corrected with explicit source capabilities |
| Choose recurrence scopeseries | Prevent an occurrence edit from silently changing an entire series.<br>Only supported scopes appear. The selected scope is shown again before save or cancellation. | Itsycal recurrence semantics + proposed provider constraints |
| Cancel a meetingdelete | Explain whether an action cancels for guests, removes a local item, or deletes a bookmark.<br>Only an organizer/writable calendar event exposes cancellation. A confirmation is required before the provider write. | Proposed recovery and rights check over immediate swipe deletion |
| Partial creation recoverypartial | Retain a successful event when only conferencing or notification fails.<br>Retry only the failed operation against the existing event ID. Never create a duplicate event to recover. | Proposed correction for MeetPaw provider fallback/retry ambiguity |
| Natural-language quick addquick-add | Preview a parsed date and destination before any save.<br>This sample parses one prepared phrase. Production would use a tested local grammar with an editable preview. | Calendr EventTitleParser · proposed integrated quick add |
| Saved event receiptsaved-details | Reopen the actual draft values rather than another sample event.<br>Preserve the provider event ID and show the confirmed time, recurrence, source and request outcome. | Proposed verifiable mutation receipt |
| Save rejected or outcome unknownwrite-error | Keep the draft and distinguish a definite rejection from a network timeout.<br>A timeout is reconciled against the operation/event ID before allowing a repeated create request. | Proposed safe write recovery |
| All-day event layoutall-day | Keep calendar dates distinct from timed calls.<br>An all-day event uses inclusive display dates and a provider-specific exclusive end date. It does not become the next joinable call. | Calendr + Itsycal all-day semantics · proposed composer state |

### Join and reminders · 6 screens

| Screen | Purpose and behavior | Origin |
| --- | --- | --- |
| Small meeting reminderreminder | Give the user one clear join action without taking over the screen.<br>Join uses the event route. Snooze applies to this occurrence. Dismiss does not cancel the meeting. | MeetingBar notifications + MeetPaw lead time + proposed snooze |
| Optional full-screen reminderfull-alert | Provide a deliberate prominent reminder with an obvious escape action.<br>Opt-in presentation. Escape dismisses. Return opens the configured call. Titles follow the privacy setting. | MeetingBar + Calendr + Dato full-screen alert reference |
| Scheduled meeting in progressactive | Show the scheduled ongoing block without implying microphone or attendance monitoring.<br>Remaining time follows calendar times. Rejoin and the next event are always available. | MeetingBar countdown · proposed explicit scheduled-time semantics |
| Notifications disablednotification-blocked | Show why a system reminder did not appear and retain manual joining.<br>Provide the macOS settings path. Full-screen alerts have a separate explicit preference. | Proposed notification permission recovery |
| Confirm automatic openingauto-open | Explain precisely what the optional auto-open setting will do.<br>The app opens the call URL at the configured time. The provider controls sign-in and admission. Opt-in per calendar. | MeetingBar auto-join capability · proposed explicit consent UI |
| Reminder with hidden titleprivate-alert | Apply title privacy to prominent alerts as well as the menu bar.<br>Show generic wording in alerts when privacy mode is enabled. Opening details is an explicit action that reveals the title. | Proposed consistent title privacy across all reminder types |

### Accounts and routing · 6 screens

| Screen | Purpose and behavior | Origin |
| --- | --- | --- |
| Account managementaccounts | Separate calendar-reading accounts from conference-hosting accounts.<br>Show source, capabilities, and reauthorization status. Disconnect affects the local connection, not provider events. | MeetPaw multi-account + MeetingBar/Calendr source boundaries |
| Reconnect or admin approvalreconnect | Restore access without deleting cached meetings or losing drafts.<br>Differentiate an expired grant from an organization restriction. Preserve the original account identity. | Proposed provider-specific authorization recovery |
| Disconnect a sourcedisconnect | Explain local token removal and optional upstream grant revocation.<br>Removing a local connection leaves remote calendar events intact. Provider revocation is an explicit separate action. | MeetPaw sign-out + proposed accurate revocation semantics |
| Calendar visibility and filteringcalendar-settings | Control which events appear, which trigger alerts, and which accept new events.<br>Read-only and duplicate calendars stay identifiable. Filters apply consistently to agenda, status item, and reminders. | Calendr + Itsycal visibility · MeetingBar filters |
| Browser and app destinationsrouting | Reduce wrong-account joins by making destination selection explicit.<br>Only supported browser profiles are listed. Safari follows its current session; native meeting apps may ask for identity. | MeetingBar per-service routing + proposed account rule precedence |
| Custom meeting-link ruleslink-rules | Support additional joining services without implying they support native creation.<br>Match allowed HTTPS hosts and paths, then label and route the call link. Never open arbitrary script schemes. | MeetingBar service detection · Dato custom services · proposed safe rule editor |

### Preferences and support · 8 screens

| Screen | Purpose and behavior | Origin |
| --- | --- | --- |
| Keyboard shortcutsshortcuts | Provide discoverable configurable shortcuts with conflict detection.<br>Record shortcuts explicitly. A conflict leaves the previous working binding in place. | MeetPaw fixed provider shortcuts + MeetingBar/Calendr configurable hotkeys |
| Shortcut conflictshortcut-conflict | Explain a shortcut registration failure at the time it is chosen.<br>Choose another binding or keep the old one. Shortcut labels in the product must update with the saved binding. | Proposed repair over ignored Carbon registration failures |
| Reminder preferencesnotifications | Control lead times, sound, snooze behavior, full-screen alerts, and automatic opening.<br>Each escalation is opt-in. Deduplicate by canonical event occurrence across sources and recover after sleep. | MeetPaw reminders + MeetingBar/Calendr configurable alerts |
| Appearance and title privacyappearance | Customize a small menu-bar footprint and apply private-title mode to all surfaces.<br>Hidden titles affect the status item, system and full-screen alerts, and minimized UI. Names remain visible when explicitly browsing details. | MeetingBar status controls + Itsycal compactness · proposed consistent privacy |
| General preferencesgeneral | Define a predictable menu-bar entry without accidental instant-call creation.<br>Primary click opens agenda. Instant creation has an explicit button or shortcut. Launch at login remains optional. | Proposed entry behavior · MeetPaw launch-at-login |
| Privacy and local dataprivacy | Explain exactly where data is stored, sent, and deleted.<br>Tokens use Keychain. Provider requests necessarily send authorization to that provider. Diagnostics redact sensitive fields. | MeetPaw local storage with corrected privacy copy · proposed data controls |
| Sync health and redacted diagnosticsdiagnostics | Show source-specific status and repair one broken account without erasing the whole agenda.<br>A support report lists provider, error category, timestamp, and app version. Exclude titles, attendees, tokens and meeting URLs by default. | Proposed reliability UI + MeetingBar diagnostics patterns |
| Updates and restart recoveryupdate | Make update state visible without interrupting an imminent meeting.<br>Production uses signed, verified updates and restores settings after restart. Release notes and license notices stay accessible. | Proposed release-ready distribution |

### Optional reminders · 3 screens

| Screen | Purpose and behavior | Origin |
| --- | --- | --- |
| Apple Reminders listreminders | Offer a separate opt-in list alongside meetings without requiring it for calendar use.<br>Uses public EventKit capabilities and a separate Reminders permission. Advanced unsupported fields remain in the Apple app. | Calendr + current Itsycal reminder support · later release |
| Create a remindernew-reminder | Use supported fields with a visible destination reminder list.<br>First use requests Reminders permission. Save, completion, and recurring changes use public API-supported semantics. | Calendr reminder creation + Itsycal completion reference · later release |
| Separate Reminders permissionreminder-permission | Ask for Reminders access only when this optional integration is enabled.<br>Denied Reminders access leaves calendar meetings working. Recovery uses System Settings. | Calendr + Itsycal separate EventKit permissions · later release |

## 8. A build order that keeps the product usable

This is a proposed implementation order, not a promise of calendar dates. The full design does not require every screen to ship in the first release.

1. **Calendar and joining.** Start with EventKit, selected calendars, compact agenda, robust call links, manual Join, saved rooms, source freshness, and basic settings. Prove permissions, sleep/wake, expired links, and read-only events on a signed app.
2. **One complete creation provider.** Add Google instant links and the reviewed scheduling path. Verify OAuth, real account identity, cancellation, duplicate prevention, and partial outcomes before adding more providers.
3. **Reminders and editing.** Add configurable system reminders, snooze, supported edits/deletes, recurrence scope, notification permission recovery, and consistent title privacy.
4. **Provider breadth.** Add Zoom and Teams with provider-specific tests. Extend direct calendar sources and deduplication only when the source identifiers are reliable.
5. **Optional depth.** Add local quick add, search expansion, timezone comparison, recurring creation, full-screen reminders, opt-in automatic opening, and Apple Reminders.

Recommended first release positioning is a polished calendar-and-call utility for people juggling work/personal accounts. The original free projects already solve basic joining. Before choosing paid packaging, test whether people value our creation flow, account clarity, and recovery enough to switch. No revenue or conversion claim follows from this code comparison.

### Implementation boundaries to preserve

Use source adapters for OAuth, pagination, calendar reads, and supported writes. Keep an agenda store for normalized events, cache age, filtering, and next-event selection. Keep link detection/routing separate from provider creation. A notification planner handles occurrence-based reminder reconciliation. Views consume capabilities and operation outcomes instead of guessing from provider names.

Identity needs source, account, calendar, event ID, and occurrence information. Cross-source deduplication needs provider/iCalendar identity where available. Two similar titles at the same time are not sufficient evidence of duplication. Writes return an operation receipt with the destination event ID and separate conference/invitation states.

Store tokens in Keychain and check storage errors. Preserve upstream notices for reused MIT or Apache components. Use our own name, icon, bundle ID, OAuth registrations, support identity, and privacy policy. A distributed app also needs signing, notarization where applicable, and a supported update path. Changing the UI does not replace these release requirements.

## 9. What was verified and what remains

The source review covered the main workflows and the specified modules at pinned commits. The reports distinguish source observations, product documentation, and proposals. Static wireframe checks render every screen body and verify that navigation targets exist. Browser checks are recorded below.

- All 64 screen bodies render, and all 393 generated navigation targets resolve to defined screens.
- All 64 screens were visited at a 320-pixel browser viewport, with no horizontal overflow. The compact editor was then rechecked at that width.
- Checked Google/Zoom selection and host copy, instant-link success/opening, meeting-specific Join destinations, and restoration of the default Join destination.
- Checked that Schedule anyway keeps the requested slot, choosing the free slot changes it explicitly, and the saved receipt carries the draft title, time, and repeat rule.
- Checked month navigation, November 30, empty search, repeat-frequency persistence, timezone conversion and retained duration, all-day save feedback, and private-title alert layout.
- The collapsed desktop editor measures 720 × 713 pixels. Its optional fields expand through the native disclosure control.

View captured agenda and editor layouts

Screenshots of the local navigation prototype, using fictional data.

![Morrow agenda wireframe with one prominent next meeting and a later-today list](../assets/agenda-preview.jpg)

![Morrow compact scheduling editor with optional notes collapsed](../assets/schedule-preview.jpg)

[Narrow-width layout check](../assets/narrow-preview.jpg)

Remaining implementation validation includes live OAuth and provider scopes, permission revocation, writes and invitation outcomes, offline synchronization, recurring events across DST changes, managed accounts, actual native/browser fallback, screen lock and Focus, multiple displays, VoiceOver, signing, and production updates. None of those behaviors is proven by a navigation prototype.

Research and design prepared for this app-planning conversation. No repositories were pushed or modified, and no product was published.

## 10. Source architecture walkthrough

This synthesis covers the four main audits. The additional Punctual audit is in section 3. Prototype issues identified during synthesis were corrected or labeled as layout-only behavior before delivery.

Read the complete source walkthrough

### Overview

The references cover three complementary jobs. **MeetPaw creates meetings through provider APIs. MeetingBar turns calendar events into reliable joining and reminder workflows. Calendr and Itsycal provide the calendar surface: browsing dates, inspecting events, creating calendar entries, and handling reminders.** A combined app needs these layers, with clear boundaries between them.

The important distinction is between a calendar event, a conference link, and a local shortcut. A calendar event can have attendees, recurrence, cancellation status, and a conference link. A standalone Google Meet or Teams meeting can exist without a calendar event. A bookmarked meeting URL is simply a saved destination. They should not share a misleading “meeting created” state.

This comparison describes the audited source commits, not verified behavior of downloaded releases. None of the applications was built or exercised against live accounts during this audit.

### Key concepts

**Source access and account access are different.** EventKit reads calendars already configured in macOS, potentially including Google, Exchange, and iCloud. It does not mean the app has independently connected to each provider. Direct Google or Microsoft integration uses separate OAuth grants.

**Reading and writing require separate product decisions.** MeetingBar’s direct Google integration requests read-only calendar access. MeetPaw requests permissions for creating and changing events or online meetings. On current macOS, EventKit needs full event access to read calendars; write-only access cannot power an agenda. Nevertheless, an OS permission grant should not become permission to modify events without an explicit user action. Sources: [MeetingBar Google adapter](https://github.com/leits/MeetingBar/blob/c8deee4907933883ba2bd08f5f425844d5611efd/MeetingBar/Calendar/Providers/Google/GoogleCalendarEventStore.swift), [EventKit adapter](https://github.com/leits/MeetingBar/blob/c8deee4907933883ba2bd08f5f425844d5611efd/MeetingBar/Calendar/Providers/EventKit/EventKitEventStore.swift).

**Visibility is broader than ownership.** An event appearing in the agenda does not prove that its calendar is writable, that the current user organized it, or that its provider supports editing through our integration. The interface must derive available actions from those facts.

**An occurrence is not an entire recurring series.** Notifications, dismissal, conflicts, editing, and deletion need occurrence-aware identities. A useful identity includes the source, account, calendar, provider event identifier, and occurrence information, not just a raw event ID.

### How it works

**1. Connect sources and select calendars.** MeetingBar offers either EventKit or a direct Google connection; it does not merge both simultaneously. MeetPaw instead merges multiple Google, Zoom, and Microsoft accounts, but their scopes differ: Google reads the primary calendar, Microsoft reads the default calendar view, and Zoom lists the connected user’s hosted meetings. These are not equivalent views of someone’s schedule.

The combined app should show that scope during setup. “Zoom connected” must not imply that all invited Zoom meetings will appear. Combining EventKit and cloud connections would be a new capability relative to these audited implementations, requiring explicit duplicate detection when the same calendar appears through both paths. Sources: [MeetPaw refresh and account handling](https://github.com/meetnazreen/meetpaw/blob/3ad513107c24bd43f97191fbaa931cbbad694f04/Sources/MeetPaw/AppModel.swift), [provider requests](https://github.com/meetnazreen/meetpaw/blob/3ad513107c24bd43f97191fbaa931cbbad694f04/Sources/MeetPaw/ProviderAPI.swift), [MeetingBar synchronization](https://github.com/leits/MeetingBar/blob/c8deee4907933883ba2bd08f5f425844d5611efd/MeetingBar/Calendar/CalendarSync.swift).

**2. Normalize events into an agenda snapshot.** Each source adapter should preserve calendar identity, timezone, attendance status, cancellation state, recurrence, links, and supported actions. The agenda can then filter and group events without making provider requests itself.

MeetingBar demonstrates an important distinction: events visible in the menu and the event selected as “next” use different rules. An all-day item may be useful in the agenda but unsuitable for a countdown or automatic opening. Its refresh handling also preserves the last good snapshot and rejects late results after a source switch. MeetPaw currently clears an account’s events when its refresh fails. Our app should retain cached events while clearly showing their age and source error. Sources: [selection rules](https://github.com/leits/MeetingBar/blob/c8deee4907933883ba2bd08f5f425844d5611efd/MeetingBar/Calendar/EventSelection.swift), [synchronization](https://github.com/leits/MeetingBar/blob/c8deee4907933883ba2bd08f5f425844d5611efd/MeetingBar/Calendar/CalendarSync.swift).

**3. Detect a destination, then route it.** MeetingBar searches structured conference information, event URLs, locations, and plain or HTML notes, preserving alternate links. Joining is a separate operation that chooses the browser or native app. Itsycal contributes careful host/path recognition and link unwrapping; Calendr’s matching is simpler.

The combined app should distinguish “Join call” from “Open calendar event.” A generic Microsoft calendar URL is not necessarily a conference URL. Browser choice and account choice should also remain separate: opening a URL in a browser cannot universally guarantee which signed-in provider account will be used. Sources: [MeetingBar link detection](https://github.com/leits/MeetingBar/blob/c8deee4907933883ba2bd08f5f425844d5611efd/MeetingBar/Meetings/MeetingLinkDetector.swift), [opening and routing](https://github.com/leits/MeetingBar/blob/c8deee4907933883ba2bd08f5f425844d5611efd/MeetingBar/Meetings/MeetingOpener.swift).

**4. Create or modify through the correct adapter.** MeetingBar’s creation shortcuts open provider websites; MeetPaw actually calls creation APIs. Its instant Google Meet creation falls back to a calendar event, Zoom creates an instant meeting, and Microsoft creates a standalone online meeting. Scheduled Microsoft meetings use calendar events instead.

Success wording should reflect the actual result: “Link created,” “Event saved,” or “Invitation request accepted.” A successful request does not prove delivery to every recipient. In particular, Zoom’s invitee payload is not evidence of independently verified calendar invitation delivery.

MeetPaw also exposes an edit action for multiple providers while routing updates through its Google implementation. That defect must not become our contract. Mutations need provider-specific implementations, capability checks, and confirmation appropriate to the action. Sources: [Google creation/update requests](https://github.com/meetnazreen/meetpaw/blob/3ad513107c24bd43f97191fbaa931cbbad694f04/Sources/MeetPaw/GoogleAPI.swift), [provider creation](https://github.com/meetnazreen/meetpaw/blob/3ad513107c24bd43f97191fbaa931cbbad694f04/Sources/MeetPaw/ProviderAPI.swift), [mutation dispatch](https://github.com/meetnazreen/meetpaw/blob/3ad513107c24bd43f97191fbaa931cbbad694f04/Sources/MeetPaw/AppModel.swift).

**5. Plan reminders independently.** Notification permission, calendar access, full-screen presentation, and automatic opening are separate settings. Automatic opening should be opt-in. Reminder scheduling must handle refreshes, changed occurrences, snoozes, cancellations, and locked screens without duplicate actions. Privacy settings must cover every surface: hiding titles in system notifications is insufficient if a full-screen alert still reveals them.

### Where things live

A combined implementation should have five clear responsibilities:

- **Source adapters:** authentication, calendar selection, pagination, fetching, and supported writes.
- **Agenda store:** normalized events, source-qualified identities, cached snapshots, freshness, filtering, and next-event selection.
- **Meeting links:** detection, alternate destinations, validation, and opening preferences.
- **Action services:** creation, editing, deletion, recurrence scope, notification planning, and snoozing.
- **Presentation:** status item, calendar, agenda, details, composer, onboarding, and settings.

MeetingBar’s Calendar, Meetings, and Notifications directories already demonstrate much of this separation. MeetPaw’s AppModel, GoogleAPI, and ProviderAPI demonstrate the creation paths, while Calendr’s editor and Itsycal’s EventViewController supply calendar-form references.

### Gotchas

Itsycal supports recurrence when creating events and occurrence/future deletion. Calendr also distinguishes recurring deletion scopes, but neither provides evidence for a universal “edit every occurrence” workflow. An “entire series” option must only appear where the selected adapter can implement it correctly.

Calendr’s RSVP mutation uses private KVC behavior, and some reminder features depend on reverse-engineered ReminderKit behavior. These are unsuitable foundations for a promised public-API implementation. Prefer supported provider APIs or opening the source calendar application.

Conflict checks based only on a short cached agenda cannot establish full availability, especially on another date or for guests. Likewise, a successful EventKit save or local refresh does not establish that a remote calendar has finished synchronizing.

Tokens should remain in Keychain. Account removal must explain whether it only deletes local credentials or also attempts provider revocation. Diagnostic exports should redact event titles, people, and meeting URLs.
