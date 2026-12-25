# Phase 5.5 visual review

Baseline: `c641df6ec6dcf02f3fc4db3adc54fddbe7bebdf4`, the production rollback of Phase 5.4.1. This PR retains Phase 5.3 and does not restore the image pipeline.

## Changes

- Homepage template: compact header and carousel, landscape photos, visible listing action, no inline sizing dependency for the inventory card image wrapper. Dealer benefits follow the grid. On short screens the first listing is in the carousel, not the separate grid.
- Shared category styles and ERB templates: smaller headings and spacing, inventory immediately below the introduction heading, longer copy below inventory. The card link has a visible View details label and the included-fee notice. Existing model-page disclosure text remains near the grid.
- X3 introduction: corrected both erroneous X7 references.
- VDP CSS: smaller heading and breadcrumb footprint, tighter spacing around the existing JPEG and test-drive button. Financing changes are limited to typography and spacing.

## Acceptance matrix

Local Chromium on the rollback and proposed builds, clean and UTM URLs, at 360×640, 390×844, 430×932, 768×1024, 1024×768, 1280×720, 1440×900 and 1920×1080. Twelve pages per build (ten canonicals plus hybrid and at-home preview). Initial viewport captures were made at scroll offset zero; separate full-page captures followed. External requests and submissions were blocked.

All **144 inventory viewport/URL combinations** in the candidate show the whole first photo, price, and primary action. Measured horizontal overflow, inventory image aspect-ratio violations, and card/CTA clipping were all zero. The controlled Chromium matrix does not establish cross-browser equivalence.

First listing top, in CSS px from document top:

| Page | 360×640 before → after | 1440×900 before → after |
|---|---:|---:|
| Homepage carousel | 205 → 198 | 254 → 121 |
| Used Cars | 922 → 225 | 809 → 259 |
| Used SUVs | 948 → 225 | 834 → 259 |
| Used BMW | 998 → 243 | 865 → 259 |
| BMW X3 and X7 | 1124 → 243 | 868 → 259 |

On 360×640 the homepage hero as a whole grows from 552 to 846 px because supporting copy and links remain visible after the carousel rather than being hidden. The separate grid begins at 1226 px (previously 1174 px); Browse Inventory links directly to it. On 1440×900 the hero shrinks from 681 to 569 px and the grid moves from 1129 to 808 px.

## Regression and rollback

Ruby build, site/tag validation, inventory lifecycle and feed tests passed. All three homepage modals were exercised at 390 and 1440 px: original fullscreen JPEG, both lead-intent actions, correct vehicle selection, and no duplicate `view_item`. No real lead or analytics upload. Sitemap, robots, inventory data, original assets, and the feed are byte-identical to baseline. Feed SHA-256: `9e3a774dafa0650c9549e318e16b8e63e2359c78ef7f62168e0cf58315f490b2`.

For review, use the separately supplied screenshot archive and the four CSVs (before/after, two viewport groups each). They're not published with the website. CSV positions are first-card top on categories, first carousel card on home, and listing block top on VDPs; VDP hero height measures the listing intro. Photo dimensions and visibility are recorded separately.

No deployment is authorized. Before deployment, rollback means closing the draft. After a separately approved release, revert only the Phase 5.5 merge via a rollback PR and verify Pages, ten sitemap URLs, and the original feed checksum.
