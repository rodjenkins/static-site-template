output "site_bucket" {
  description = "Name of the private site bucket. make deploy syncs site/ here."
  value       = aws_s3_bucket.site.id
}

output "distribution_id" {
  description = "CloudFront distribution id. make deploy invalidates it."
  value       = aws_cloudfront_distribution.site.id
}

output "distribution_domain_name" {
  description = "CloudFront domain name (dxxxx.cloudfront.net). The apex and www alias records point here."
  value       = aws_cloudfront_distribution.site.domain_name
}

output "cloudfront_hosted_zone_id" {
  description = "Hosted zone id to use in Route 53 alias records for the distribution."
  value       = aws_cloudfront_distribution.site.hosted_zone_id
}

output "acm_validation_records" {
  description = "DNS records that validate the certificate. Terraform doesn't create them; make dns prints the commands."
  value = [
    for o in aws_acm_certificate.site.domain_validation_options : {
      domain = o.domain_name
      name   = o.resource_record_name
      type   = o.resource_record_type
      value  = o.resource_record_value
    }
  ]
}
