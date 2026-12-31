# Values come from site.tfvars (copied from site.tfvars.example and
# gitignored). Bootstrap declares the same variables.

variable "domain_name" {
  description = "Apex domain of the site, without www (for example example.com)."
  type        = string

  validation {
    condition     = can(regex("^([a-z0-9]([a-z0-9-]*[a-z0-9])?\\.)+[a-z]{2,}$", var.domain_name)) && !startswith(var.domain_name, "www.")
    error_message = "domain_name must be a lowercase apex domain such as example.com, without www."
  }
}

variable "aws_region" {
  description = "AWS region for the site bucket."
  type        = string
}

variable "state_bucket_prefix" {
  description = "State bucket name prefix. make init uses it to find the backend bucket; Terraform doesn't."
  type        = string
  default     = "static-site-tfstate"
}

variable "dns_profile" {
  description = "AWS profile of the account that holds DNS. Used by make dns, not by Terraform."
  type        = string
  default     = ""
}
