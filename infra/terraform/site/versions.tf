terraform {
  # Matches the dev container. 1.11+ is needed for S3-native state
  # locking (use_lockfile in backend.tf).
  required_version = "~> 1.16"

  required_providers {
    aws = {
      source  = "hashicorp/aws"
      version = "~> 6.0"
    }
  }
}

locals {
  # Generic values only: this template is public and copied into many
  # site accounts.
  default_tags = {
    Project   = "static-site"
    ManagedBy = "terraform"
    Component = "site"
  }
}

provider "aws" {
  # Credentials and the account come from AWS_PROFILE. There is no
  # allowed_account_ids pin: each site has its own account, and the
  # profile picks it.
  region = var.aws_region

  default_tags {
    tags = local.default_tags
  }
}

# CloudFront only accepts ACM certificates from us-east-1.
provider "aws" {
  alias  = "us_east_1"
  region = "us-east-1"

  default_tags {
    tags = local.default_tags
  }
}
