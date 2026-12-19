# Clove development skills

Installed on 23 November 2026 inside this repository at `.agents/skills/`.

There are 121 unique skill packages: 58 from pstack and 63 Swift, Apple-platform, and supporting packages. All 35 primary entries in the supplied Swift Agent Skills catalog have a recorded resolution. One Figma-to-SwiftUI entry remains link-only because its repository has no verified license declaration.

The [full inventory](installed.md) links every installed `SKILL.md`. The [catalog record](../../.agents/catalog.json) maps each catalog link to its installed skills or exclusion. The [lock file](../../.agents/skills.lock.json) records source revisions, notices, file hashes, supporting documents, and excluded nested duplicates.

## What was installed

| Supplied source | Result |
| --- | --- |
| [pstack](https://github.com/backnotprop/pstack) | All 58 top-level skills, their package resources, and referenced pstack guides and agent definitions. |
| [Swift Agent Skills](https://github.com/twostraws/swift-agent-skills) | Catalog and license preserved as source documentation. Its actual linked packages are installed where verified. No fake skill was created for the catalog. |
| [SwiftUI Agent Skill](https://github.com/twostraws/swiftui-agent-skill) | SwiftUI Pro with its complete references and notices. The catalog's repeated link resolves to the same installed package. |

The linked packages cover Swift API design, concurrency, testing, UI patterns, refactoring, performance, accessibility, architecture, security, formatting, focus, observability, App Intents, storage frameworks, widgets, UI writing, and later store tooling. Two additional native Mac references come from the listed Dimillian source.

Source files were checked against the Git blob hashes at each pinned revision before installation. Instruction bodies were preserved. The installer removed two nested alternative skill copies to prevent duplicate discovery and added upstream license files to packages where needed.

The source notices and readmes are under `.agents/sources/`. Pstack's shared guides and agent-definition documents are preserved under `.agents/` so its relative references resolve. Those files are supporting material. No global model configuration, custom agent registration, hook, schedule, or external CLI workflow was activated.

## Use the relevant skills for each task

Read the selected skill's `SKILL.md` before applying it. Use its references as the task needs them. Loading every instruction body into every coding turn would mix unrelated platform and workflow guidance.

| Work | Start with |
| --- | --- |
| SwiftUI views, state, layout, and accessibility | [swiftui-pro](../../.agents/skills/swiftui-pro/SKILL.md) |
| Native menu-bar behavior | [macos-menubar-tuist-app](../../.agents/skills/macos-menubar-tuist-app/SKILL.md), using applicable AppKit and interaction guidance. |
| Native packaging reference | [macos-spm-app-packaging](../../.agents/skills/macos-spm-app-packaging/SKILL.md) |
| Async work and provider refreshes | [swift-concurrency-pro](../../.agents/skills/swift-concurrency-pro/SKILL.md) |
| Meaningful Swift tests | [swift-testing-pro](../../.agents/skills/swift-testing-pro/SKILL.md) |
| Swift API shape | [swift-api-design-guidelines-skill](../../.agents/skills/swift-api-design-guidelines-skill/SKILL.md) |
| macOS accessibility | [appkit-accessibility-auditor](../../.agents/skills/appkit-accessibility-auditor/SKILL.md), [swiftui-accessibility-auditor](../../.agents/skills/swiftui-accessibility-auditor/SKILL.md) |
| Keychain, tokens, and sensitive local data | [swift-security-expert](../../.agents/skills/swift-security-expert/SKILL.md) |
| SwiftUI responsiveness | [swiftui-performance-audit](../../.agents/skills/swiftui-performance-audit/SKILL.md) |
| Architecture decisions | [swift-architecture-skill](../../.agents/skills/swift-architecture-skill/SKILL.md), [architect](../../.agents/skills/architect/SKILL.md) when appropriate. |
| Clear UI text | [writing-for-interfaces](../../.agents/skills/writing-for-interfaces/SKILL.md) |

Pstack's other workflows are available when appropriate to an authorized task. Installing them does not invoke them or change model choices.

The app remains a native menu-bar app with the approved violet design, local SQLite, Keychain, UserDefaults, and Dodo license keys. iOS-only examples, newer OS APIs, SwiftData and Core Data suggestions, and alternate build-system examples do not override those decisions. Keep availability checks for the proposed macOS 14 baseline.

App Store and distribution packages are reserved for the later release work. Paid ads are outside the organic-growth plan. Skill installation does not authorize a store submission, transaction, ad campaign, remote message, or provider change.

## Verify the installation

The local verification environment already exists under ignored `build/skill-install/venv/`. Run:

```bash
build/skill-install/venv/bin/python scripts/verify_skills.py
python3 scripts/verify_phase00.py
```

For a fresh checkout, prepare that local environment first:

```bash
python3 -m venv build/skill-install/venv
build/skill-install/venv/bin/python -m pip install -r scripts/skill-verification-requirements.txt
```

The [verification report](verification.json) covers YAML parsing, skill names and descriptions, duplicate discovery, immutable source pins, license files, checksums, local links from `SKILL.md`, catalog coverage, and the Phase 01 boundary. No third-party skill script is executed.

Upstream frontmatter extensions are preserved, including pstack's invocation flags and author metadata. The verifier checks the shared skill format without rejecting harmless publisher-specific fields. Unsupported host-specific fields may be ignored.

This verifies the installed package structure and file integrity. It does not guarantee the quality of every recommendation or establish runtime compatibility of external tools, APIs, model roles, or provider-specific workflows. Check those when a future task actually uses them.

Phase 00 remains complete. Phase 01 has not started. The approved specification and design snapshot remain unchanged.

After authorized app implementation has started, use the explicit inventory mode. It validates the same file hashes, package metadata, and local links without applying the original installation-only rule that Phase 01 must be untouched:

```sh
build/skill-install/venv/bin/python scripts/verify_skills.py --inventory-only
```

The phase verifier separately enforces the currently authorized implementation boundary. The default skill-verification command retains its original installation-only gate.
