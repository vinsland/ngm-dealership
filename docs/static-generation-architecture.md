# Static Generation Architecture

## Source of truth

- `data/inventory.json`: vehicle records, persistent URLs, status, verified details, photographs, and SEO metadata.
- `data/site.json`: domain, dealership identity, locked legacy URL mappings, and static sitemap URLs.
- `templates/`: ERB source for the homepage, VDPs, category pages, and sitemap.

## Generated files

- `index.html`
- `inventory/*/index.html` for records in the inventory data source
- `used-cars-los-angeles/index.html`
- `used-suvs-los-angeles/index.html`
- `sitemap.xml`

The hybrid landing page remains manually managed and `noindex`; Phase 2 does not generate, delete, redirect, or add it to the sitemap. `financing.html`, CSS, JavaScript behavior embedded in the homepage template, forms, `robots.txt`, and `CNAME` remain unchanged.

## Build behavior

The generator loads and price-sorts active inventory, then emits crawlable cards and VDP anchors in initial HTML. JavaScript progressively enhances filtering, galleries, modals, and swipe behavior. Active inventory feeds homepage and category ItemLists. Every VDP receives Vehicle, Offer, and BreadcrumbList JSON-LD.

Future records use VIN-based slugs and explicit `slugPolicy: vin`. Existing indexed slugs use `slugPolicy: preserved` and are validated against immutable mappings.

## Validation gates

`scripts/build.rb` is the release gate. It generates the site and fails if validation or lifecycle tests fail. `scripts/validate_site.rb` checks invalid or duplicate VINs, stock numbers, IDs, or URLs; missing fields/images/pages; changed legacy mappings; inconsistent price/mileage/canonical/schema; broken internal links; active/sold leakage; sitemap drift; invalid JSON-LD; and non-deterministic generation.

## Deployment preparation

Phase 2 does not deploy. After review, deployment should be a pull request from the development branch, a clean CI build and validation run, visual review, then a normal GitHub Pages release. The prior production commit is the rollback point.

## Risks

- Editing generated HTML instead of JSON creates changes that disappear on the next build.
- Renaming locked slugs loses accumulated search signals and creates broken links.
- Incorrect status may expose a sold vehicle as available or hide active inventory.
- Incorrect JSON data propagates consistently to every page and schema block, so validation and human review are both required.
- GitHub Pages provides no native dynamic inventory, server redirects, or 410 responses.
