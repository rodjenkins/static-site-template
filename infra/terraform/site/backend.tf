terraform {
  # Partial backend: the state bucket is <state_bucket_prefix>-<account id>
  # and differs per site account, so it can't be written here. make init
  # passes the bucket and region with -backend-config.
  backend "s3" {
    key          = "site/terraform.tfstate"
    encrypt      = true
    use_lockfile = true
  }
}
