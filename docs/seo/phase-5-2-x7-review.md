# Phase 5.2: BMW X7 inventory pilot

Baseline: production `08880916a53daae230abc3eed670eecfbf92ce4a`.

- URL and canonical: https://ngm.fndmycar.com/used-bmw-x7-los-angeles/
- Title: Used BMW X7 for Sale in Los Angeles | NGM
- H1: Used BMW X7 for Sale in Los Angeles
- Description: Shop pre-owned BMW X7 SUVs at New Generation Motors in North Hollywood, Los Angeles. Compare available vehicles and schedule a test drive.

The model page owns used and pre-owned X7 shopping in Los Angeles. Year and
trim come from current inventory; no unverified M Sport claim. The keyword CSV
contains repeated rows from separate exports; do not sum them or assume the
reported counts are North Hollywood search volume. The homepage remains the
dealer destination, Cars the general inventory, SUVs the body-style page,
BMW the make page, and each VDP the individual offer. Nearby cities are
visitor origins, not branches. No other page or existing metadata was added or
retargeted.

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
