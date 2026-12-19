# Google verification package

Prepared material for Phase 10. No public submission or complete reviewer demonstration is finished. Real native Calendar consent/read/restart is verified in the follow-up.

## Product explanation for reviewers

Morrow is a native macOS menu-bar meeting utility. A customer activates a Dodo license key without creating an app account. Connecting Google is a separate, optional provider authorization. Users choose their calendar sources and host account, see upcoming meetings, create a Google Meet space, or create a timed Calendar event with a Meet conference.

The app stores its selected calendar cache, drafts, and operation history locally in SQLite. Google access and refresh tokens use the native data-protection Keychain. Morrow has no backend that receives calendar refresh tokens. Calendar titles, dates, descriptions, locations, and conference links are personal data; production privacy text must cover their local use and retention. Disconnect hides a source and removes its credential reference through the existing connection manager; cached local records are retained. Public retention and deletion instructions must accurately reflect the final app.

Use the exact requested permissions and feature justifications from [the scope register](google-scope-register.md). Do not describe broad shared-calendar editing, recurrence editing, transcripts, or other providers.

## Demonstration to record with the signed client

Use dedicated test calendars, synthetic event titles, and a test guest you control. Keep license keys, client JSON contents, tokens, private calendars, and unrelated desktop content out of the recording.

1. Launch the signed app. Show that licensing is independent of the Google account.
2. Start **Connect Google** inside the menu-bar popover. Show the system-browser consent URL, selected identity, displayed permissions, and return to the app.
3. Show the matching host email and selected calendars. Add a second eligible test account and verify that both agendas remain separate.
4. Cancel an optional capability grant. Show that the previous read connection and draft remain usable.
5. Enable instant Meet creation. Show its permission explanation and explicit consent. Create once, then choose **Copy link**. Show that no Calendar event or invitation was created. Demonstrate **Open Meet** and **Save as a room** as separate user actions.
6. Enable owned-calendar editing. Select a calendar owned by the test account. Review the title, dates, time zone, and controlled guest. Confirm the invitation request before creating the event.
7. Show the event in Google Calendar. Separately show conference readiness and the app's invitation-request outcome. Do not claim receipt of an email merely because Google accepted the request.
8. Reload and edit that event's title and time. Confirm the same Google event ID is retained. Show that guest updates and recurrence are not offered by this minimal editor.
9. Restart the same signed app. Verify Keychain reuse, the selected calendars, and refresh without another consent page.
10. With the account owner's approval, exercise Google-side revocation and reconnect. Show retained drafts, other sources, and recovery.

The controlled UI screenshots in ignored `build/phase06/` are development evidence. They cannot substitute for this signed, real-provider demonstration.

## Phase 10 submission checklist

- Final public app name and consistent branding in the app, consent screen, and website.
- Owned domain, home page, privacy policy, terms, support, and accurate provider-data disclosures.
- Current console scope declarations and classification, each with the implemented justification.
- Accessible reviewer video covering every requested sensitive capability.
- Tested production client configuration and callback behavior on a signed release candidate.
- Testing-mode, Workspace administrator, and consent-denial behavior documented truthfully.
- Account-owner approval for the production publishing/submission action.

Apple Development signing, native Keychain, both capability grants, real Meet creation, real Calendar create/edit/invitation-request acceptance, two-account restart, refresh, revocation recovery, and lost-response reconciliation are verified. See [native acceptance](native-acceptance.md). Capture the complete reviewer recording with the current app and prepare the public pages before submission. Public approval has not been requested. No plaintext or legacy Keychain fallback is used.
