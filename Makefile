# Static site Makefile. Run from the repo root, inside the dev container.
#
#   make css      build site/assets/css/site.css once (minified)
#   make check    build the CSS, then HTML lint, local link check and secret scan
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

.PHONY: help css check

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
