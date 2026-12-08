#################
data "aws_caller_identity" "current" {}
data "aws_region" "current" {}

data "aws_s3_bucket" "codepipeline_bucket" {
  bucket = join("-", [var.organization_name, "sdlf", data.aws_region.current.region, data.aws_caller_identity.current.account_id, "tf-pipeline-bucket"])
}

data "aws_sns_topic" "approval" {
  name = join("-", [var.organization_name, "prd", "approval"])
}