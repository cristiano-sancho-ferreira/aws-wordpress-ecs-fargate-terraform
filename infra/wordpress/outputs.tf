output "ecs_cluster_name" {
  description = "Nome do cluster ECS"
  value       = module.app_wordpress.ecs_cluster_name
}

output "ecs_cluster_arn" {
  description = "ARN do cluster ECS"
  value       = module.app_wordpress.ecs_cluster_arn
}

output "site_urls" {
  description = "URLs publicas dos sites WordPress via CloudFront"
  value       = module.app_wordpress.site_urls
}

output "alb_dns_names" {
  description = "DNS dos ALBs por servico"
  value       = module.app_wordpress.alb_dns_names
}

output "cloudfront_distribution_ids" {
  description = "IDs das distribuicoes CloudFront por site"
  value       = module.app_wordpress.cloudfront_distribution_ids
}

output "ecr_base" {
  description = "Base da URL das imagens ECR (cross-account)"
  value       = module.app_wordpress.ecr_base
}

output "rds_endpoint" {
  description = "Endpoint do RDS MySQL DEV"
  value       = module.app_wordpress.rds_endpoint
}

output "rds_master_secret_arn" {
  description = "ARN do segredo gerenciado pelo RDS para o usuario mestre DEV"
  value       = module.app_wordpress.rds_master_secret_arn
}
