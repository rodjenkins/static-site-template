# Site

Serves the static site in `site/` from a private S3 bucket through one CloudFront distribution, for the apex domain and `www.`. **Rod runs every plan and apply.**

## What it creates

- **Site bucket** `<domain with dots as hyphens>-site-<account id>`, computed at run time (at most 63 characters). Private: all public access blocked, ACLs disabled, SSE-S3. Its policy lets only this distribution read objects (`s3:GetObject`, conditioned on the distribution ARN) and denies non-HTTPS requests.
- **Origin access control** (OAC) for the bucket, signing every request.
- **ACM certificate** in us-east-1 for the apex and `www.`, with DNS validation. Terraform creates no validation records, because the DNS zone is in another account; `acm_validation_records` lists them for `make dns`. An `aws_acm_certificate_validation` resource only waits for issuance.
- **CloudFront Function** (`cloudfront-js-2.0`, viewer request, every behavior): a request for the apex gets a 301 to `https://www.<domain>` with the same path and query string; a path ending in `/` is served from `<path>index.html`.
- **Cache policies:** HTML (the default behavior) 60 s default, 300 s max. `*.css`, `*.js`, `*.png`, `*.jpg`, `*.jpeg`, `*.webp`, `*.svg`, `*.ico`, `*.woff2`: 1 day default, 1 year max. `make deploy` invalidates after each upload.
- **Response headers policy** on every behavior: HSTS (1 year, includeSubDomains), `X-Content-Type-Options: nosniff`, `X-Frame-Options: SAMEORIGIN`, `Referrer-Policy: strict-origin-when-cross-origin`. No Content-Security-Policy.
- **Distribution:** aliases apex and www, `index.html` as the root object, HTTP redirected to HTTPS, TLS 1.2 minimum (`TLSv1.2_2021`, SNI), IPv6, `PriceClass_100`. A missing object comes back from S3 as 403 through OAC, so both 403 and 404 return `/404.html` with status 404.

No Route 53 records, budget alarm, analytics, logging bucket or WAF.

## Settings

Copy `site.tfvars.example` to `site.tfvars` in this folder and fill it in. `site.tfvars` is gitignored; never commit it. The Makefile passes it with `-var-file`.

| Setting | What |
|---|---|
| `domain_name` | apex domain, without www |
| `aws_region` | region for the state and site buckets |
| `state_bucket_prefix` | state bucket prefix (default `static-site-tfstate`) |
| `dns_profile` | profile of the DNS account, for `make dns` |

## State

`backend.tf` is a partial S3 backend (key `site/terraform.tfstate`, `use_lockfile = true`). The bucket differs per account, so `make init` computes `<state_bucket_prefix>-<account id>` from `aws sts get-caller-identity` and passes it with `-backend-config`. Set `STATE_BUCKET` to use another bucket.

## First run

CloudFront rejects a certificate that isn't issued yet, so the certificate goes first:

```bash
make bootstrap_plan bootstrap_apply   # once per account (see ../bootstrap)
make cert_plan        # saved plan with only the certificate
make apply            # Rod only: requests the certificate
make output           # acm_validation_records: add these in the DNS account (make dns)
make plan             # everything else
make apply            # Rod only: waits for the certificate, then builds the rest
```

After that, changes are `make plan` then `make apply`. `make apply` applies the saved plan and removes it.

## Outputs

`site_bucket`, `distribution_id`, `distribution_domain_name`, `cloudfront_hosted_zone_id` and `acm_validation_records` (name, type, value per domain). `make deploy` and `make dns` read them.
