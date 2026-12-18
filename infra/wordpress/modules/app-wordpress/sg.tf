# =============================================================================
# Security Groups — um por camada (ALB, ECS, EFS)
# =============================================================================
# Separação por responsabilidade:
#   sg_alb  → recebe tráfego externo do CloudFront
#   sg_ecs  → recebe tráfego apenas do ALB; acessa RDS e EFS
#   sg_efs  → aceita NFS apenas das tasks ECS

# ---------- ALB --------------------------------------------------------------

resource "aws_security_group" "alb" {
  name        = "${local.name_prefix}-alb-sg"
  description = "ALB - aceita HTTP/HTTPS somente do CloudFront"
  vpc_id      = data.aws_vpc.main.id

  tags = merge(var.common_tags, { Name = "${local.name_prefix}-alb-sg" })

  lifecycle {
    create_before_destroy = true
  }
}

# REFATORAR
resource "aws_vpc_security_group_ingress_rule" "alb_http_cloudfront" {
  security_group_id = aws_security_group.alb.id
  description       = "HTTP do CloudFront"
  ip_protocol       = "tcp"
  from_port         = 80
  to_port           = 80
  cidr_ipv4         = "0.0.0.0/0"
  # prefix_list_id    = data.aws_ec2_managed_prefix_list.cloudfront_origin_facing.id
}

resource "aws_vpc_security_group_egress_rule" "alb_all_out" {
  security_group_id = aws_security_group.alb.id
  description       = "Egress irrestrito"
  ip_protocol       = "-1"
  cidr_ipv4         = "0.0.0.0/0"
}

# ---------- ECS tasks --------------------------------------------------------

resource "aws_security_group" "ecs" {
  name        = "${local.name_prefix}-ecs-sg"
  description = "ECS tasks - aceita trafego do ALB; acessa RDS e EFS"
  vpc_id      = data.aws_vpc.main.id

  tags = merge(var.common_tags, { Name = "${local.name_prefix}-ecs-sg" })

  lifecycle {
    create_before_destroy = true
  }
}

resource "aws_vpc_security_group_ingress_rule" "ecs_from_alb" {
  security_group_id            = aws_security_group.ecs.id
  description                  = "HTTP do ALB"
  ip_protocol                  = "tcp"
  from_port                    = 80
  to_port                      = 80
  referenced_security_group_id = aws_security_group.alb.id
}

resource "aws_vpc_security_group_egress_rule" "ecs_all_out" {
  security_group_id = aws_security_group.ecs.id
  description       = "Egress irrestrito"
  ip_protocol       = "-1"
  cidr_ipv4         = "0.0.0.0/0"
}

# ---------- EFS mount targets ------------------------------------------------

resource "aws_security_group" "efs" {
  name        = "${local.name_prefix}-efs-sg"
  description = "EFS - aceita NFS somente das tasks ECS"
  vpc_id      = data.aws_vpc.main.id

  tags = merge(var.common_tags, { Name = "${local.name_prefix}-efs-sg" })

  lifecycle {
    create_before_destroy = true
  }
}

resource "aws_vpc_security_group_ingress_rule" "efs_from_ecs" {
  security_group_id            = aws_security_group.efs.id
  description                  = "NFS das tasks ECS"
  ip_protocol                  = "tcp"
  from_port                    = 2049
  to_port                      = 2049
  referenced_security_group_id = aws_security_group.ecs.id
}

resource "aws_vpc_security_group_egress_rule" "efs_all_out" {
  security_group_id = aws_security_group.efs.id
  description       = "Egress irrestrito"
  ip_protocol       = "-1"
  cidr_ipv4         = "0.0.0.0/0"
}


# ---------- RDS --------------------------------------------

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
  referenced_security_group_id = aws_security_group.ecs.id
}

resource "aws_vpc_security_group_egress_rule" "rds_all_out" {
  security_group_id = aws_security_group.rds.id
  description       = "Egress para atualizacoes e servicos AWS"
  ip_protocol       = "-1"
  cidr_ipv4         = "0.0.0.0/0"
}

# ---------- Acesso EC2 → RDS e EFS ------------------------------------------

resource "aws_security_group" "ec2" {
  name        = "${local.name_prefix}-ec2-sg"
  description = "EC2 SFTP - acessa RDS e EFS"
  vpc_id      = data.aws_vpc.main.id

  tags = merge(var.common_tags, { Name = "${local.name_prefix}-ec2-sg" })

  lifecycle {
    create_before_destroy = true
  }
}

resource "aws_vpc_security_group_egress_rule" "ec2_all_out" {
  security_group_id = aws_security_group.ec2.id
  description       = "Egress irrestrito"
  ip_protocol       = "-1"
  cidr_ipv4         = "0.0.0.0/0"
}

resource "aws_vpc_security_group_ingress_rule" "rds_from_ec2" {
  security_group_id            = aws_security_group.rds.id
  description                  = "MySQL da instancia EC2"
  ip_protocol                  = "tcp"
  from_port                    = 3306
  to_port                      = 3306
  referenced_security_group_id = aws_security_group.ec2.id
}

resource "aws_vpc_security_group_ingress_rule" "efs_from_ec2" {
  security_group_id            = aws_security_group.efs.id
  description                  = "NFS da instancia EC2"
  ip_protocol                  = "tcp"
  from_port                    = 2049
  to_port                      = 2049
  referenced_security_group_id = aws_security_group.ec2.id
}
