# ---------- Static front end on S3 (website hosting, HTTP only) ----------
resource "random_id" "site" {
  byte_length = 4
}

resource "aws_s3_bucket" "site" {
  bucket        = "shop-frontend-${random_id.site.hex}"
  force_destroy = true
}

resource "aws_s3_bucket_public_access_block" "site" {
  bucket                  = aws_s3_bucket.site.id
  block_public_acls       = false
  block_public_policy     = false
  ignore_public_acls      = false
  restrict_public_buckets = false
}

resource "aws_s3_bucket_website_configuration" "site" {
  bucket = aws_s3_bucket.site.id
  index_document { suffix = "index.html" }
}

resource "aws_s3_bucket_policy" "site" {
  bucket     = aws_s3_bucket.site.id
  depends_on = [aws_s3_bucket_public_access_block.site]
  policy = jsonencode({
    Version = "2012-10-17"
    Statement = [{
      Sid       = "PublicRead"
      Effect    = "Allow"
      Principal = "*"
      Action    = "s3:GetObject"
      Resource  = "${aws_s3_bucket.site.arn}/*"
    }]
  })
}

# The load balancer address is filled in here, so it is never written in the repository.
resource "aws_s3_object" "index" {
  bucket       = aws_s3_bucket.site.id
  key          = "index.html"
  content_type = "text/html"
  content      = templatefile("${path.module}/site/index.html.tftpl", { api = "http://${aws_lb.shop.dns_name}" })
  depends_on   = [aws_s3_bucket_policy.site]
}

output "frontend_url" {
  value = "http://${aws_s3_bucket_website_configuration.site.website_endpoint}"
}
