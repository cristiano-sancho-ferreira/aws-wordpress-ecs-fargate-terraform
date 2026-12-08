# =============================================================================
# Security Groups - ambiente WordPress
# =============================================================================

resource "aws_security_group" "alb" {
  name        = "${var.organization_name}-${var.environment}-${var.application_name}-alb-sg"
  description = "SG compartilhado - ALBs e tasks ECS WordPress"
  vpc_id      = data.aws_vpc.main.id

  tags = merge(var.common_tags, { Name = "alb-security-group" })

  lifecycle {
    create_before_destroy = true
  }
}

# ---------- Ingress ----------------------------------------------------------

resource "aws_vpc_security_group_ingress_rule" "http_cloudfront" {
  security_group_id = aws_security_group.alb.id
  description       = "HTTP de origens do CloudFront"
  ip_protocol       = "tcp"
  from_port         = 80
  to_port           = 80
  prefix_list_id    = data.aws_ec2_managed_prefix_list.cloudfront_origin_facing.id
}

resource "aws_vpc_security_group_ingress_rule" "all_vpc" {
  security_group_id = aws_security_group.alb.id
  description       = "Todo trafego interno da VPC"
  ip_protocol       = "-1"
  cidr_ipv4         = data.aws_vpc.main.cidr_block
}

resource "aws_vpc_security_group_ingress_rule" "nfs_vpc" {
  security_group_id = aws_security_group.alb.id
  description       = "NFS para mount targets EFS Cross-account (VPC peering)"
  ip_protocol       = "tcp"
  from_port         = 2049
  to_port           = 2049
  cidr_ipv4         = data.aws_vpc.main.cidr_block
}

# ---------- Egress -----------------------------------------------------------

resource "aws_vpc_security_group_egress_rule" "all_out" {
  security_group_id = aws_security_group.alb.id
  description       = "Egress irrestrito"
  ip_protocol       = "-1"
  cidr_ipv4         = "0.0.0.0/0"
}
