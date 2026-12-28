# Source-license register

## Native preview 0.2.1 (4)

On 28 December 2026 the owner confirmed the violet seven-ring icon was original artwork created specifically for Morrow. The app uses the same geometry in its [monochrome menu-bar mark](../Sources/Morrow/Design/Assets.xcassets/MorrowMark.imageset/MorrowMark.svg). The signed preview includes the AppAuth and Sparkle notices. The app remains proprietary.

## Phase 00 research

Checked against the pinned reference revisions on 23 November 2026. The approved design and research snapshot is preserved byte for byte under `docs/spec/`.

No reference app's implementation code, icon, or branding was copied in Phase 00. The local license snapshots document the research inputs. They do not license unrelated files in this repository.

| Source | Audited revision | License and preserved evidence | Current use |
| --- | --- | --- | --- |
| [MeetPaw](https://github.com/meetnazreen/meetpaw) | `3ad513107c24bd43f97191fbaa931cbbad694f04` | MIT, [pinned upstream license](https://github.com/meetnazreen/meetpaw/blob/3ad513107c24bd43f97191fbaa931cbbad694f04/LICENSE), [snapshot](reference-licenses/MeetPaw-LICENSE.txt). | Research reference. |
| [MeetingBar](https://github.com/leits/MeetingBar) | `c8deee4907933883ba2bd08f5f425844d5611efd` | Apache-2.0, [pinned upstream license](https://github.com/leits/MeetingBar/blob/c8deee4907933883ba2bd08f5f425844d5611efd/LICENSE), [snapshot](reference-licenses/MeetingBar-LICENSE.txt). | Research reference. |
| [Calendr](https://github.com/pakerwreah/Calendr) | `aaabf76d8161d979918ee535432ee0c4b3d17808` | MIT, [pinned upstream license](https://github.com/pakerwreah/Calendr/blob/aaabf76d8161d979918ee535432ee0c4b3d17808/LICENSE), [snapshot](reference-licenses/Calendr-LICENSE.txt). | Research reference. |
| [Itsycal](https://github.com/sfsam/Itsycal) | `287576c50d81574b465039119acad3fca2a5d9da` | MIT, [pinned upstream license](https://github.com/sfsam/Itsycal/blob/287576c50d81574b465039119acad3fca2a5d9da/LICENSE.txt), [snapshot](reference-licenses/Itsycal-LICENSE.txt). | Research reference. |
| [Punctual](https://github.com/Chykalophia/Punctual) | `3c3b6d50150b236d806596f192658c601743d107` | Apache-2.0, [license snapshot](reference-licenses/Punctual-LICENSE.txt) and [upstream NOTICE snapshot](reference-licenses/Punctual-NOTICE.txt). | Research reference. Upstream MeetingBar provenance is retained in NOTICE. |
| Lucide 1.17.0 | Existing approved prototype dependency. | ISC with MIT terms for Feather-derived icons. [Full bundled notices](spec/design/vendor/lucide-LICENSE.txt). | Actual JavaScript dependency in the documentation prototype only. No native-app dependency has been chosen. |

The [machine-readable register](source-license-register.json) records source URLs and snapshot hashes. The spec manifest separately verifies the approved design package, including its vendored icons and notices.

## Requirements when code is reused later

Before copying implementation code, check the license at the exact selected revision and any file-specific notices. Record copied files, modifications, upstream source, and release notice obligations. Preserve copyright, license, attribution, and applicable NOTICE material. Do not copy a commercial reference's assets or assume that its branding is licensed with its code.

The BSD, MIT, ISC, or Apache permissions of one dependency do not assign a license to our app. No project-wide open-source license has been selected in Phase 00. App Store approval remains a separate question from source-code reuse permission.

## Development skill packages

The later skill-library installation is recorded separately in the [skill catalog](skills/README.md). That register includes the source pins, license notices, unchanged instruction files, and the one link-only entry without a license declaration. Vendored skill examples are development references. No reference-app implementation or native app phase has been added.
