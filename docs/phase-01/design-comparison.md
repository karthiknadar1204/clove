# Native design comparison

The native screens use the approved 432-point content width. The captures below come from successful earlier appearance checks at 1.35× text size. The larger typography and extra scrolling are intentional; they are not a claim of a completed final screenshot comparison at the normal text size.

| Section | Approved reference | Native light, larger text | Native dark, larger text |
| --- | --- | --- | --- |
| Meetings | [Approved dark](../spec/assets/meetings-dark.jpg) | [Native light](screenshots/native-light-large-meetings.png) | [Native dark](screenshots/native-dark-large-meetings.png) |
| Calendar | [Approved light](../spec/assets/calendar-light.jpg) | [Native light](screenshots/native-light-large-calendar.png) | [Native dark](screenshots/native-dark-large-calendar.png) |
| Saved links | [Approved light](../spec/assets/saved-links-light.jpg) | [Native light](screenshots/native-light-large-rooms.png) | [Native dark](screenshots/native-dark-large-rooms.png) |

The comparison preserves the violet accents, paper/ink colors, three-tab hierarchy, hero meeting card, provider colors, calendar selection, saved-link cards, and compact controls. The native system status-bar symbol, SF Symbols, standard controls, and a permanent development-fixture strip are expected platform/development differences.

App-only captures exclude the popover arrow, shadow, and unrelated desktop pixels. Rounded corners outside the app content are transparent. The crop does not alter the app's content or colors. The reproducible export helper is `scripts/export_phase01_screenshots.swift`; it reads exported attachments under ignored `build/`.

Additional native development-gallery captures:

- [Meeting draft](screenshots/native-light-schedule.png)
- [Proposed license entry](screenshots/native-light-license-entry.png)

The license layout requires visual review. It does not implement Dodo activation or establish proposed commercial terms.

The final native UI sweep, spoken VoiceOver output, normal-size screenshots after the last shell fixes, and physical monitor/Spaces checks remain pending in the [handoff](README.md). Previous images do not replace those checks.
