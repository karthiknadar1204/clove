# Work in this repository

- Make project changes only inside this Clove checkout. Treat sibling projects and the original planning files as read-only inputs.
- Read `docs/phase-status.json`, the current phase record, and `docs/spec/Morrow-Complete-Spec.md` before implementation.
- Complete only the phase the user requests. Verify its acceptance criteria and stop before the next phase. Phase 00 ends before the native shell or Xcode project is created.
- Preserve the approved violet menu-bar design and all 64 screen IDs. The app is not a notch app. The unchanged interactive reference is `docs/spec/design/Approved-Menu-Bar-Prototype.html`.
- Keep Dodo-managed license keys, the $9 one-time price, local SQLite, Keychain, UserDefaults, and calendar/provider connections. Do not introduce Neon, an app account, an app-login service, a custom license server, or server-signed license receipts.
- Provider OAuth is independent of licensing. Never remove calendar/provider authorization because the app has no login.
- The user approved $9 once, no expiry, two active Macs, and 30-day offline grace after a successful check for Phase 05. Read `docs/phase-05/policy-and-architecture.md`. Trial and included update rights remain undecided. Dodo work is test mode only.
- Keep domains, the shared-brand website, public provider approval, SEO, live sales, and App Store work in their later phases.
- Do not add secrets, customer data, private calendar content, tokens, or license keys to Git. Public app IDs are not merchant credentials.
- Preserve source licenses and notices for reused code. The reference apps are research inputs, not permission to copy branding or promise App Review approval.
- `docs/spec/` is the approved input snapshot. Keep it unchanged during Phase 00. Record execution progress outside that directory.
- Verify the actual result for each phase. Mock responses and successful compilation do not establish live provider, licensing, or release behavior.

## Current interaction decision

- Read `docs/phase-02/menu-bar-design-update.md`. The user moved quick forms, search, details, and onboarding into the menu-bar popover. Larger companion windows are reserved for preferences and detailed diagnostics. This supersedes the captured spec on quick-task presentation.

- Read `docs/phase-04/scope-and-architecture.md`. The first version supports Google Meet only. Other conference providers and native meeting-app routes are deferred. Ordinary HTTPS bookmarks remain Open link actions.

## Repository-local skills

- The installed skill library is `.agents/skills/`. Read `docs/skills/README.md` for the catalog, provenance, and verification command. Use these local copies for work in Clove.
- For SwiftUI work, read `.agents/skills/swiftui-pro/SKILL.md`. Load concurrency, testing, accessibility, security, API design, and performance skills when the task uses those areas. Read a selected skill before applying its instructions.
- The native Mac references include `macos-menubar-tuist-app`, `macos-spm-app-packaging`, and `appkit-accessibility-auditor`. They provide guidance. They do not decide the project's build system or change the approved implementation phase.
- Apply platform availability checks. iOS 26 examples, Liquid Glass suggestions, and mobile-only APIs do not override the proposed macOS 14 baseline or approved violet design.
- SwiftData and Core Data skills are available for reference. The approved app continues to use SQLite, Keychain, and UserDefaults.
- Installed pstack workflows, App Store tools, automation packs, and ads guidance do not start operations by being installed. Follow the user's current task and its authorized scope. The organic-growth plan still excludes paid ads.
- Skills are supporting guidance. The user's instructions, approved spec, phase boundary, and host instructions take precedence.
