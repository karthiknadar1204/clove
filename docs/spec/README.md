# Morrow Markdown planning package

Start with [Morrow-Complete-Spec.md](Morrow-Complete-Spec.md). It contains the full app context, current decisions, detailed specifications for all 13 phases, all 64 approved screens, Google approval, payments, service access, alerts, and SEO.

- Import the master file if you want one note.
- Keep `assets/` beside it for the screenshots.
- Import `phases/` as separate notes if you prefer one note per implementation phase.
- `Service-Access-and-SEO.md` is the standalone setup guide.
- `App-Review-and-Differentiation.md` preserves review guidance and the proposed positioning discussion within the approved feature scope.
- Website plan: one shared brand domain with separate app pages, implemented later in Phase 10 after the native app works. Domain and App Store work do not block the native foundation.
- `references/Research-Archive.md` preserves the full source analysis. Its earlier green palette and rollout order are historical.
- Open `design/Approved-Menu-Bar-Prototype.html` in a browser for the approved interactive reference. It contains fictional data and simulated actions.
- The prototype bundles Lucide 1.17.0 for its existing icons. The upstream license is preserved in `design/vendor/lucide-LICENSE.txt`.
- `references/plan.json` and `references/screen-map.json` preserve the structured source material.

No application code, live merchant change, cloud database, app-login service, or deployment was created. The current architecture uses Dodo-managed license keys and local app storage. Commercial-policy proposals remain visibly undecided.

Regenerate from the original workspace with `python3 work/meeting-app-plan/export_markdown.py`.
