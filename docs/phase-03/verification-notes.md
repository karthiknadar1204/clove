# Native verification notes

The failed calendar-selection runs assumed that clicking the center of the accessibility DisclosureTriangle expands its content. The recorded native tree after that click showed value `0`, and the app screenshot still showed a collapsed row. Changing the checkbox style did not address that premise.

The calendar selector now uses a native button with an explicit expanded state, chevron, and full-row hit area. Native checks exercise that label and the real checkbox. Earlier failed result bundles remain under ignored `build/` rather than being represented as passes.

The native credential probe is separate from controlled connection tests. In-memory provider fixtures never persist fake credentials to disk and are clearly labeled. They cannot prove real Keychain persistence, real Google consent, or a restart with a real refresh grant.

The combined regression run had one failure in the existing search test after hiding an event. Its helper hovered and reactivated the status item even when the popover was already open. The helper now returns when the visible popover is already hittable. The focused native search/details/hide/restore/month scenario then passed. The combined bundle remains honestly recorded as 9/10, with the focused result providing the missing passing scenario.
