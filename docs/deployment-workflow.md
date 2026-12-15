# Build, Deployment, and Rollback

## Current manual release

1. Start from the reviewed `seo-improvements-phase2` branch/worktree.
2. Run `ruby scripts/build.rb` and `git diff --check`.
3. Start `ruby -run -e httpd . -p 4173` and review the URLs listed in `docs/phase2-qa-report.md`.
4. Confirm `git diff -- CNAME robots.txt used-hybrid-cars-los-angeles/index.html` is empty.
5. Commit source and generated files on the development branch.
6. Open a pull request to `main`; do not bypass review.
7. Confirm CI/build checks and review the generated diff.
8. Merge only with explicit deployment approval. GitHub Pages continues using its existing source and CNAME.
9. After Pages finishes, repeat HTTP, canonical, sitemap, form-action, and mobile smoke checks.

## Rollback

1. Identify the approved pre-release commit and the release merge commit.
2. Create a rollback branch from current `main`.
3. Run `git revert <release-merge-commit>` (use `-m 1` for a merge commit when appropriate).
4. Run the build and validation suite.
5. Open and approve a rollback PR; merge it to let the existing GitHub Pages mechanism republish.
6. Verify all seven URLs and sitemap after publication.

Do not rewrite public history, change DNS/CNAME, or simulate redirects with JavaScript/meta refresh.

## Proposed GitHub Actions workflow (not activated)

- Trigger on pull requests touching `data/`, `templates/`, `scripts/`, inventory assets, or generated pages.
- Install the pinned Ruby version with `ruby/setup-ruby`.
- Run `ruby scripts/build.rb`, `git diff --exit-code` to ensure generated output is committed, and link/browser smoke tests.
- Upload QA screenshots/reports as temporary artifacts.
- Require branch protection and human approval.
- After merge, leave deployment to the existing GitHub Pages mechanism or add a separately approved Pages action later.
- Store any future importer/GitHub App credentials in encrypted repository/environment secrets, never repository files.

The site remains manually buildable even if Actions is unavailable.
