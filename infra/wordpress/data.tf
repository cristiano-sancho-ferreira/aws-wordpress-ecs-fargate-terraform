# Account ID dinâmico (usado em ARNs de policy IAM)
data "aws_caller_identity" "current" {}

# VPC principal da conta
data "aws_vpc" "main" {
  filter {
    name   = "tag:Name"
    values = ["${var.organization_name}-${var.environment}-vpc"]
  }
}
