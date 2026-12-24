# Phase 5.1 review: existing page differentiation

Baseline: production main `675edc1280e8d063fd449aaca4f07ffc8e702584`.
No new URLs, metadata changes to inventory detail pages, or deployments.

| Page | Keyword ownership | Before → after |
|---|---|---|
| Home | NGM, independent used car dealership North Hollywood, used BMW dealership North Hollywood, used cars North Hollywood | General premium-inventory H1 → “Independent Used Car Dealership in North Hollywood.” Dealer specialization and appointment guidance by the existing map and phone; corrects the outdated sedan reference. |
| Used Cars | Used cars for sale in Los Angeles, budget, ownership and condition | Generic European inventory overview → budgeting, included fee, history report limitations and checking condition at a test drive. |
| Used SUVs | Used SUVs in Los Angeles, luxury SUVs, seating and cargo | Generic feature comparison → compact vs. full-size, row configuration and a practical cargo/parking checklist. |
| Used BMW | Used BMW for sale in Los Angeles, pre-owned BMW X3 and X7 | One short model comparison → separate X7 and X3 sections, service questions and links to matching active units. |

Existing titles and category H1s remain unchanged; the homepage H1 and all
four meta descriptions change. The PR diff shows the exact before and after
copy and metadata. `#bmw-x7` and `#bmw-x3` are in-page anchors, not new indexable
URLs. Links are generated from active BMW records with an exact base-model match.
All three category lists still show the same three vehicles today; their
distinct content, not manufactured inventory differences, separates buyer intent.

The SUV seating and cargo figures describe model-year configurations, not
verified optional equipment on a specific used unit. See [2020 X3
specifications](https://www.edmunds.com/bmw/x3/2020/suv/st-401786925/features-specs/)
and [2020 X7 specifications](https://www.edmunds.com/bmw/x7/2020/st-401797270/features-specs/).
Customers should confirm the specific X7's seating arrangement before visiting.
Nearby areas are visitor origins, not dealer locations or service guarantees.

## Validation

- Complete Ruby build, feed and sold-lifecycle tests, and At-Home tests passed.
- Four affected live and preview URLs returned HTTP 200; titles, canonicals
  and robots directives matched the baseline. Three VDP links remained in the
  initial HTML of each page. XML feed, sitemap and robots matched live bytes.
- Chromium at 390 and 1440 px: four layouts with no horizontal overflow;
  category impressions produced no local view_item. Each store-query VDP
  produced one view_item. Twelve mocked inquiry/test-drive submissions retained
  vehicle and intent, with one generate_lead each and no synthetic name in the
  dataLayer. External requests blocked; live analytics delivery not tested.

## Rollback

Before approval, close the PR. After a future approved deployment, revert its
merge through a new PR, regenerate with current inventory, and recheck canonical
paths, the feed, links and lead attribution. Do not restore stale stock or prices.
