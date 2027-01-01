#!/usr/bin/env bash
# Print the Route 53 commands for this site's DNS: the hosted zone lookup,
# the ACM validation CNAMEs, and the A and AAAA alias records for the apex
# and www. Rod runs them by hand in the account that holds the DNS zone.
# This script only prints; it makes no Route 53 call. Called by make dns.
#
# Inputs (all optional):
#   DNS_PROFILE  profile for the printed commands; else dns_profile from
#                site.tfvars; else the placeholder <DNS_PROFILE>
#   TFVARS       site settings file (default infra/terraform/site/site.tfvars)
#   SITE_DIR     Terraform root for terraform output (default infra/terraform/site)
#   TF           terraform binary (default terraform)
#
# Missing values (no site.tfvars, nothing applied yet, no credentials)
# print as placeholders, and the script still exits 0.

set -euo pipefail

root="$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)"
SITE_DIR="${SITE_DIR:-$root/infra/terraform/site}"
TFVARS="${TFVARS:-$SITE_DIR/site.tfvars}"
TF="${TF:-terraform}"

# A quoted string setting from site.tfvars (empty if the file or the
# setting is missing). Same parsing as the Makefile's tfvar.
tfvar() {
  [ -f "$TFVARS" ] || return 0
  sed -nE "s/^[[:space:]]*$1[[:space:]]*=[[:space:]]*\"([^\"]*)\".*/\1/p" "$TFVARS" | head -n 1
}

domain="$(tfvar domain_name)"
domain="${domain:-<DOMAIN>}"
profile="${DNS_PROFILE:-}"
profile="${profile:-$(tfvar dns_profile)}"
profile="${profile:-<DNS_PROFILE>}"

# Terraform outputs, or {} when there are none or they can't be read.
outputs='{}'
if command -v "$TF" >/dev/null 2>&1; then
  raw="$("$TF" -chdir="$SITE_DIR" output -json 2>/dev/null || true)"
  if jq -e 'type == "object"' >/dev/null 2>&1 <<<"$raw"; then
    outputs="$raw"
  fi
fi

out() { jq -r --arg k "$1" '.[$k].value // empty' <<<"$outputs"; }
dist_domain="$(out distribution_domain_name)"
dist_domain="${dist_domain:-<DISTRIBUTION_DOMAIN_NAME>}"
cf_zone="$(out cloudfront_hosted_zone_id)"
cf_zone="${cf_zone:-<CLOUDFRONT_HOSTED_ZONE_ID>}"

# ACM validation records, one per record name (the apex and www can
# share one). Placeholders when the certificate isn't in the outputs.
acm_records="$(jq -c '[.acm_validation_records.value // [] | .[]
  | {name, value}] | unique_by(.name)' <<<"$outputs")"
if [ "$acm_records" = "[]" ]; then
  acm_records="$(jq -nc '[
    {name: "<ACM_VALIDATION_NAME_APEX>", value: "<ACM_VALIDATION_VALUE_APEX>"},
    {name: "<ACM_VALIDATION_NAME_WWW>",  value: "<ACM_VALIDATION_VALUE_WWW>"}]')"
fi

acm_batch="$(jq --argjson recs "$acm_records" -n '{
  Comment: "ACM certificate validation",
  Changes: [$recs[] | {Action: "UPSERT", ResourceRecordSet: {
    Name: .name, Type: "CNAME", TTL: 300, ResourceRecords: [{Value: .value}]}}]}')"

alias_batch="$(jq --arg domain "$domain" --arg target "$dist_domain" --arg zone "$cf_zone" -n '{
  Comment: "Apex and www aliases to CloudFront",
  Changes: [($domain, "www." + $domain) as $name | ("A", "AAAA") as $type
    | {Action: "UPSERT", ResourceRecordSet: {Name: $name, Type: $type, AliasTarget: {
        HostedZoneId: $zone, DNSName: $target, EvaluateTargetHealth: false}}}]}')"

if [ "$outputs" = '{}' ]; then
  outputs_note="# No Terraform outputs (nothing applied yet, or no credentials): <...> values are placeholders."
else
  outputs_note="# Values from terraform output. Any <...> left is a placeholder."
fi

cat <<EOF
# DNS for ${domain}: run by Rod, by hand, in the root account that holds
# the DNS zone. make dns printed these and ran none of them.
${outputs_note}

# 1. Look up the hosted zone id. Use the id after /hostedzone/ as <ZONE_ID> below.
aws route53 list-hosted-zones-by-name --profile ${profile} --dns-name ${domain}

# 2. ACM validation records (CNAME, UPSERT). Run after make apply has
#    requested the certificate; it is issued once these resolve.
aws route53 change-resource-record-sets --profile ${profile} --hosted-zone-id <ZONE_ID> --change-batch '${acm_batch}'

# 3. Alias records (A and AAAA, apex and www) to the CloudFront distribution.
#    Run after make apply has created the distribution.
aws route53 change-resource-record-sets --profile ${profile} --hosted-zone-id <ZONE_ID> --change-batch '${alias_batch}'
EOF
