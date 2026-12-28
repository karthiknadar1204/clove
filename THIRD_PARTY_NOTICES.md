# Third-party notices

The documentation prototype includes Lucide 1.17.0. Its ISC license and the MIT notices for Feather-derived icons are preserved in [the bundled license file](docs/spec/design/vendor/lucide-LICENSE.txt).

The reference apps have not been copied into an application. Their pinned license and notice snapshots are listed in [the source-license register](docs/source-license-register.md). These snapshots retain their own terms and do not assign a license to the rest of the repository.

## Agent skill libraries

The repository-local skill packages retain the upstream licenses and notices in each installed package and under `.agents/sources/`. The [skill catalog](docs/skills/README.md) and [lock file](.agents/skills.lock.json) record the source repositories, revisions, and file checksums. These packages are development guidance and examples, not selected dependencies of a shipping native application.

## AppAuth native OAuth

Phase 03 uses [OpenID Foundation AppAuth-iOS 3.0.0](https://github.com/openid/AppAuth-iOS/releases/tag/3.0.0), pinned through Swift Package Manager. Its Apache 2.0 license is preserved in [docs/phase-03/AppAuth-LICENSE.txt](docs/phase-03/AppAuth-LICENSE.txt). The upstream source retains its copyright notices and privacy manifests. The application uses the SDK for native OAuth; its example UI, credential logging, and UserDefaults token persistence were not copied.

## Sparkle

Morrow uses [Sparkle 2.11.0](https://github.com/sparkle-project/Sparkle/releases/tag/2.11.0) for signed updates. The application includes [Sparkle and component license notices](Sources/Morrow/Updates/Sparkle-LICENSE.txt).
