# Google Vehicle Ads feed (US)

## Release gate

The owner confirmed the sole linked location is New Generation Motors,
6829 Lankershim Blvd, Suite 116, North Hollywood, CA 91605.
The confirmed code is configured in `data/site.json` as a string to preserve
its leading zero. Do not substitute an account ID, stock number, or old location.
Fixture codes are only used in a temporary test directory.
Deployment still requires explicit approval.

## Build and update

1. Update vehicle records in `data/inventory.json`; never edit XML by hand.
2. Run `ruby scripts/build.rb`. Once configured, commit the generated
   `vehicle-feed.xml` alongside the generated site updates in the same release.
3. After an approved release, verify
   `https://ngm.fndmycar.com/vehicle-feed.xml` returns HTTP 200, and sample the
   vehicle links with the store code substituted and the image URLs.
4. Use that URL on the existing US / English / Vehicle Ads-only scheduled
   retrieval source. Review processing diagnostics after the first fetch.
   A 24-hour schedule can lag a listing update; publish sold and price changes
   promptly. Do not use a second feed for the same inventory.

## Attribute mapping

- `id` and `vin`: existing VIN, stable and unique.
- `brand`, `model`, `trim`, `year`, `color`: make, base model, trim, year, and
  exterior color as recorded on the site. Google lists Black and White as
  examples; both match the VDPs. The owner confirmed original OEM finishes;
  exact paint names remain unverified and are not inferred.
- `condition`: used. This generator intentionally rejects other conditions.
- `price` and `mileage`: existing whole-dollar USD cash price and miles. Owner
  confirmed advertised cash prices require no financing or extra dealer
  charges, excluding required government charges and fees.
- `google_product_category`: 916 for the dealership's passenger vehicle inventory.
- `link_template`: the canonical VDP with `?store={store_code}`; the literal
  placeholder is replaced by Google. The site currently serves one store's
  inventory, so the query does not alter the location, price, or canonical.
- `image_link` and up to 10 additional images: existing full-size VDP photos in
  inventory order, using the same versioned HTTPS URLs.
- `vehicle_fulfillment`: in-store, with the verified store code. No online delivery
  claim. Only active records appear; omit the availability field for this
  non-build-to-order inventory. No inferred certification or financing offers.

The existing VDPs show the location in the footer and identify the dealer as
NGM. Confirm Google accepts the location's prominence and the site during its
Vehicle Ads data quality review. Review photo composition, overlays and
vehicle accuracy in Merchant Center; format, dimensions, and HTTP checks are
not a substitute for approval. No campaigns or settings are changed in this PR.

## Official references

- [Vehicle Ads file specification](https://support.google.com/merchants/answer/11192663)
- [Vehicle fulfillment XML](https://support.google.com/merchants/answer/14154094)
- [Store codes](https://support.google.com/merchants/answer/13869896)
- [Vehicle image guidelines](https://support.google.com/merchants/answer/11190670)
- [Activation and website review](https://support.google.com/merchants/answer/15312145)
