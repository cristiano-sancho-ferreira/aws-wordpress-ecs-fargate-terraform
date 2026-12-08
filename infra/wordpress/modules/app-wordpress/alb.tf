# =============================================================================
# ALB, Target Groups, Listeners, WAF e CloudFront - 4 sites WordPress
# =============================================================================

# ---------- Application Load Balancers ---------------------------------------

resource "aws_lb" "site" {
  for_each = var.sites

  name                       = each.value.alb_name
  load_balancer_type         = "application"
  internal                   = false
  security_groups            = [aws_security_group.alb.id]
  subnets                    = data.aws_subnets.public.ids
  drop_invalid_header_fields = true
  ip_address_type            = "ipv4"

  tags = merge(var.common_tags, { Name = each.value.alb_name })
}

# ---------- Target Groups ----------------------------------------------------

resource "aws_lb_target_group" "site" {
  for_each = var.sites

  name        = each.value.target_group_name
  port        = 80
  protocol    = "HTTP"
  target_type = "ip"
  vpc_id      = data.aws_vpc.main.id

  deregistration_delay = 300

  health_check {
    path                = each.value.health_check_path
    protocol            = "HTTP"
    port                = "80"
    interval            = 30
    healthy_threshold   = 2
    unhealthy_threshold = 2
    timeout             = 10
    matcher             = "200,301,302"
  }

  tags = merge(var.common_tags, { Name = each.value.target_group_name })
}

# ---------- Listener HTTP:80 -------------------------------------------------
# Sites com http_listener_forward=true: forward para TG.
# Sites com http_listener_forward=false: fixed-response 403 (forca HTTPS).

resource "aws_lb_listener" "http" {
  for_each = {
    for k, v in var.sites : k => v
    if v.http_listener_forward || !local.is_production
  }

  load_balancer_arn = aws_lb.site[each.key].arn
  port              = 80
  protocol          = "HTTP"

  default_action {
    type             = "forward"
    target_group_arn = aws_lb_target_group.site[each.key].arn
  }

  tags = merge(var.common_tags, { Name = "${each.value.alb_name}-http" })
}

resource "aws_lb_listener" "http_fixed" {
  for_each = {
    for k, v in var.sites : k => v
    if !v.http_listener_forward && local.is_production
  }

  load_balancer_arn = aws_lb.site[each.key].arn
  port              = 80
  protocol          = "HTTP"

  default_action {
    type = "fixed-response"
    fixed_response {
      content_type = "text/plain"
      message_body = "Use HTTPS"
      status_code  = "403"
    }
  }

  tags = merge(var.common_tags, { Name = "${each.value.alb_name}-http-fixed" })
}

# ---------- Listener HTTPS:443 -----------------------------------------------
# Politica TLS13-1-2-2021-06 (debito tecnico #6 — anterior: ELBSecurityPolicy-2016-08)

resource "aws_lb_listener" "https" {
  for_each = local.is_production ? var.sites : {}

  load_balancer_arn = aws_lb.site[each.key].arn
  port              = 443
  protocol          = "HTTPS"
  ssl_policy        = "ELBSecurityPolicy-TLS13-1-2-2021-06"
  certificate_arn   = var.certificate_arn

  default_action {
    type             = "forward"
    target_group_arn = aws_lb_target_group.site[each.key].arn
  }

  tags = merge(var.common_tags, { Name = "${each.value.alb_name}-https" })
}

# ---------- WAF WebACL (escopo CLOUDFRONT — deve ficar em us-east-1) ---------

resource "aws_wafv2_web_acl" "wordpress" {
  provider = aws.us_east_1
  name     = "web-acl-wordpress"
  scope    = "CLOUDFRONT"

  default_action {
    allow {}
  }

  rule {
    name     = "ip-reputation"
    priority = 0
    override_action {
      none {}
    }
    statement {
      managed_rule_group_statement {
        name        = "AWSManagedRulesAmazonIpReputationList"
        vendor_name = "AWS"
      }
    }
    visibility_config {
      cloudwatch_metrics_enabled = true
      metric_name                = "web-acl-wordpress-ip-reputation"
      sampled_requests_enabled   = true
    }
  }

  rule {
    name     = "common"
    priority = 1
    override_action {
      none {}
    }
    statement {
      managed_rule_group_statement {
        name        = "AWSManagedRulesCommonRuleSet"
        vendor_name = "AWS"
      }
    }
    visibility_config {
      cloudwatch_metrics_enabled = true
      metric_name                = "web-acl-wordpress-common"
      sampled_requests_enabled   = true
    }
  }

  rule {
    name     = "wordpress"
    priority = 2
    override_action {
      none {}
    }
    statement {
      managed_rule_group_statement {
        name        = "AWSManagedRulesWordPressRuleSet"
        vendor_name = "AWS"
      }
    }
    visibility_config {
      cloudwatch_metrics_enabled = true
      metric_name                = "web-acl-wordpress-wordpress"
      sampled_requests_enabled   = true
    }
  }

  rule {
    name     = "rate-limit"
    priority = 3
    action {
      block {}
    }
    statement {
      rate_based_statement {
        limit              = var.waf_rate_limit
        aggregate_key_type = "IP"
      }
    }
    visibility_config {
      cloudwatch_metrics_enabled = true
      metric_name                = "web-acl-wordpress-rate-limit"
      sampled_requests_enabled   = true
    }
  }

  visibility_config {
    cloudwatch_metrics_enabled = true
    metric_name                = "web-acl-wordpress"
    sampled_requests_enabled   = true
  }

  tags = merge(var.common_tags, { Name = "web-acl-wordpress" })
}

# ---------- CloudFront -------------------------------------------------------
# Uma distribuicao por site usa alias/certificado ACM. Somente PRD conecta
# ao ALB por HTTPS; os demais ambientes usam HTTP na origem.
# TTL = 0: sem cache de conteudo dinamico (WordPress) — apenas edge TLS/WAF.

resource "aws_cloudfront_distribution" "site" {
  provider = aws.us_east_1
  for_each = var.sites

  enabled             = true
  is_ipv6_enabled     = true
  comment             = each.value.domain_name
  web_acl_id          = aws_wafv2_web_acl.wordpress.arn
  default_root_object = each.value.default_root_object

  aliases = [each.value.domain_name]

  origin {
    domain_name = aws_lb.site[each.key].dns_name
    origin_id   = "alb-${each.key}"

    custom_origin_config {
      http_port              = 80
      https_port             = 443
      origin_protocol_policy = local.is_production ? "https-only" : "http-only"
      origin_ssl_protocols   = ["TLSv1.2"]
    }
  }

  default_cache_behavior {
    target_origin_id       = "alb-${each.key}"
    viewer_protocol_policy = "redirect-to-https"
    allowed_methods        = ["DELETE", "GET", "HEAD", "OPTIONS", "PATCH", "POST", "PUT"]
    cached_methods         = ["GET", "HEAD"]
    compress               = true

    forwarded_values {
      query_string = true
      headers      = ["*"]
      cookies {
        forward = "all"
      }
    }

    min_ttl     = 0
    default_ttl = 0
    max_ttl     = 0
  }

  restrictions {
    geo_restriction {
      restriction_type = "none"
    }
  }

  viewer_certificate {
    cloudfront_default_certificate = false
    acm_certificate_arn            = var.certificate_arn
    ssl_support_method             = "sni-only"
    minimum_protocol_version       = "TLSv1.2_2021"
  }

  tags = merge(var.common_tags, { Name = each.value.domain_name })
}
