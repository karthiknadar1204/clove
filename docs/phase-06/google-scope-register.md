# Google development configuration

Status on 24 November 2026: APIs enabled, six consent-screen scopes saved, and two development test users registered. Real native Calendar read, Meet, and owned-event grants are exercised. Public verification remains pending.

## Client and services

| Item | Value |
| --- | --- |
| Project | `morrow-clove-dev-6f81` — Morrow Development |
| Client type | Desktop, created in Phase 03 |
| Audience | External, Testing; registered development test user from Phase 03 |
| Calendar service | `calendar-json.googleapis.com`, enabled |
| Meet service | `meet.googleapis.com`, enabled in Phase 06 |
| Authorization | AppAuth, system browser, PKCE S256, fresh state, random loopback port |
| Storage | AppAuth tokens and imported development client configuration in the native data-protection Keychain |
| API enablement evidence | Ignored `build/phase06/api-enablement.log` and `enabled-services-after.txt` |

The downloaded development client JSON stays ignored under `build/phase03/`. The signed Debug app imported it successfully into the required Keychain in the native follow-up. No new Google client, app login, or customer backend was created in this phase.

## Requested permissions

The base connection requests the first four permissions. An optional capability starts explicit replacement consent for the same account, requesting the base permissions, retained permissions, and the new capability together. Returned permissions are checked before replacing a working connection. This is not a claim that installed apps support incremental authorization.

| Scope | Requested when | Implemented reason | Review demonstration |
| --- | --- | --- | --- |
| `openid` | Connect Google | Bind the connection to a verified Google subject | Choose account; show matching connection |
| `email` | Connect Google | Identify the host account in the menu-bar app | Show host selector; demonstrate licensing email is independent |
| `https://www.googleapis.com/auth/calendar.calendarlist.readonly` | Connect Google | List accessible calendars and let the user select sources | Select calendars across two accounts |
| `https://www.googleapis.com/auth/calendar.events.readonly` | Connect Google | Read selected calendar events, expanded occurrences, and changes | Show agenda, updated occurrence, cancellation, and last-good offline cache |
| `https://www.googleapis.com/auth/meetings.space.created` | Enable instant Meet creation | Create a Meet space directly, independently of Calendar events | Create once; explicitly Copy, Open, or Save as a room |
| `https://www.googleapis.com/auth/calendar.events.owned` | Enable owned-calendar editing | Create a timed event with Meet on an owned calendar; edit the created event's title and time | Review a test event and guest; show separate event, conference, and invitation-request states; edit that event |

No all-calendar writer, Gmail, Drive, recordings, transcripts, or other conference provider permission is requested. Google remains the authority on ownership and Workspace restrictions. An `owner` access-role label can also describe a calendar manager; a write can still be refused by Google.

The minimal editor preserves the guest list and requests no update emails. It reloads the latest event and uses `If-Match`; a conflict requires another review. Recurrence, all-day editing, shared-calendar writes, guest changes, and general agenda editing remain outside this phase.

## Consent configuration and approval status

1. In Google Cloud, select **Morrow Development**.
2. Open **Google Auth Platform → Audience**. Keep **Testing** and eligible test users until release preparation is authorized.
3. Open **Data Access → Add or remove scopes**. Compare the saved list to the six scopes above. Google displays `email` as `https://www.googleapis.com/auth/userinfo.email`.
4. Check the current classifications before submission. The development console classifies Calendar event reads, owned-event writes, and Meet creation as sensitive. Calendar-list reads, email, and openid are non-sensitive. No restricted scopes are declared. Use this register's reasons in the later justification fields.
5. Complete the real signed-client checks and capture the demonstration described in [the review package](google-review-package.md).
6. During Phase 10, complete the public brand, domain, policy URLs, production audience decision, and sensitive-scope submission.

API enablement was completed through the authorized Google Cloud CLI connection. All six declarations were then saved in the development consent screen; Google displayed “Data access changes saved!” The [observed configuration](google-console-configuration.json) records the classification and ignored screenshot hash. The reviewer recording remains pending. Real Calendar read, Meet, and owned-event grants are now active for the primary development host. A second account has Calendar read access. Both connections survive restart. No public approval request was submitted.

## Authoritative references

- [Google Desktop OAuth](https://developers.google.com/identity/protocols/oauth2/native-app) specifies the native authorization flow.
- [Calendar scopes](https://developers.google.com/workspace/calendar/api/auth) defines read-only and owned-events access.
- [Meet spaces.create](https://developers.google.com/workspace/meet/api/reference/rest/v2/spaces/create) specifies the instant-space endpoint and required permission.
- [Calendar synchronization](https://developers.google.com/workspace/calendar/api/guides/sync) describes pagination, cursors, and invalid-cursor recovery.
- [Events.insert](https://developers.google.com/workspace/calendar/api/v3/reference/events/insert) describes supplied IDs, conference creation, and invitation-send requests.

These references were checked on 24 November 2026. They describe API behavior; they do not establish a successful native grant or public approval for Morrow.
