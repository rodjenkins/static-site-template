# ACM certificate for the apex and www, in us-east-1 for CloudFront.
#
# The DNS zone is in another account, so Terraform creates no validation
# records. It outputs them (acm_validation_records) for make dns. First
# run: make cert_plan, make apply, add the records, then make plan and
# make apply. The validation resource below waits for the certificate to
# be issued, so the distribution is never created with a pending one.

resource "aws_acm_certificate" "site" {
  provider = aws.us_east_1

  domain_name               = var.domain_name
  subject_alternative_names = [local.www_domain]
  validation_method         = "DNS"

  lifecycle {
    create_before_destroy = true
  }
}

# Waits for issuance only. No validation_record_fqdns and no records.
resource "aws_acm_certificate_validation" "site" {
  provider = aws.us_east_1

  certificate_arn = aws_acm_certificate.site.arn
}
