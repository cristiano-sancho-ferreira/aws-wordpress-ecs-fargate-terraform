# Account ID dinamico (usado em ARNs de policy IAM)
data "aws_caller_identity" "current" {}

# Prefix list gerenciada com os enderecos IP de origem do CloudFront
data "aws_ec2_managed_prefix_list" "cloudfront_origin_facing" {
  name = "com.amazonaws.global.cloudfront.origin-facing"
}

# VPC principal da conta
data "aws_vpc" "main" {
  filter {
    name   = "tag:Name"
    values = ["${var.organization_name}-${var.environment}-vpc"]
  }
}

# Subnets publicas — ALBs (internet-facing, precisam de pelo menos 2 AZs)
data "aws_subnets" "public" {
  filter {
    name   = "vpc-id"
    values = [data.aws_vpc.main.id]
  }
  filter {
    name   = "map-public-ip-on-launch"
    values = ["true"]
  }
}

# Subnets privadas — ECS tasks e Lambda
data "aws_subnets" "private" {
  filter {
    name   = "vpc-id"
    values = [data.aws_vpc.main.id]
  }
  filter {
    name = "tag:Name"
    values = [
      "${var.organization_name}-${var.environment}-priv-app-a",
      "${var.organization_name}-${var.environment}-priv-app-b"
    ]
  }
}

data "aws_acm_certificate" "this" {
  provider    = aws.us_east_1
  domain      = "*.${var.organization_name}.com"
  statuses    = ["ISSUED"]
  most_recent = true
}
