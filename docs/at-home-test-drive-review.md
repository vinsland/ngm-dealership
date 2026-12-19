# At-Home Test Drive v1 review

Run `ruby scripts/preview_at_home.rb` and open
`http://127.0.0.1:4180/at-home-test-drive-los-angeles/`. Use fictional details and select a
simulated route. `PORT` optionally overrides 4180. Run `ruby scripts/build.rb` and
`ruby scripts/test_at_home.rb` for validation. The loopback preview writes into a temporary
directory, sets noindex and no-store headers, and blocks third-party scripts, connections
and native form submission via CSP. Do not expose it through a tunnel. The normal build
renders an unlinked, noindex visual preview with disabled controls and no form, mock
client, or analytics scripts. The existing sitemap is unchanged.

## Implemented versus simulated

The review generates a single landing page, homepage section, and links from active
vehicle pages and inventory modals. The progressive form uses active inventory IDs and
never places address/contact fields in URLs, storage, or analytics. Address checks
and request acceptances are simulated; this server never talks to Maps or Formspree.
It is disposable, in-memory, loopback-only, and not a production Worker.

| Review API | Contract |
| --- | --- |
| POST /review-api/check | JSON street, unit, city, state, ZIP and scenario. Returns zone, unrounded meters, standard fee or null, simulated flag, and an opaque short-lived token for standard, extended or manual. |
| POST /review-api/submit | JSON token, same address, inventory ID, contact fields, optional notes, date/time preferences and terms. Checks current inventory and expiry, consumes token on simulated acceptance, returns zone and request ID. Client zone and fee are ignored. |

For production, use a dedicated Worker endpoint and secret storage. Resolve the destination
with Address Validation or geocoding, require clarification on ambiguous results, and obtain
a Routes API DRIVE route from the dealership. Adopt a consistent default recommended route
with no alternative routes requested; review toll and route preferences before launch.
Classify the returned distanceMeters before display rounding (16093.44 and 32186.88 inclusive).
Load Places Autocomplete only when needed; restrict any browser key to the correct site and
API. Keep server keys and provider billing off until approved.

Use a short-lived opaque token backed by server storage or a signed equivalent that binds
normalized address, zone, price and expiry. Revalidate active stock and all request fields
server-side. Enforce request size, origin allowlist, quotas/rate limits and abuse checks;
CORS is not authentication. Use durable idempotency records, per-request IDs and an outcome
lookup to resolve timeouts without replaying a submission. Review server trusts only its
own token state; it does not implement durable idempotency or production abuse controls.

Forward validated requests only through the backend to a separately protected Formspree
integration. The existing public endpoint cannot enforce the Worker boundary; do not
classify direct posts as verified service requests. Forward canonical vehicle facts, customer
contact, verified address and distance, zone/fee or quote status, preferences, consent and
server timestamp. Use distinct subjects for standard, custom quote and manual address review.
Confirm acceptance with the provider response contract before returning success; never echo
the provider payload. Confirm access controls and provider configuration before launch.

## Analytics and privacy

Verified standard/extended acceptance emits one generate_lead with lead_type=test_drive,
test_drive_type=at_home, service_zone and public inventory fields. Extended is a quote
inquiry, not an appointment. Manual acceptance emits no primary event. Existing dealership
test drives add test_drive_type=dealership; unrelated leads omit it and clear stale fields.
No revenue or payment event is sent.

In existing GTM, add Data Layer Variables DLV - test_drive_type and DLV - service_zone
(keys test_drive_type and service_zone); map both on the existing GA4 generate_lead tag
only when populated. Register event-scoped custom dimensions with those parameter names.
Keep existing lead filters and derived test_drive_request behavior. If creating a future
at_home_test_drive_request derived event, match generate_lead plus test_drive_type=at_home
and do not optimize both that event and its parent as Primary Ads conversions.

Browser sends address to backend by POST; backend sends necessary destination data to the
address/route provider and validated lead data to Formspree. Update privacy disclosures for
these processors, purpose, retention and access. Suppress bodies, addresses, coordinates
and raw provider responses from logs; set short token retention and document deletion.
Exclude this route from Clarity until masking of fields, suggestions, summary and confirmation
is independently verified. Preserve financing exclusion. No enhanced conversions or
automatic form/user-data collection.

## Launch gates and rollback

- Owner/legal approval: purchase credit, fees, extended quotes, cancellations, refunds,
  insurance and license eligibility. Review copy is provisional and no payment is collected.
- Approve restricted provider credentials, budgets and quotas. Planning estimate: one
  address verification plus one route per completed check; acceptance may require another
  verification if expired. Autocomplete adds session-dependent usage. No prices assumed;
  verify current SKU rates and estimate monthly cost from actual projected check volume.
- Deploy and validate real endpoints, abuse controls, idempotency and Formspree acceptance.
  Test consent, Clarity exclusion, QA with authorized leads, then separately approve public
  enablement, self-canonical indexability and sitemap integration. Do not deploy mock mode.
- Review rollback: close the PR and stop the loopback server. Any eventual production release
  should be revertible by PR; turn off the service endpoint, preserve existing dealership
  forms and URLs, and verify sitemap, active inventory and analytics contracts after revert.
