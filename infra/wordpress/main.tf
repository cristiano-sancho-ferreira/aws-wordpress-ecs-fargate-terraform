locals {
  common_tags = merge(
    var.common_tags,
    {
      Organization = var.organization_name
      Environment  = var.environment
      Application  = var.application_name
      Project      = "Portal WordPress"
    }
  )
}


module "app_wordpress" {
  source = "./modules/app-wordpress"

  providers = {
    aws           = aws
    aws.us_east_1 = aws.us_east_1
  }

  organization_name = var.organization_name
  application_name  = var.application_name
  environment       = var.environment
  region            = var.region
  common_tags       = local.common_tags

  ecr_account_id  = var.ecr_account_id
  ecr_region      = var.ecr_region
  certificate_arn = var.certificate_arn
  waf_rate_limit  = var.waf_rate_limit

  sites = {

    portal-wp = {
      service_name   = "${var.organization_name}-${var.environment}-svc-portal-wp"
      task_family    = "${var.organization_name}-${var.environment}-task-portal-wp"
      container_name = "portal-wp"
      image_tag      = "portal-wp"
      task_cpu       = 512
      task_memory    = 1024

      deployment_min_percent = 100
      deployment_max_percent = 200

      alb_name              = "alb-${var.environment}-portal-wp"
      target_group_name     = "tg-${var.environment}-portal-wp"
      health_check_path     = "/wp-admin/about.php"
      http_listener_forward = true
      domain_name           = "meurh-${var.environment}.${var.domain_name}"
      db_name               = "db_wp"
    }
  }
}


# module "instance" {
#   source = "./modules/instance"

#   depends_on = [module.app_wordpress]

#   organization_name = var.organization_name
#   application_name  = var.application_name
#   environment       = var.environment
#   region            = var.region
#   common_tags       = local.common_tags

#   security_group_id    = module.app_wordpress.security_group_ec2_id
#   efs_ids              = module.app_wordpress.efs_ids
#   efs_mount_target_ips = module.app_wordpress.efs_mount_target_ips
# }

