# NGM Inventory Build Workflow

This repository remains a static GitHub Pages site. Ruby and ERB generate the inventory-dependent HTML from `data/inventory.json`; no Ruby runs in production.

## Requirements

- Ruby 2.6 or newer
- No third-party gems or npm packages
- Run commands from the repository root

## Daily commands

Run the complete build (generation, validation, deterministic checks, and sold-lifecycle tests):

```bash
ruby scripts/build.rb
```

The individual commands are also available for diagnosis:

```bash
ruby scripts/generate_site.rb
ruby scripts/validate_site.rb
ruby scripts/test_build.rb
```

Preview locally:

```bash
ruby -run -e httpd . -p 4173
```

Then open `http://127.0.0.1:4173/`.

## Add a vehicle

1. Create a unique image folder under `assets/inventory/`.
2. Add ordered JPEG filenames to the new record's `photographs` array.
3. Generate a stable VIN-based slug:

   ```bash
   ruby scripts/suggest_slug.rb 2024 BMW X5 xDrive40i 5UXCR6C08R9S12345
   ```

4. Add the record to `data/inventory.json` with `slugPolicy` set to `vin`.
5. Enter only verified specifications. Use `null` or an empty array for unknown service history, colors, features, or options. Do not infer equipment from photographs.
6. Run `ruby scripts/build.rb`.

The three current VDPs use `slugPolicy: preserved`. Their slugs are locked by `data/site.json` and must never be assigned to another VIN.

Only fields accepted by the validator may appear in a public vehicle record. Never paste a raw DealerCenter export into this repository. See `docs/dealercenter-integration-plan.md` before building an importer.

## Update inventory

For a price, mileage, description, feature, or SEO update, edit the corresponding record in `data/inventory.json`, then run:

```bash
ruby scripts/build.rb
```

Never edit generated inventory values directly in `index.html`, category pages, VDP HTML, or `sitemap.xml`; generation will replace those edits.

## Add or reorder photographs

1. Add files beneath the vehicle's `imageDirectory`.
2. List every filename in display order in `photographs`.
3. Optionally increment `imageVersion` to refresh browser caches.
4. Generate and validate.

The first photograph is the homepage, category, Open Graph, and primary structured-data image.

## Mark a vehicle sold

1. Change `availability` from `active` to `sold`.
2. Set `soldDate` to an ISO date such as `2026-12-14`.
3. Keep the verified historical price and mileage.
4. Generate and validate.

The generator removes sold vehicles from active cards, category ItemLists, and `sitemap.xml`. The retained VDP displays Sold, uses `SoldOut` availability, removes purchase and financing CTAs, and links to current inventory.

Retain a useful sold page for 6-12 months when it has impressions, links, or buyer value. GitHub Pages cannot emit native per-page 301 or 410 responses. Any later URL removal or redirect needs a hosting/CDN capability or an approved replacement-page policy; JavaScript and meta refresh are not HTTP redirects.

## Rollback

Before deployment, review the branch diff and keep a known-good commit. To undo an uncommitted inventory edit, restore only the files intentionally changed, then regenerate. To roll back a deployed release, redeploy/revert the last known-good commit in GitHub rather than manually editing generated HTML.

Do not change `CNAME`, DNS, or the production branch as part of routine inventory updates.
