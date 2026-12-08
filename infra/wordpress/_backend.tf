terraform {
  required_version = "~> 1.15.0"
  required_providers {
    aws = {
      source  = "hashicorp/aws"
      version = "~> 6.0"
    }
  }
  backend "s3" {
    # key configurado via -backend-config no terraform init (buildspec.yaml)
    # key = "clients/<account_id>/<env>/app-portalrhwp/terraform.tfstate"
    use_lockfile = true
  }
}
