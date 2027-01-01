# AGENTS.md

Rules for anyone, human or agent, working in this repo or in a site repo created from it.

## Site rules

- **Always responsive, mobile-first.** Write the small-screen layout first, then add Tailwind breakpoint prefixes (`sm:`, `md:`, `lg:`) for wider screens.
- **Tailwind CSS v4 only.** No other CSS framework, no inline styles, no `<style>` blocks for layout. Styles come from Tailwind classes and `src/input.css`. The compiled `site/assets/css/site.css` is a build output and is gitignored; never commit it.
- **Plain HTML.** No JavaScript frameworks.
- **Contact forms are GoHighLevel (GHL) embeds.** Never build a form, form handler or backend in this repo.
- **One repo and one AWS account per site**, each created from this template.

## Deployment method

- `make plan` and `make apply` manage the AWS infrastructure with Terraform (`infra/terraform/site`). The first run uses `make cert_plan` before `make apply`, so the certificate exists before CloudFront needs it. The state bucket comes first, once per account, with `make bootstrap_plan` and `make bootstrap_apply` (`infra/terraform/bootstrap`).
- `make deploy` runs `make check` (which builds the CSS), syncs `site/` to the site bucket with `aws s3 sync --delete`, and invalidates `/*` on CloudFront.
- `aws s3 sync` skips files that haven't changed. A change to the cache headers alone (`HTML_CACHE`, `ASSET_CACHE` or `ASSET_PATTERNS` in the `Makefile`) does not re-stamp files already in the bucket. Force a re-upload: touch the files before `make deploy`, or run a one-off `aws s3 cp --recursive` with the new `--cache-control`.
- `make dns` only prints the Route 53 commands (`infra/scripts/dns-print.sh`). It makes no Route 53 call. **Rod runs the DNS records by hand in the root account** that holds the DNS zone.
- **Bots never run `make plan` against AWS, never apply, never deploy and never change DNS.** That covers `make bootstrap_plan`, `make bootstrap_apply`, `make cert_plan`, `make plan`, `make apply`, `make deploy` and the commands `make dns` prints. Rod runs every plan, apply and deploy.

## Before pushing

- Run `make check`. There is no CI. It builds the CSS, then runs vnu on the HTML, lychee (offline) on the links, gitleaks on the tree and the git history, and fails if any `*.tfvars` file is tracked.
- **No secrets in the repo**: no keys, tokens, passwords or `.env` files.

## Public template

- `rodjenkins/static-site-template` is **public**. Never commit AWS account IDs, actual bucket names, actual domains, SSO profile names or any other site-specific value to it. Use variables or placeholders. `example.com` is the only domain placeholder.
- Site settings live in `infra/terraform/site/site.tfvars`. Commit only `infra/terraform/site/site.tfvars.example` (placeholders). Each site copies it to `site.tfvars` and fills it in. The filled `site.tfvars` is gitignored and is **never committed**, in the template or in a site's own repo.
- In a site's own repo, replace the `example.com` placeholders in that site's HTML (`site/*.html`), `site/robots.txt` and `site/sitemap.xml` with its domain.
