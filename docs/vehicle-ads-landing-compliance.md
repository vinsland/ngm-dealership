# Vehicle Ads landing-page review

The shared VDP template places dealer identity, model and trim, cash price,
availability, mileage and full VIN together. At mobile widths the vehicle
information appears before the gallery. The footer address and phone CTAs remain.

## Pricing

- [California Veh. Code 11713.1(b)-(d)](https://leginfo.legislature.ca.gov/faces/codes_displaySection.xhtml?lawCode=VEH&sectionNum=11713.1.)
  specifies what can be excluded and provides unabridged disclosure wording for
  dealer webpages displaying prices. That wording is used beside the cash price.
- [California DMV fee guidance](https://www.dmv.ca.gov/portal/handbook/vehicle-industry-registration-procedures-manual-2/collection-and-payment-of-fees-and-penalties/dealers-document-preparation-and-electronic-filing-service-fee/)
  distinguishes document processing and electronic filing from government fees.
- [Google US Vehicle Ads price specification](https://support.google.com/merchants/answer/11192663)
  permits excluding required government charges and fees only. The extra sentence
  clarifies the owner-confirmed terms: no financing or additional dealer charges
  are required at the cash price. No amounts or dealer fees are inferred.

Owner review: confirm the disclosure matches actual contracts and any taxes,
registration, or other government fees collected. If a dealer-imposed mandatory
charge applies, stop and reconcile the advertised cash price with Google policy
before release. Review other price-bearing website pages separately; this PR
only changes the shared vehicle detail page.

## QA checklist

| Listing | 1440 x 900 | 390 x 844 | 360 x 640 |
| --- | --- | --- | --- |
| Black BMW X7 | Pass | Pass | Pass |
| White BMW X7 | Pass | Pass | Pass |
| Black BMW X3 | Pass | Pass | Pass |

All nine local runs checked first-viewport facts and disclosure, no horizontal
overflow, and successful load with the actual store query. Gallery navigation
kept one local view_item. Both vehicle-specific lead intents produced one
generate_lead each per run after a mocked success, including repeated submit
attempts; no synthetic PII entered the dataLayer. External browser network
requests were blocked. Call and financing link targets were checked, not the OS
dialer or live analytics delivery.

## Rollback

Before release, close the PR. After an approved deployment, revert its merge
commit through a new PR and verify the three VDPs and unchanged vehicle feed.
