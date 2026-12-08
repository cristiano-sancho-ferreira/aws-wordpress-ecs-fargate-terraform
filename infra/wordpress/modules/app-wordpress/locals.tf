locals {
  # Prefixo padrão de todos os recursos — ex: vicunha
  name_prefix = join("-", [var.organization_name, var.environment, var.application_name])

  is_production  = lower(var.environment) == "prd"
  is_development = lower(var.environment) == "dev"

  # Base da URL das imagens ECR (cross-account)
  ecr_base = "${var.ecr_account_id}.dkr.ecr.${var.ecr_region}.amazonaws.com/wordpress"
}
