# static-site-template

A GitHub template for a small static website: plain HTML styled with Tailwind CSS v4, served from a private S3 bucket through CloudFront, with the infrastructure in Terraform. Each site gets its own repo, created from this template, and its own AWS account. The rules for working in it are in [AGENTS.md](AGENTS.md).

This template is **public** and contains placeholders only (`example.com`, `<DNS_PROFILE>`). Your site's real settings go in `infra/terraform/site/site.tfvars`, which is gitignored. Keep your own copy of it somewhere safe; it is never committed.

## Layout

| Path | What |
|---|---|
| `site/` | the website: `index.html`, `404.html`, `robots.txt`, `sitemap.xml`, `favicon.svg` |
| `src/input.css` | Tailwind input; builds `site/assets/css/site.css` (gitignored) |
| `.devcontainer/` | the dev container ([README](.devcontainer/README.md)) |
| `infra/terraform/bootstrap/` | state bucket, once per site account ([README](infra/terraform/bootstrap/README.md)) |
| `infra/terraform/site/` | site bucket, CloudFront, certificate ([README](infra/terraform/site/README.md)) |
| `infra/scripts/dns-print.sh` | prints the Route 53 commands for `make dns` |

## Local workflow

1. Open the repo in the dev container (VS Code: **Dev Containers: Reopen in Container**). See [.devcontainer/README.md](.devcontainer/README.md).
2. On start, Caddy serves `site/` on http://localhost:8080, and the Tailwind watcher rebuilds the CSS when you edit `site/` or `src/`.
3. Before pushing, run `make check`. There is no CI.

## New-site checklist

Rod runs every AWS step: each plan, apply and deploy, and the Route 53 commands. Bots never do.

1. Create a repo from this template (**Use this template** on GitHub).
2. Create the site's AWS account and an SSO profile for it.
3. Set `AWS_PROFILE` to that profile in your environment.
4. Copy `infra/terraform/site/site.tfvars.example` to `infra/terraform/site/site.tfvars` and fill in `domain_name`, `aws_region`, `state_bucket_prefix` and `dns_profile`. Keep this file uncommitted.
5. Replace the `example.com` placeholders in `site/` (the HTML, `robots.txt` and `sitemap.xml`) with the site's domain.
6. `make aws_login`
7. `make bootstrap_plan && make bootstrap_apply` (the state bucket).
8. `make init`
9. `make cert_plan && make apply` (the certificate only).
10. `make dns`, then Rod runs the ACM validation commands it prints in the root account.
11. `make plan && make apply` (waits for the certificate to be issued, then builds the rest).
12. `make dns`, then Rod runs the alias commands it prints.
13. `make deploy`
14. Check `https://www.<domain>/`, and that the apex `https://<domain>/` redirects to www.

After that, infrastructure changes are `make plan && make apply`, and site changes are `make deploy`.

`make deploy` uses `aws s3 sync`, which skips unchanged files. If you change only the cache headers in the `Makefile`, files already in the bucket keep their old headers. Force a re-upload: touch the files before `make deploy`, or run a one-off `aws s3 cp --recursive` with the new `--cache-control`.

## Targets

`make` (or `make help`) lists them:

| Target | What |
|---|---|
| `help` | list targets |
| `css` | build the CSS once (minified) |
| `check` | build the CSS, then vnu, lychee (offline), gitleaks and a tfvars guard |
| `aws_login` | SSO login for `AWS_PROFILE` |
| `bootstrap_init` | `terraform init` for the state bootstrap (local state) |
| `bootstrap_plan` | plan the state bucket and save the plan |
| `bootstrap_apply` | Rod only: apply the saved bootstrap plan |
| `bootstrap_output` | show the state bucket name |
| `init` | `terraform init` for the site; finds this account's state bucket |
| `cert_plan` | first run only: plan just the certificate and save it |
| `plan` | plan the site and save the plan |
| `apply` | Rod only: apply the saved plan from `make plan` or `make cert_plan` |
| `output` | show the site outputs (bucket, distribution, DNS values) |
| `dns` | print the Route 53 commands Rod runs in the DNS account (runs none) |
| `deploy` | Rod only: `make check`, sync `site/` to the bucket, invalidate `/*` |
