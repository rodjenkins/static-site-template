# Bootstrap reads the same infra/terraform/site/site.tfvars as the site
# root, so it declares the same variables. It uses only aws_region and
# state_bucket_prefix.

variable "domain_name" {
  description = "Apex domain of the site. Declared so site.tfvars loads here; bootstrap doesn't use it."
  type        = string
}

variable "aws_region" {
  description = "AWS region for the state bucket and the site bucket."
  type        = string
}

variable "state_bucket_prefix" {
  description = "State bucket name prefix. The AWS account ID is appended, so each site account gets its own bucket."
  type        = string
  default     = "static-site-tfstate"

  validation {
    # The bucket name is <prefix>-<12-digit account id>, at most 63 characters.
    condition     = can(regex("^[a-z0-9][a-z0-9-]{1,48}[a-z0-9]$", var.state_bucket_prefix))
    error_message = "state_bucket_prefix must be 3-50 lowercase letters, digits or hyphens, starting and ending with a letter or digit."
  }
}

variable "dns_profile" {
  description = "AWS profile of the account that holds DNS. Used by make dns, not by Terraform."
  type        = string
  default     = ""
}

variable "noncurrent_version_days" {
  description = "Days to keep old versions of state files before they expire."
  type        = number
  default     = 90
}
