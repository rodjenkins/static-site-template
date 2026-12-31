data "aws_caller_identity" "current" {}

locals {
  www_domain = "www.${var.domain_name}"

  # Computed at runtime, never written literally: <domain with dots as
  # hyphens>-site-<account id>. The account id keeps it globally unique.
  site_bucket_name = "${replace(var.domain_name, ".", "-")}-site-${data.aws_caller_identity.current.account_id}"

  # Base for the names CloudFront needs unique per account.
  name_base = "${replace(var.domain_name, ".", "-")}-site"
}

# ---- Site bucket: private, read only by this distribution through OAC ----

resource "aws_s3_bucket" "site" {
  bucket = local.site_bucket_name

  lifecycle {
    precondition {
      condition     = length(local.site_bucket_name) <= 63
      error_message = "The site bucket name (<domain with dots as hyphens>-site-<account id>) is over 63 characters. Use a shorter domain_name."
    }
  }
}

resource "aws_s3_bucket_ownership_controls" "site" {
  bucket = aws_s3_bucket.site.id

  rule {
    object_ownership = "BucketOwnerEnforced"
  }
}

resource "aws_s3_bucket_public_access_block" "site" {
  bucket = aws_s3_bucket.site.id

  block_public_acls       = true
  block_public_policy     = true
  ignore_public_acls      = true
  restrict_public_buckets = true
}

resource "aws_s3_bucket_server_side_encryption_configuration" "site" {
  bucket = aws_s3_bucket.site.id

  rule {
    apply_server_side_encryption_by_default {
      sse_algorithm = "AES256"
    }
    bucket_key_enabled = true
  }
}

data "aws_iam_policy_document" "site" {
  # Only this distribution may read objects. No ListBucket, so a missing
  # key comes back as 403; the distribution maps 403 to the 404 page.
  statement {
    sid       = "AllowCloudFrontRead"
    effect    = "Allow"
    actions   = ["s3:GetObject"]
    resources = ["${aws_s3_bucket.site.arn}/*"]

    principals {
      type        = "Service"
      identifiers = ["cloudfront.amazonaws.com"]
    }

    condition {
      test     = "StringEquals"
      variable = "AWS:SourceArn"
      values   = [aws_cloudfront_distribution.site.arn]
    }
  }

  # Refuse anything that isn't HTTPS.
  statement {
    sid     = "DenyInsecureTransport"
    effect  = "Deny"
    actions = ["s3:*"]

    resources = [
      aws_s3_bucket.site.arn,
      "${aws_s3_bucket.site.arn}/*",
    ]

    principals {
      type        = "*"
      identifiers = ["*"]
    }

    condition {
      test     = "Bool"
      variable = "aws:SecureTransport"
      values   = ["false"]
    }
  }
}

resource "aws_s3_bucket_policy" "site" {
  bucket = aws_s3_bucket.site.id
  policy = data.aws_iam_policy_document.site.json

  depends_on = [aws_s3_bucket_public_access_block.site]
}
