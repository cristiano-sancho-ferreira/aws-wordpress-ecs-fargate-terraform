# =============================================================================
# EFS — um file system por site WordPress
# =============================================================================
# ATENÇÃO: cada EFS contém os arquivos do WordPress (/var/www/html).
# Perder um EFS significa perder o site. NUNCA destruir sem backup confirmado.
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
# Dois mount targets por site (uma por AZ) para redundância.
# Operação sem downtime — o EFS aceita conexões de ambas as AZs simultaneamente.

resource "aws_efs_mount_target" "site_a" {
  for_each = var.sites

  file_system_id  = aws_efs_file_system.site[each.key].id
  subnet_id       = data.aws_subnets.private.ids[0]
  security_groups = [aws_security_group.efs.id]
}

resource "aws_efs_mount_target" "site_b" {
  for_each = var.sites

  file_system_id  = aws_efs_file_system.site[each.key].id
  subnet_id       = data.aws_subnets.private.ids[1]
  security_groups = [aws_security_group.efs.id]
}


resource "aws_efs_backup_policy" "site" {
  for_each       = var.sites
  file_system_id = aws_efs_file_system.site[each.key].id

  backup_policy {
    status = var.environment == "prd1" ? "ENABLED" : "DISABLED"
  }
}
