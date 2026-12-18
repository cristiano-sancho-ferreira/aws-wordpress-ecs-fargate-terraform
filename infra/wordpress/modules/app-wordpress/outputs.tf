# =============================================================================
# Outputs do modulo app-wordpress
# =============================================================================

output "ecs_cluster_name" {
  description = "Nome do cluster ECS"
  value       = aws_ecs_cluster.main.name
}

output "ecs_cluster_arn" {
  description = "ARN do cluster ECS"
  value       = aws_ecs_cluster.main.arn
}

output "ecs_service_names" {
  description = "Nomes dos ECS services criados"
  value       = { for k, v in aws_ecs_service.site : k => v.name }
}

output "efs_ids" {
  description = "IDs dos EFS por site"
  value       = { for k, v in aws_efs_file_system.site : k => v.id }
}

output "efs_mount_target_ips" {
  description = "IPs dos mount targets EFS por site (privado-a, privado-b, publico)"
  value = {
    for k in keys(var.sites) : k => [
      aws_efs_mount_target.site_a[k].ip_address,
      aws_efs_mount_target.site_b[k].ip_address
    ]
  }
}

output "alb_dns_names" {
  description = "DNS dos ALBs por site"
  value       = { for k, v in aws_lb.site : k => v.dns_name }
}

output "target_group_arns" {
  description = "ARNs dos target groups por site"
  value       = { for k, v in aws_lb_target_group.site : k => v.arn }
}

output "cloudfront_domain_names" {
  description = "Dominios das distribuicoes CloudFront por site"
  value       = { for k, v in aws_cloudfront_distribution.site : k => v.domain_name }
}

output "cloudfront_distribution_ids" {
  description = "IDs das distribuicoes CloudFront por site"
  value       = { for k, v in aws_cloudfront_distribution.site : k => v.id }
}

output "site_urls" {
  description = "URLs publicas dos sites WordPress via CloudFront"
  value = {
    for k, distribution in aws_cloudfront_distribution.site :
    k => "https://${local.is_production ? var.sites[k].domain_name : distribution.domain_name}"
  }
}

output "waf_web_acl_arn" {
  description = "ARN do WAF WebACL global (escopo CLOUDFRONT)"
  value       = aws_wafv2_web_acl.wordpress.arn
}

output "security_group_ec2_id" {
  description = "ID do security group da instancia EC2"
  value       = aws_security_group.ec2.id
}

output "security_group_alb_id" {
  description = "ID do security group do ALB"
  value       = aws_security_group.alb.id
}

output "security_group_ecs_id" {
  description = "ID do security group das tasks ECS"
  value       = aws_security_group.ecs.id
}

output "security_group_efs_id" {
  description = "ID do security group dos mount targets EFS"
  value       = aws_security_group.efs.id
}

output "log_group_names" {
  description = "Nomes dos CloudWatch Log Groups por site"
  value       = { for k, v in aws_cloudwatch_log_group.site : k => v.name }
}

output "ecr_base" {
  description = "Base da URL das imagens ECR (cross-account)"
  value       = local.ecr_base
}

output "rds_endpoint" {
  description = "Endpoint do RDS MySQL"
  value       = aws_db_instance.this.address
}

output "rds_master_secret_arn" {
  description = "ARN do segredo gerenciado pelo RDS para o usuario mestre"
  value       = aws_db_instance.this.master_user_secret[0].secret_arn
}
