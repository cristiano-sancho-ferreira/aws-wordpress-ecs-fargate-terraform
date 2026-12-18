# =============================================================================
# RDS MySQL - 
# =============================================================================

resource "aws_db_subnet_group" "rds" {
  name        = "${local.name_prefix}-mysql-subnet-group"
  description = "Subnets privadas do RDS MySQL"
  subnet_ids  = data.aws_subnets.private.ids

  lifecycle {
    precondition {
      condition     = length(data.aws_subnets.private.ids) >= 2
      error_message = "O RDS requer pelo menos duas subnets privadas."
    }
  }

  tags = merge(var.common_tags, { Name = "${local.name_prefix}-mysql-subnet-group" })
}

resource "aws_db_instance" "this" {
  identifier                   = "${local.name_prefix}-mysql-rds"
  engine                       = "mysql"
  engine_version               = "8.4.11"
  instance_class               = var.environment == "prd" ? "db.t4g.micro" : "db.t4g.micro"
  parameter_group_name         = "default.mysql8.4"
  allocated_storage            = 20
  max_allocated_storage        = 100
  storage_type                 = "gp3"
  storage_encrypted            = true
  multi_az                     = false
  publicly_accessible          = false
  db_subnet_group_name         = aws_db_subnet_group.rds.name
  vpc_security_group_ids       = [aws_security_group.rds.id]
  username                     = "admin"
  manage_master_user_password  = true
  backup_retention_period      = var.environment == "prd" ? 14 : 1
  backup_window                = "03:00-04:00"
  deletion_protection          = var.environment == "prd"
  skip_final_snapshot          = var.environment != "prd"
  final_snapshot_identifier    = var.environment == "prd" ? "${local.name_prefix}-mysql-final-snp" : null
  copy_tags_to_snapshot        = true
  performance_insights_enabled = false
  auto_minor_version_upgrade   = true
  apply_immediately            = false

  # lifecycle {
  #   prevent_destroy = true
  # }

  tags = merge(var.common_tags, { Name = "${local.name_prefix}-mysql-rds" })
}
