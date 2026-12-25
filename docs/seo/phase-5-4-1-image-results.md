# Phase 5.4.1 image delivery QA

Baseline: main `bb531017`. Comparison: local HTTP, Chrome via Playwright,
fresh browser context per navigation, external requests blocked, native
lazy loading, reduced motion, device scale 1, no network throttling.
Initial sample after page load plus 450 ms. Total after scrolling the page
before opening fullscreen. Bytes include browser-reported image transfer
overhead. One run per page/viewport; LCP and CLS are lab readings, not field
data or representative of real connections.

| Page / width | Initial requests / bytes, before → after | Scrolled requests / bytes, before → after | LCP ms |
| --- | --- | --- | --- |
| Homepage 390 | 3 / 2,969,314 → 3 / 157,648 | 3 / 2,969,314 → 3 / 157,648 | 172 → 124 |
| Homepage 1440 | 3 / 2,969,314 → 6 / 574,904 | 3 / 2,969,314 → 6 / 574,904 | 340 → 132 |
| Used BMW 390 | 3 / 2,969,314 → 1 / 53,082 | 3 / 2,969,314 → 3 / 157,648 | 60 → 64 |
| Used BMW 1440 | 3 / 2,969,314 → 3 / 157,648 | 3 / 2,969,314 → 3 / 157,648 | 96 → 52 |
| X7 model 390 | 2 / 1,905,151 → 1 / 53,082 | 2 / 1,905,151 → 2 / 102,358 | 52 → 92 |
| X7 model 1440 | 2 / 1,905,151 → 2 / 102,358 | 2 / 1,905,151 → 2 / 102,358 | 56 → 64 |
| Black X3 390 | 6 / 5,204,731 → 6 / 280,608 | 20 / 14,556,252 → 20 / 768,326 | 88 → 76 |
| Black X3 1440 | 16 / 12,445,299 → 16 / 766,264 | 20 / 14,556,252 → 20 / 863,156 | 80 → 68 |
| Black X7 390 | 6 / 5,332,748 → 6 / 282,554 | 20 / 14,750,544 → 20 / 690,714 | 72 → 52 |
| Black X7 1440 | 16 / 12,213,012 → 16 / 663,148 | 20 / 14,750,544 → 20 / 773,920 | 72 → 76 |
| White X7 390 | 4 / 3,797,155 → 4 / 191,538 | 20 / 15,980,794 → 20 / 750,960 | 76 → 68 |
| White X7 1440 | 16 / 13,141,940 → 16 / 718,602 | 20 / 15,980,794 → 20 / 832,532 | 76 → 68 |

Observed CLS was 0 in both builds for the sampled pages. Used Cars and Used
SUVs had the same image transfers as Used BMW. Desktop homepage requests
increased because cards and carousel select different sizes; overall bytes
still fell. Fullscreen transfers are excluded: its originals are unchanged.

| Lead asset | Original JPEG bytes | 480 WebP | 800 WebP | 1280 WebP |
| --- | ---: | ---: | ---: | ---: |
| Black X3 | 1,063,863 | 54,990 | 149,820 | 341,960 |
| Black X7 | 949,952 | 52,782 | 135,988 | 297,260 |
| White X7 | 954,599 | 48,976 | 130,548 | 294,088 |

180 display assets from 60 originals, 19,442,188 bytes in the repository.
The original JSON-LD and feed image URLs still resolve to JPEGs; all 33
feed image URLs returned HTTP 200. Live, baseline and candidate feed SHA-256:
`9e3a774dafa0650c9549e318e16b8e63e2359c78ef7f62168e0cf58315f490b2`.

Nine canonical sitemap page URLs remain; only active VDPs receive a lead
image entry. Active passenger vehicles emit a single Product/Car entity
with Brand, automotive properties and the existing Offer and seller.
Sold fixtures remain excluded. Google chooses whether to display photos or
pricing; no organic appearance or real-user performance is guaranteed.
