# =============================================================================
# EFS — um file system por site WordPress
# =============================================================================
# ATENÇÃO: cada EFS contém os arquivos do WordPress (/var/www/html).
# Perder um EFS significa perder o site. NUNCA destruir sem backup confirmado.
#
# DÉBITO TÉCNICO #4:
#   Cada EFS tem apenas 1 mount target (1 AZ). Adicionar mount target em
#   segunda AZ para redundância — operação sem downtime, mas requer
#   atualização do ECS service para usar subnets de ambas as AZs.
# =============================================================================

resource "aws_efs_file_system" "site" {
  for_each = var.sites

  # IDs dos EFS existentes são fixados no prd.tfvars via `efs_id` em cada site.
  # Este recurso será importado — não criará um novo EFS.
  creation_token   = "efs-${each.key}"
  performance_mode = "generalPurpose"
  throughput_mode  = "elastic"
  encrypted        = true

  lifecycle_policy {
    transition_to_ia = "AFTER_30_DAYS"
  }

  tags = merge(var.common_tags, { Name = "efs-${each.key}" })
}

# ---------- Mount targets -----------------------------------------------------
# Cada site tem exatamente 1 mount target na subnet configurada (estado atual).
# Para adicionar redundância: duplicar com `efs_mount_subnet_id_b` futuramente.

resource "aws_efs_mount_target" "site" {
  for_each = var.sites

  file_system_id  = aws_efs_file_system.site[each.key].id
  subnet_id       = data.aws_subnets.private.ids[0]
  security_groups = [aws_security_group.alb.id]
}
