locals {
  origin_id = "site-bucket"

  # Long-cached assets. Everything else (HTML) uses the default behavior's
  # short cache. make deploy invalidates, so long TTLs are safe.
  asset_path_patterns = ["*.css", "*.js", "*.png", "*.jpg", "*.jpeg", "*.webp", "*.svg", "*.ico", "*.woff2"]

  # CloudFront Function names are 64 characters at most. Keep
  # <name_base>-viewer-request when it fits. Otherwise cut name_base to 40
  # characters and add the first 8 hex of sha1(domain_name), so two long
  # domains with the same start still get different names.
  viewer_request_full_name = "${local.name_base}-viewer-request"
  viewer_request_name = (
    length(local.viewer_request_full_name) <= 64
    ? local.viewer_request_full_name
    : "${replace(substr(local.name_base, 0, 40), "/-+$/", "")}-${substr(sha1(var.domain_name), 0, 8)}-viewer-request"
  )
}

resource "aws_cloudfront_origin_access_control" "site" {
  name                              = local.name_base
  description                       = "Site bucket access for the site distribution"
  origin_access_control_origin_type = "s3"
  signing_behavior                  = "always"
  signing_protocol                  = "sigv4"
}

resource "aws_cloudfront_function" "viewer_request" {
  name    = local.viewer_request_name
  comment = "Apex to www redirect and directory index"
  runtime = "cloudfront-js-2.0"
  publish = true
  code    = templatefile("${path.module}/viewer-request.js.tftpl", { domain_name = var.domain_name })

  lifecycle {
    precondition {
      condition     = length(local.viewer_request_name) <= 64
      error_message = "The CloudFront Function name is over 64 characters."
    }
  }
}

# ---- Cache policies: short for HTML, long for assets ----------------------

resource "aws_cloudfront_cache_policy" "html" {
  name        = "${local.name_base}-html"
  comment     = "HTML: 60 s default, 300 s max"
  min_ttl     = 0
  default_ttl = 60
  max_ttl     = 300

  parameters_in_cache_key_and_forwarded_to_origin {
    enable_accept_encoding_brotli = true
    enable_accept_encoding_gzip   = true

    cookies_config {
      cookie_behavior = "none"
    }
    headers_config {
      header_behavior = "none"
    }
    query_strings_config {
      query_string_behavior = "none"
    }
  }
}

resource "aws_cloudfront_cache_policy" "assets" {
  name        = "${local.name_base}-assets"
  comment     = "CSS, JS, images, fonts: 1 day default, 1 year max"
  min_ttl     = 0
  default_ttl = 86400
  max_ttl     = 31536000

  parameters_in_cache_key_and_forwarded_to_origin {
    enable_accept_encoding_brotli = true
    enable_accept_encoding_gzip   = true

    cookies_config {
      cookie_behavior = "none"
    }
    headers_config {
      header_behavior = "none"
    }
    query_strings_config {
      query_string_behavior = "none"
    }
  }
}

# ---- Security headers, on every behavior ---------------------------------
# No Content-Security-Policy: embeds added to a site later need their own
# allowances.

resource "aws_cloudfront_response_headers_policy" "security" {
  name    = "${local.name_base}-security-headers"
  comment = "HSTS, nosniff, SAMEORIGIN frames, strict-origin-when-cross-origin referrer"

  security_headers_config {
    strict_transport_security {
      access_control_max_age_sec = 31536000
      include_subdomains         = true
      override                   = true
    }

    content_type_options {
      override = true
    }

    frame_options {
      frame_option = "SAMEORIGIN"
      override     = true
    }

    referrer_policy {
      referrer_policy = "strict-origin-when-cross-origin"
      override        = true
    }
  }
}

# ---- Distribution: apex and www, one certificate -------------------------

resource "aws_cloudfront_distribution" "site" {
  enabled             = true
  is_ipv6_enabled     = true
  comment             = var.domain_name
  aliases             = [var.domain_name, local.www_domain]
  default_root_object = "index.html"
  price_class         = "PriceClass_100"

  origin {
    origin_id                = local.origin_id
    domain_name              = aws_s3_bucket.site.bucket_regional_domain_name
    origin_access_control_id = aws_cloudfront_origin_access_control.site.id
  }

  default_cache_behavior {
    target_origin_id           = local.origin_id
    viewer_protocol_policy     = "redirect-to-https"
    allowed_methods            = ["GET", "HEAD"]
    cached_methods             = ["GET", "HEAD"]
    compress                   = true
    cache_policy_id            = aws_cloudfront_cache_policy.html.id
    response_headers_policy_id = aws_cloudfront_response_headers_policy.security.id

    function_association {
      event_type   = "viewer-request"
      function_arn = aws_cloudfront_function.viewer_request.arn
    }
  }

  dynamic "ordered_cache_behavior" {
    for_each = local.asset_path_patterns

    content {
      path_pattern               = ordered_cache_behavior.value
      target_origin_id           = local.origin_id
      viewer_protocol_policy     = "redirect-to-https"
      allowed_methods            = ["GET", "HEAD"]
      cached_methods             = ["GET", "HEAD"]
      compress                   = true
      cache_policy_id            = aws_cloudfront_cache_policy.assets.id
      response_headers_policy_id = aws_cloudfront_response_headers_policy.security.id

      function_association {
        event_type   = "viewer-request"
        function_arn = aws_cloudfront_function.viewer_request.arn
      }
    }
  }

  # S3 answers a missing key with 403 through OAC (no ListBucket), so map
  # both to the 404 page with status 404.
  custom_error_response {
    error_code         = 403
    response_code      = 404
    response_page_path = "/404.html"
  }

  custom_error_response {
    error_code         = 404
    response_code      = 404
    response_page_path = "/404.html"
  }

  viewer_certificate {
    # From the validation resource, so the distribution waits for issuance.
    acm_certificate_arn      = aws_acm_certificate_validation.site.certificate_arn
    ssl_support_method       = "sni-only"
    minimum_protocol_version = "TLSv1.2_2021"
  }

  restrictions {
    geo_restriction {
      restriction_type = "none"
    }
  }
}
