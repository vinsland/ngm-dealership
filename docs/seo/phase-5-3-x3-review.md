# Phase 5.3: BMW X3 model page

- URL and canonical: https://ngm.fndmycar.com/used-bmw-x3-los-angeles/
- Title: Used BMW X3 for Sale in Los Angeles | NGM
- H1: Used BMW X3 for Sale in Los Angeles
- Description: Explore pre-owned BMW X3 SUVs at New Generation Motors in North Hollywood, Los Angeles. View available vehicles and schedule a test drive.

The X3 page owns used X3 shopping and compact-SUV fit. Used BMW owns
make-wide inventory; Used SUVs owns the body style; X7 owns three-row X7
comparison; individual VDPs own current vehicle offers. North Hollywood is
the only dealer location named. Encino and the Valley are visitor origins.
Year, trim, price, mileage and documented equipment come from inventory.
No package, exact seating configuration or service history is inferred.
The drivetrain distinction is scoped to the 2020 30i variants.

The shared model inventory partial uses the same card builder for X3 and X7.
One active vehicle gets a details section; multiple get a comparison. At
zero stock, keep the URL indexable and display an honest empty state, other
BMW inventory and contact links. Sold vehicles never appear in the listing
cards or ItemList. Review prolonged gaps after 60 and 90 days rather than
automatically redirecting or toggling indexation.

QA: complete site build, 0/1/2 X3 lifecycle fixtures, X7 lifecycle, feed
validation and At-Home tests passed. Initial HTML contained one current X3
card. Chromium at 390 and 1440 px passed layout, image, store-query VDP and
local view-item checks. Four mocked test-drive/inquiry submissions retained
vehicle and intent without duplicate lead events. External traffic was
blocked during browser QA. Generated feed bytes matched the live feed.
Actual analytics delivery and search impact are not verified.

Rollback: close the PR before release. After an approved release, revert
the merge through a new PR, regenerate with then-current inventory, and
verify the sitemap, inbound links, VDPs and feed. Do not restore stale stock.
