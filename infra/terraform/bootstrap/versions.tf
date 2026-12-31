terraform {
  # Matches the dev container. 1.11+ is needed for S3-native state
  # locking (use_lockfile) in the site root.
  required_version = "~> 1.16"

  required_providers {
    aws = {
      source  = "hashicorp/aws"
      version = "~> 6.0"
    }
  }

  # Bootstrap keeps its own state locally on purpose: it creates the
  # bucket the site root stores its state in. The state file is
  # gitignored. If it's lost, re-import the bucket (see README).
}

provider "aws" {
  # Credentials and the account come from AWS_PROFILE. There is no
  # allowed_account_ids pin: this template is copied into one AWS account
  # per site, so the profile picks the account.
  region = var.aws_region

  default_tags {
    tags = {
      Project   = "static-site"
      ManagedBy = "terraform"
      Component = "tfstate-bootstrap"
    }
  }
}
