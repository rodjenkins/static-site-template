# Terraform state bootstrap

Creates the S3 bucket that holds the site root's Terraform state. Run it once per site AWS account, then leave it alone. Rod runs the plan and the apply.

## What it creates

One S3 bucket, `<state_bucket_prefix>-<account id>` (default prefix `static-site-tfstate`), in `aws_region` from `site.tfvars`. The account id is read at run time, so each site account gets its own bucket and no name is written in the repo.

- Versioning on, so every state write can be rolled back. Old versions expire after 90 days.
- SSE-S3 encryption, all public access blocked, ACLs disabled (BucketOwnerEnforced).
- Bucket policy that denies any non-HTTPS request.
- `prevent_destroy`, so `terraform destroy` refuses to delete it.

There is no DynamoDB lock table: the site root locks in S3 with `use_lockfile = true`.

## Settings

Bootstrap reads `infra/terraform/site/site.tfvars`, the same file as the site root. It uses only `aws_region` and `state_bucket_prefix`. Copy `site.tfvars.example` to `site.tfvars` first; the Makefile stops if it's missing.

There is no `allowed_account_ids` pin. `AWS_PROFILE` picks the account, so check the `AWS_PROFILE=` line `make` prints before you apply.

## Run it

From the repo root, inside the dev container:

```bash
make aws_login
make bootstrap_plan     # review: 7 resources to add
make bootstrap_apply    # Rod only
make bootstrap_output   # prints the bucket name
```

`make init` for the site computes the same bucket name, so nothing needs copying.

## Local state

This module's own state is local (`terraform.tfstate` in this folder, gitignored). It manages one bucket, so that's fine. Keep the file. If it's lost, recover with:

```bash
terraform -chdir=infra/terraform/bootstrap import -var-file="$PWD/infra/terraform/site/site.tfvars" \
  aws_s3_bucket.state <state_bucket_prefix>-<account id>
```

then import the other `aws_s3_bucket_*` resources the same way, or run `make bootstrap_plan` and let it re-apply the settings.

## Lock file

`.terraform.lock.hcl` is committed, with hashes for linux and macOS on amd64 and arm64.
