provider "aws" {
  region = var.region
  assume_role {
    role_arn = "arn:aws:iam::${var.account_client}:role/${var.organization_name}-cross-account-role"
  }
  default_tags {
    tags = var.common_tags
  }
}

# Alias obrigatorio para CloudFront e WAF (escopo CLOUDFRONT exige us-east-1)
provider "aws" {
  alias  = "us_east_1"
  region = "us-east-1"
  assume_role {
    role_arn = "arn:aws:iam::${var.account_client}:role/${var.organization_name}-cross-account-role"
  }
  default_tags {
    tags = var.common_tags
  }
}
