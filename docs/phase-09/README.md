# Phase 09 — Meeting alerts and native behavior

Status: implemented; functional checks passed. Automated compact-popover and physical qualification remain pending as listed below. Google Meet only. Stopped before Phase 10. The approved violet menu-bar design and original specification remain unchanged.

One observable AttentionWorkspace coordinates the pure Core planner and durable journal, native UserNotifications, explicit per-calendar automatic URL opening, native full-screen presentation and login items. System notification permission, full-screen consent and per-calendar automatic opening remain separate. Defaults disable all automatic effects.

Core owns action planning and alias-based identity; native adapters own supported OS APIs; views own the seven approved routes. Root owns lifecycle, privacy, actual meeting routing and integration. Workers have disjoint ownership in this existing unborn checkout. No commit or push is requested.

Durable notification and auto-open records are separate. Claims precede effects. Pending native notification IDs stay stable; expired enqueued notices are not blindly reposted. Automatic actions require current selected, visible, fresh source data and a usable license. System privacy settings and Focus remain authoritative. No backend, account, public provider approval, live sale or website is introduced.

## Delivered behavior

- System meeting reminders request permission only when enabled. Lead times are 0/2/5/10/15 minutes; snooze choices are 1/2/5 minutes. Sound, full-screen presentation and automatic opening default off. Notification denial keeps the agenda and manual joining usable.
- Snooze, dismiss and mute affect one canonical occurrence. Notification, full-screen and automatic-opening histories are separate persisted records. Trusted source aliases survive merges, edits and restarts. Successful Apple Calendar edits bridge detached native identifiers; completed edit intents replay this bridge at startup.
- Automatic Google Meet opening requires explicit consent for each calendar, a usable license, selected visible events and fresh source data. An optional 10-second countdown can cancel it. Manual opening records its durable claim before calling the configured browser, preventing a later automatic duplicate. A failed automatic attempt does not keep retrying in the background.
- Full-screen alerts have their own opt-in, a visible Dismiss button, Escape dismissal, Return joining, screen-change refitting and reduced-motion handling. They use ordinary floating windows below macOS security surfaces. Compact reminder, ongoing, privacy, permission and consent screens stay in the menu-bar popover. Detailed preferences stay in Settings.
- Private titles hide event and calendar names in reminder content and accessibility labels, the status summary and full-screen alerts. Pending requests are rebuilt and delivered history cleared when this preference changes. Explicit event details remain available.
- Ongoing time follows the scheduled interval. Menu-bar modes, agenda density, title privacy and pinning persist locally. Launch-at-login reflects the actual SMAppService status. Diagnostics show counts and permission states without calendar titles, URLs or credentials.

The coordinator uses one-shot deadlines and cached calendar projections. Its countdown never requests remote data every second. Existing periodic calendar refresh remains independent. Unchanged alert state does not rewrite SQLite on each status tick. All-day events are excluded from timed alerts.

Claims precede external effects. If the app crashes between saving a claim and sending an OS request, it avoids repeating an uncertain past effect. This establishes duplicate prevention; it does not promise notification delivery through macOS Focus or after every crash.

## Verification evidence

`scripts/verify_phase09.py` consolidates the redacted reports into `verification.json`. Raw logs, test databases and result bundles stay under ignored `build/phase09`.

- Full Core suite: 212 tests in 27 suites, including 30 attention cases. Coverage includes time edits, alias merges, restart, cancellation, stale data, licensing, snooze/mute/dismiss and durable separate claims.
- Signed app with controlled adapters: 21 coordinator checks pass against real local SQLite, including the complete cancel window when a meeting is first observed after its start. This check does not use Google or open a real browser.
- Native adapter harness: 40 checks for payloads, stable IDs, permission handling, actions, cancellation and login status. This harness does not grant OS permission or establish real delivery.
- Normally launched development-signed app: the owner allowed notifications. The real UserNotifications API verified pending replacement, token-only payloads, canceled-request removal, actual Notification Center delivery and cleanup. Report: `build/phase09/native-notifications.json`.
- Actual SMAppService registration reached enabled and was unregistered again. Report: `build/phase09/native-login-cycle.json`. Login and automatic-opening preferences were left off after testing; the owner's notification permission remains allowed.
- Actual Google-to-browser pipeline: a no-guest disposable event acquired a real Meet link, appeared through the actual cache/canonical projection, scheduled one native notification and completed one real browser handoff at its start. Two additional fresh reads caused neither another opening nor another reminder. All 22 live checks pass. The event was deleted from Google and the cache; original preferences, draft and isolation filter were restored. Report: `build/phase09/live-meeting.json`. Opening a Meet URL does not assert attendance or admission to the call.
- Direct native UI checks verified Settings → compact preview, Settings → calendar-labelled consent → Keep manual, private full-screen content, visible dismissal and Escape. Event and calendar names were absent from the private full-screen accessibility tree. The separate automated UI record is `ui-verification.md`.
- Signed Debug and universal arm64/x86_64 Release builds pass. Release is an ad-hoc verification build; this phase does not distribute or notarize it.

One warm Debug-process observation ran for 45.008 seconds on the actual Mac with its configured calendar cache and Google connections. Process CPU increased by 0.28 seconds (0.622% of one logical core); RSS ranged from 78.8 to 97.3 MiB. Nine separate `top` delta windows observed two idle wakeups. The Mac had ten logical CPUs and a load average around 3.45–4.18. This is one observation with no comparison or battery claim. The workload and raw counters are in `build/phase09/idle.json`; the rerunnable tool is `scripts/measure_phase09_idle.py`.

## Remaining physical qualification

These require separate evidence: owner-controlled lock/unlock and sleep/wake near a meeting, a second physical display and other Spaces/full-screen foreground apps, actual VoiceOver navigation and focus restoration, and battery impact over a representative session. Controlled clock/state-machine checks do not establish those hardware behaviors. Live OS denial/re-enabling is also distinct from the controlled denied/later-disabled tests.

Two signed UI cases pass: preferences/restart and private full-screen/Escape. Five compact cases remain unverified by XCTest: the runner exposed menus without the requested popover at startup or during transition. Direct native UI inspection confirmed compact preview and calendar-specific consent/cancel behavior; this does not turn the missing automated cases into passes. Preserve the failing attempts and their recordings in the UI verification record.

Use [the verification commands](verify.md) to rerun each layer. All 34 approved specification files and 18 existing licensing source files retain their Phase 08 hashes. Known local development secrets are absent from nonignored repository files and the exact tested Debug/Release binaries.

No Phase 10 work, public Google verification, live Dodo sales, website work, commit or push is included.
