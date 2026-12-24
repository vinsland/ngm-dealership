# Phase 5.2: BMW X7 inventory pilot

Baseline: production `08880916a53daae230abc3eed670eecfbf92ce4a`.

- URL and canonical: https://ngm.fndmycar.com/used-bmw-x7-los-angeles/
- Title: Used BMW X7 for Sale in Los Angeles | NGM
- H1: Used BMW X7 for Sale in Los Angeles
- Description: Shop pre-owned BMW X7 SUVs at New Generation Motors in North Hollywood, Los Angeles. Compare available vehicles and schedule a test drive.

The model page owns used and pre-owned X7 shopping in Los Angeles. Year and
trim come from current inventory; no unverified M Sport claim. The homepage remains the
dealer destination, Cars the general inventory, SUVs the body-style page,
BMW the make page, and each VDP the individual offer. Nearby cities are
visitor origins, not branches. No other page or existing metadata was added or
retargeted.

## Supporting keyword research

Reviewed the supplied CSV before this revision: 28 rows, 12 distinct queries,
and five named source exports (four dated December 16 and one December 24).
Repeated estimates are observations, not additive demand. The CSV remains
outside the repository and is not a published site asset.

| Buyer intent | Reported monthly estimates | Where it belongs |
| --- | --- | --- |
| Used BMW X7 shopping | 500 each for “used BMW X7” and “BMW X7 used cars”; 50 each for “used BMW X7 for sale,” “pre owned BMW X7” and “buy used BMW X7” | Title/H1, natural hero and current inventory. Do not repeat awkward variants. |
| Local purchase and visit | “used BMW X7 Los Angeles”: 50 on December 16, 10 on December 24; “used BMW X7 for sale near me”: 50 | Existing Los Angeles title and verified North Hollywood visit details; no literal “near me” copy or city pages. |
| Year and trim | 50 each for “2020 BMW X7 for sale,” “used 2020 BMW X7 xDrive40i,” and “BMW X7 xDrive40i for sale” | Live cards, comparison and individual VDP links only when inventory supports them. |
| Price | “used BMW X7 price”: 50 | Actual cash prices, pricing guidance and financing link. Used BMW category links to X7 inventory and cash prices. |
| M Sport package | “BMW X7 M Sport for sale”: 50 | Omitted: current inventory does not verify the package. |

No keyword or estimate cell is blank. The named source files, geographic
targeting, measurement period, and export settings were not supplied, so the
Los Angeles discrepancy cannot be resolved or treated as a trend. No separate
volume data was supplied for nearby cities. No year, trim or package term is
treated as an evergreen stock promise.

The Ruby build generates one page from active BMW X7 records. Zero stock
keeps the page useful, indexable, self-canonical and in the sitemap. One
vehicle gets a details section rather than a comparison. Unknown interiors,
packages, seating arrangements and service records are not inferred. Review
zero stock after 60 and 90 days: retain the page if the guide and expected
inventory still serve buyers; otherwise review noindex or retirement together
with sitemap and link changes. No automatic redirect or index toggle.

QA: Complete build and At-Home tests passed, with 0/1/2 active-X7 fixtures,
sold exclusion, feed tests and GTM installation validation. Both active cards
exist in initial HTML. Same-origin Chromium previews at 390 and 1440 px passed
without horizontal overflow; both store-query VDPs retained one local view
event. Eight mocked test-drive and inquiry submissions retained vehicle and
intent with one lead event per submission. Third-party traffic was blocked.
The production XML feed hash matched the generated file. Search impact and
live analytics delivery are unverified.

Rollback: close the PR before release. After a future approved deployment,
revert the merge through a new PR, rebuild using current inventory, remove
the new sitemap entry and inbound links together, and verify feed parity
and existing VDPs. Do not restore old pricing or availability.
