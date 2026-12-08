variable "region" {}

variable "common_tags" {
  description = "Tags padrao aplicadas a todos os recursos"
  type        = map(string)
  default = {
    ManagedBy  = "terraform"
    Owner      = "sancho"
  }
}


variable "organization_name" {
  description = "Name of the organization"
}

variable "environment" {
  description = "Environment name"
}


variable "application_name" {
  description = "Name of the application"
}

variable "repo_name" {
  description = "Name of the repository"
}


variable "repo_default_branch" {
  description = "Name of the branch repository"
  default     = "main"
}

variable "package_buildspec" {
  description = "The buildspec to be used for the Package stage (default: buildspec.yml)"
  default     = "buildspec.yml"
}

variable "build_privileged_override" {
  description = "Set the build privileged override to 'true' if you are not using a CodeBuild supported Docker base image. This is only relevant to building Docker images"
  type        = bool
  default     = true
}

variable "build_timeout" {
  description = "The time to wait for a CodeBuild to complete before timing out in minutes (default: 5)"
  default     = "60"
}

variable "build_compute_type" {
  description = "The build instance type for CodeBuild (default: BUILD_GENERAL1_SMALL)"
  default     = "BUILD_GENERAL1_SMALL"
}

variable "build_image" {
  description = "The build image for CodeBuild to use (default: aws/codebuild/nodejs:6.3.1)"
  default     = "aws/codebuild/standard:7.0"
}

variable "force_artifact_destroy" {
  description = "Force the removal of the artifact S3 bucket on destroy (default: false)."
  default     = "true"
}

variable "artifact_type" {
  default     = "CODEPIPELINE"
  description = "The build output artifact's type. Valid values for this parameter are: CODEPIPELINE, NO_ARTIFACTS or S3."
}


variable "state_bucket_name" {
  description = "Nome do bucket S3 usado para armazenar o state do Terraform e artifacts do pipeline."
  type        = string
}
