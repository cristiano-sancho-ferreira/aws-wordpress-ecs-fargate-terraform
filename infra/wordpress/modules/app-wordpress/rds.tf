# =============================================================================
# RDS MySQL - 
# =============================================================================

resource "aws_security_group" "rds" {
  name        = "${local.name_prefix}-mysql-sg"
  description = "Acesso MySQL a partir das tasks ECS"
  vpc_id      = data.aws_vpc.main.id

  tags = merge(var.common_tags, { Name = "${local.name_prefix}-mysql-sg" })
}

resource "aws_vpc_security_group_ingress_rule" "rds_mysql_from_ecs" {
  security_group_id            = aws_security_group.rds.id
  description                  = "MySQL das tasks ECS"
  ip_protocol                  = "tcp"
  from_port                    = 3306
  to_port                      = 3306
  referenced_security_group_id = aws_security_group.alb.id
}

resource "aws_vpc_security_group_egress_rule" "rds_all_out" {
  security_group_id = aws_security_group.rds.id
  description       = "Egress para atualizacoes e servicos AWS"
  ip_protocol       = "-1"
  cidr_ipv4         = "0.0.0.0/0"
}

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
  backup_retention_period      = 7
  copy_tags_to_snapshot        = true
  performance_insights_enabled = false
  auto_minor_version_upgrade   = true
  deletion_protection          = true
  skip_final_snapshot          = false
  final_snapshot_identifier    = "${local.name_prefix}-mysql-final-snp-destroy"
  apply_immediately            = false

  # lifecycle {
  #   prevent_destroy = true
  # }

  tags = merge(var.common_tags, { Name = "${local.name_prefix}-mysql-rds" })
}
