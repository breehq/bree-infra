resource "aws_s3_bucket" "snapshots" {
  count         = var.snapshots.bucket == "" ? 1 : 0
  bucket_prefix = "${var.name}-snapshots-"
  force_destroy = var.snapshots.force_destroy
  tags          = var.tags
}

resource "aws_s3_bucket_public_access_block" "snapshots" {
  count                   = length(aws_s3_bucket.snapshots)
  bucket                  = aws_s3_bucket.snapshots[0].id
  block_public_acls       = true
  block_public_policy     = true
  ignore_public_acls      = true
  restrict_public_buckets = true
}

resource "aws_s3_bucket_ownership_controls" "snapshots" {
  count  = length(aws_s3_bucket.snapshots)
  bucket = aws_s3_bucket.snapshots[0].id
  rule {
    object_ownership = "BucketOwnerEnforced"
  }
}

resource "aws_s3_bucket_server_side_encryption_configuration" "snapshots" {
  count  = length(aws_s3_bucket.snapshots)
  bucket = aws_s3_bucket.snapshots[0].id
  rule {
    apply_server_side_encryption_by_default {
      sse_algorithm = "AES256"
    }
  }
}

resource "aws_s3_bucket_lifecycle_configuration" "snapshots" {
  count  = length(aws_s3_bucket.snapshots)
  bucket = aws_s3_bucket.snapshots[0].id
  rule {
    id     = "abort-incomplete-uploads"
    status = "Enabled"
    filter {}
    abort_incomplete_multipart_upload {
      days_after_initiation = 1
    }
  }
}

data "aws_iam_policy_document" "snapshots_tls_only" {
  count = length(aws_s3_bucket.snapshots)
  statement {
    sid       = "DenyInsecureTransport"
    effect    = "Deny"
    actions   = ["s3:*"]
    resources = [aws_s3_bucket.snapshots[0].arn, "${aws_s3_bucket.snapshots[0].arn}/*"]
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

resource "aws_s3_bucket_policy" "snapshots" {
  count      = length(aws_s3_bucket.snapshots)
  bucket     = aws_s3_bucket.snapshots[0].id
  policy     = data.aws_iam_policy_document.snapshots_tls_only[0].json
  depends_on = [aws_s3_bucket_public_access_block.snapshots]
}
