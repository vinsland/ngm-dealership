# Phase 2.1 QA Report

Date: 2026-12-14

Branch: `seo-improvements-phase2`

Baseline: `origin/main` at `e1edcd0`
Result: **Conditionally release-ready; deployment requires explicit approval and final manual interaction check.**

## Status

| QA category | Status | Evidence |
|---|---|---|
| Repository isolation | PASS | Work is confined to the isolated worktree; no push, merge, deployment, CNAME/DNS change, or original-workspace edit. |
| Build and deterministic output | PASS | `ruby scripts/build.rb`; repeated generated files match byte-for-byte. |
| Inventory validation | PASS | Unique VIN/stock/ID/slug, locked legacy URLs, required fields, images, canonical/schema/content consistency, sitemap and links. |
| Security and escaping | PASS after fix | HTML escaped with CGI; embedded JSON now escapes `<`, `>`, `&`, U+2028 and U+2029. Malicious fixture is covered. |
| Confidential-data controls | PASS after hardening | Explicit vehicle-field and SEO-field allowlists plus sensitive-value checks. Repository scan found no costs, margins, auction credentials, customers, or internal notes in public data. |
| JavaScript/browser compatibility | PARTIAL | Current Chrome rendered all seven pages and query-modal state without JavaScript exceptions. Physical swipe/click automation remains manual, and the pre-existing missing `/favicon.ico` returns 404. |
| Visual regression | PASS | 42 production/local screenshots cover seven indexable URLs at 1440x900, 768x1024 and 390x844. No Phase 2 layout regression observed. |
| SEO regression | PASS after fix | Seven URLs return 200; canonical/title/meta/H1 retained; hybrid remains `noindex,follow`; active cards exist in initial HTML; sitemap has seven intended URLs. |
| Active/sold lifecycle | PASS | Temporary fixtures cover add, same-model/different-VIN, updates, image cover/order, sold, restoration and repeated builds. |
| Forms and integrations | PASS without submission | Formspree endpoint remains `mrededgd`; telephone links and financing page preserved. No real lead was submitted. |
| GitHub Pages compatibility | PASS | Output is static HTML/CSS/JS/XML; Ruby/ERB runs only at build time and uses Ruby 2.6 standard library. |

## Issues found and fixed

1. **Critical: embedded JSON closing-tag injection.** A curated description containing `</script>` could escape JSON-LD. All generated JSON is now encoded with HTML-safe Unicode escapes; regression fixture added.
2. **High: confidential/unknown inventory keys were not rejected.** Added explicit public-field allowlists and sensitive-content detection.
3. **Medium: used-cars metadata and visible copy drifted from production.** Restored the production title/meta/H1, hero copy, actions, inventory heading/copy and footer while retaining generated cards/schema.
4. **Medium: lifecycle coverage was too narrow.** Expanded fixtures to every requested add/update/photo/status/rebuild scenario.

## Browser and visual coverage

Screenshots are stored in `docs/qa-screenshots/` with `production-` and `local-` prefixes. Covered pages:

- `/`
- `/financing.html`
- `/used-cars-los-angeles/`
- `/used-suvs-los-angeles/`
- all three current VDP URLs

Each page was captured at desktop, tablet and mobile sizes. Chrome DOM smoke tests found no `Uncaught`, `SyntaxError`, `TypeError`, `ReferenceError`, image, CSS, or page-route errors. The homepage query state `/?vehicle=bmw-x7-avx7m` opened the modal and retained the root canonical. Server logs revealed only `/favicon.ico` returning 404; production has the same 404.

Known baseline behavior: some 390px headless screenshots show horizontal clipping of long text/buttons. The same clipping exists in production captures and is not introduced by Phase 2. It should be handled as a separate UX task rather than mixed into this architecture release.

Chrome command-line automation cannot perform a trustworthy physical swipe gesture. Before deployment, manually verify:

1. Run `ruby -run -e httpd . -p 4173`.
2. In Chrome/Safari responsive mode at 390x844, swipe the hero vehicle carousel both directions.
3. Open each inventory card, use previous/next gallery controls, open/close full-screen image, and close the modal.
4. Check sticky phone links without placing a call.
5. Open both forms and inspect fields/action without submitting.
6. Repeat navigation at 768x1024 and 1440x900.

## SEO verification

- Indexable sitemap URLs: homepage, financing, used cars, used SUVs, and three VDPs.
- The hybrid page is accessible but remains `noindex,follow` and absent from sitemap.
- Existing VDP paths and canonicals are unchanged and VIN-locked.
- Active VIN, price, mileage and links occur in initial HTML without JavaScript.
- Vehicle/Offer/Breadcrumb JSON-LD matches visible records; category/home ItemLists contain active inventory only.
- Sold fixtures use `SoldOut`, remove purchase/sticky-call CTAs, disappear from active listings and sitemap, and retain an inventory link.
- Query-based modal URLs canonicalize to `/`; they do not create separate sitemap entries or alternate canonicals.

## Remaining limitations

- No Safari/iOS automated run; complete the manual gesture checklist.
- Phase 2.2 added the NGM favicon; the release preview returns HTTP 200 for `/favicon.ico`. Production is unchanged pending approval.
- Phase 2.2 Chrome mobile emulation verified carousel swipe (synthetic touch), gallery controls, telephone links, and Formspree configuration without sending leads. Physical-device swipe remains a manual check.
- No real DealerCenter export has been reviewed, so no importer assumptions are approved.
- Current production images remain unoptimized by design.
- GitHub Pages cannot emit native per-page 301/410 responses.
- Existing 390px overflow/clipping is baseline technical debt, not a Phase 2 regression.

## Release and rollback

Follow `docs/deployment-workflow.md`. Deployment is not authorized by this report. The rollback point is the production commit immediately before the eventual reviewed merge; rollback should use a revert PR and the existing Pages publication mechanism.
