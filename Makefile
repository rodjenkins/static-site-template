# Static site Makefile. Run from the repo root, inside the dev container.
#
#   make css      build site/assets/css/site.css once (minified)
#   make check    build the CSS, then HTML lint, local link check and secret scan
#
# Infra (infra/terraform). Rod runs every plan and apply:
#
#   make aws_login                    SSO login (AWS_PROFILE, no default)
#   make bootstrap_plan bootstrap_apply   state bucket, once per site account
#   make cert_plan apply              first run only: the certificate alone
#   make plan apply                   bucket, CloudFront and the rest
#   make output                       bucket name, distribution id, DNS values
#
# Site settings come from infra/terraform/site/site.tfvars (copied from
# site.tfvars.example, gitignored). Bootstrap and the site both read it.
#
# Caddy and the Tailwind watcher start on their own with the container
# (.devcontainer/start-dev.sh); there is no serve target. Names are
# snake_case.

SHELL := /bin/bash
.SHELLFLAGS := -euo pipefail -c
.DEFAULT_GOAL := help

CSS_IN  := src/input.css
CSS_OUT := site/assets/css/site.css
SITE    := site

# ---- Infra settings ---------------------------------------------------------

BOOTSTRAP_DIR       := infra/terraform/bootstrap
SITE_DIR            := infra/terraform/site
TFVARS              := $(CURDIR)/$(SITE_DIR)/site.tfvars
TF                  := terraform
TF_LOCK             := -lock-timeout=2m
BOOTSTRAP_PLAN_FILE := bootstrap.tfplan
PLAN_FILE           := site.tfplan

# Read a quoted string setting from site.tfvars (empty if the file or the
# setting is missing).
tfvar = $(shell sed -nE 's/^[[:space:]]*$(1)[[:space:]]*=[[:space:]]*"([^"]*)".*/\1/p' "$(TFVARS)" 2>/dev/null | head -n 1)

# The region comes from site.tfvars, so Terraform, the backend and the
# AWS CLI agree. STATE_BUCKET overrides the computed state bucket name.
TFVARS_REGION       := $(call tfvar,aws_region)
STATE_BUCKET_PREFIX := $(or $(call tfvar,state_bucket_prefix),static-site-tfstate)
ifneq ($(TFVARS_REGION),)
AWS_REGION := $(TFVARS_REGION)
export AWS_REGION
endif
export AWS_PROFILE

.PHONY: help css check \
        check_tfvars check_profile aws_login \
        bootstrap_init bootstrap_plan bootstrap_apply bootstrap_output \
        init cert_plan plan apply output

help: ## List targets
	@grep -E '^[a-zA-Z_-]+:.*?## ' $(MAKEFILE_LIST) | awk -F':.*?## ' '{printf "  %-18s %s\n", $$1, $$2}'

css: ## Build the CSS once (minified)
	tailwindcss -i $(CSS_IN) -o $(CSS_OUT) --minify

check: css ## Build the CSS, then vnu, lychee (offline), gitleaks and a tfvars guard
	find $(SITE) -name '*.html' -print0 | xargs -0 vnu
	lychee --offline --no-progress --root-dir "$(CURDIR)/$(SITE)" $(SITE)
	gitleaks dir --redact .
	gitleaks git --redact .
	@tracked="$$(git ls-files -- '*.tfvars' '*.tfvars.json')"; \
	if [ -n "$$tracked" ]; then echo "Filled tfvars files are tracked; remove them from git:"; echo "$$tracked"; exit 1; fi
	@echo "check passed"

# ---- Infra guards (no AWS calls) --------------------------------------------

check_tfvars:
	@if [ ! -f "$(TFVARS)" ]; then echo "No $(SITE_DIR)/site.tfvars. Copy $(SITE_DIR)/site.tfvars.example to $(SITE_DIR)/site.tfvars and fill it in (it is gitignored)."; exit 1; fi
	@if [ -z "$(TFVARS_REGION)" ]; then echo "aws_region is not set in $(SITE_DIR)/site.tfvars."; exit 1; fi

check_profile:
	@if [ -z "$${AWS_PROFILE:-}" ]; then echo "AWS_PROFILE is empty. Set it to the SSO profile for this site's AWS account."; exit 1; fi
	@echo "AWS_PROFILE=$$AWS_PROFILE  AWS_REGION=$${AWS_REGION:-}"

aws_login: check_profile ## SSO login for AWS_PROFILE
	aws sso login --profile "$$AWS_PROFILE"

# ---- State bootstrap (one time per site account) ----------------------------

bootstrap_init: check_tfvars check_profile ## terraform init for the state bootstrap (local state)
	$(TF) -chdir=$(BOOTSTRAP_DIR) init -input=false

bootstrap_plan: bootstrap_init ## Plan the state bucket and save the plan
	$(TF) -chdir=$(BOOTSTRAP_DIR) plan -input=false -var-file="$(TFVARS)" -out=$(BOOTSTRAP_PLAN_FILE)

bootstrap_apply: check_profile ## Rod only: apply the saved bootstrap plan (run bootstrap_plan first)
	@test -f $(BOOTSTRAP_DIR)/$(BOOTSTRAP_PLAN_FILE) || { echo "No saved plan. Run 'make bootstrap_plan' first."; exit 1; }
	$(TF) -chdir=$(BOOTSTRAP_DIR) apply -input=false $(BOOTSTRAP_PLAN_FILE)
	@rm -f $(BOOTSTRAP_DIR)/$(BOOTSTRAP_PLAN_FILE)

bootstrap_output: check_profile ## Show the state bucket name
	$(TF) -chdir=$(BOOTSTRAP_DIR) output

# ---- Site (S3 backend in this account's state bucket) -----------------------

# The state bucket is <state_bucket_prefix>-<account id>, so it can't be
# written into backend.tf. init computes it from the logged-in account
# unless STATE_BUCKET is set.
init: check_tfvars check_profile ## terraform init for the site; finds this account's state bucket
	@bucket="$${STATE_BUCKET:-}"; \
	if [ -z "$$bucket" ]; then \
	  account="$$(aws sts get-caller-identity --query Account --output text)"; \
	  bucket="$(STATE_BUCKET_PREFIX)-$$account"; \
	fi; \
	echo "State bucket: $$bucket"; \
	$(TF) -chdir=$(SITE_DIR) init -input=false -backend-config="bucket=$$bucket" -backend-config="region=$(AWS_REGION)"

cert_plan: init ## First run only: plan just the certificate and save it (then make apply)
	$(TF) -chdir=$(SITE_DIR) plan -input=false $(TF_LOCK) -var-file="$(TFVARS)" -target=aws_acm_certificate.site -out=$(PLAN_FILE)

plan: init ## Plan the site and save the plan
	$(TF) -chdir=$(SITE_DIR) plan -input=false $(TF_LOCK) -var-file="$(TFVARS)" -out=$(PLAN_FILE)

apply: check_profile ## Rod only: apply the saved plan from make plan or make cert_plan
	@test -f $(SITE_DIR)/$(PLAN_FILE) || { echo "No saved plan. Run 'make plan' first."; exit 1; }
	$(TF) -chdir=$(SITE_DIR) apply -input=false $(TF_LOCK) $(PLAN_FILE)
	@rm -f $(SITE_DIR)/$(PLAN_FILE)

output: check_profile ## Show the site outputs (bucket, distribution, DNS values)
	$(TF) -chdir=$(SITE_DIR) output
