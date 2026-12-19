[Master specification](Morrow-Complete-Spec.md)

# Prepare provider connections<br>and Dodo license keys.

Build the native app first. Configure test access when its phase needs it, and defer website and public release work until later.

The app has no customer signup, app-login service, cloud profile database, or custom licensing server. No setup command below has been executed by this document export.

## Access to prepare

- Xcode and Apple development signing for the native build. Release certificates and notarization are later prerequisites.
- Google developer access and test users for Calendar and Meet.
- Zoom developer access with Public Client OAuth and PKCE for native hosting.
- Microsoft Entra registration and eligible Graph test accounts.
- Dodo test business access, an automatically fulfilled License Key entitlement, and a $9 one-time test product.
- GitHub for source, and later website or artifact hosting. No app-auth or database provisioning is required.

## Configure Dodo in phase 5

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

## Keep merchant tools out of the shipped app

Remote device listing, administrative activation repair, key lookup, and refunds use privileged Dodo dashboard or operator access. Initially, support handles a lost key or inaccessible Mac after checking the purchase. Do not promise a customer device portal from the public licensing endpoints.

Dodo account MCP is an optional operator tool. Reuse an existing connection when available. A new connection needs browser consent for the intended business and test mode. Its authentication is developer access, not an app-login feature.

```text
# Optional operator setup, only if the connection is needed and not already present.
codex mcp add morrow-dodo-test --url 'https://mcp.dodopayments.com/mcp'
codex mcp login morrow-dodo-test
```

The [Dodo account MCP](https://mcp.dodopayments.com/) and documentation MCP are different. Start with test-mode access and the necessary permissions. Future live writes and genuine transactions require the relevant explicit authorization.

## Configure native provider access in phases 3, 6, and 7

1. Use macOS EventKit for system calendars and request full event access when the agenda needs to read them. Saved rooms remain usable when access is denied.
2. For direct Google access, create the supported Desktop OAuth client and use a system-browser flow with state, PKCE, and a loopback callback. Keep customer tokens in Keychain.
3. Request only the needed Calendar and Meet scopes. This is provider access, not basic Google login for a Morrow customer account.
4. For Zoom, enable Public Client OAuth, use its separate public client ID, and implement the supported PKCE token, refresh, and revoke flow. There is no client secret in this public-client flow.
5. For Microsoft, register the native public client and the required delegated Graph permissions. Confirm eligibility and organization restrictions with a test account.
6. Keep provider account IDs, selected calendars, refresh state, and capabilities separate from license-key state. A purchase email never determines the selected calendar.

See [Google desktop OAuth](https://developers.google.com/identity/protocols/oauth2/native-app), [Zoom public-client PKCE](https://developers.zoom.us/docs/integrations/PKCE/), and [Microsoft online-meeting eligibility](https://learn.microsoft.com/en-us/graph/api/application-post-onlinemeetings?view=graph-rest-1.0). If a future capability cannot use a secure native flow, record that architecture decision before adding infrastructure. Never hide a confidential secret in the binary.

## Use Google developer tools only where useful

Cloud CLI and Workspace CLI are optional operator tools. They do not replace the app's own OAuth registration or a user's provider consent. No tool connection is implied by these examples.

```text
# After installing gcloud, if project operations need it.
gcloud auth login
gcloud projects describe PROJECT_ID

# After installing gws and configuring a separate operator OAuth client.
gws auth login -s calendar
```

[gws](https://github.com/googleworkspace/cli) is useful for controlled API tests but states that it is not an officially supported Google product. Use a dedicated test calendar and narrow scopes. Google Cloud remote MCP is optional and has separate IAM, API, OAuth, and billing prerequisites.

## Complete public provider approval in phase 10

1. Build the later shared brand website, the app page, and accurate public privacy, support, and applicable terms pages.
2. Verify the domain and configure Google Branding with the actual product identity, monitored support address, public URLs, logo, authorized domains, and developer contact.
3. Check Audience and eligible test users during development. Do not describe a Testing-only flow as public production approval.
4. Review the exact Calendar and Meet scopes in Data Access. Prepare a justification and a working demonstration for each requested sensitive capability.
5. Use the native client and its supported callback. There is no app-auth callback, Web server client, app-user session exchange, or basic app-signup flow.
6. Publish and verify branding and submit scope review where required. Track actual statuses separately. After approval, test a clean production provider connection outside the test list.
7. Check Zoom distribution review and Microsoft tenant consent separately. Removing app login does not remove provider review.

Use the current [Google branding](https://developers.google.com/identity/protocols/oauth2/production-readiness/brand-verification) and [scope-review guidance](https://developers.google.com/identity/protocols/oauth2/production-readiness/sensitive-scope-verification). This approval work stays after the native development flow is proved.

## Prepare the shared website and SEO in phase 10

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

## Read actual Search Console data with GumCLI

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

## Test operational checks without inventing a backend

Use available website and artifact-host health checks, supported Dodo merchant notifications, signed-update checks, and verified support procedures. Confirm any configured alert actually arrives. Native permission and activation failures need local recovery and redacted diagnostics; they do not require silently sending calendar details or keys to a central server.

## What can run while you are away?

During an authorized active run, the agent can build and test native features, prepare provider review material, and exercise sandbox licensing with granted operator access. Credentials do not create an always-running process. Local work needs an awake Mac, and scheduled work needs a configured runner. MFA, agreements, provider decisions, and live actions may still require your involvement.
