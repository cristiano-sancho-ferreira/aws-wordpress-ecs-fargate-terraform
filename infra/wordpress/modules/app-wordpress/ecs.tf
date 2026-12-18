# =============================================================================
# ECS — Cluster, Task Definitions e Services (sites WordPress)
# =============================================================================

resource "aws_cloudwatch_log_group" "site" {
  for_each = var.sites

  name              = "/ecs/${each.value.task_family}"
  retention_in_days = 7

  tags = merge(var.common_tags, { Name = "/ecs/${each.value.task_family}" })
}

# ---------- Cluster ----------------------------------------------------------

resource "aws_ecs_cluster" "main" {
  name = "${var.organization_name}-${var.environment}-${var.application_name}-cluster"

  setting {
    name  = "containerInsights"
    value = "enabled"
  }

  tags = merge(var.common_tags, {
    Name = "${var.organization_name}-${var.environment}-${var.application_name}-cluster"
  })
}

# ---------- Task Definitions -------------------------------------------------
# Uma task definition por site. Cada uma monta o EFS correspondente em
# /var/www/html/ com transit encryption habilitado.

resource "aws_ecs_task_definition" "site" {
  for_each = var.sites

  family                   = each.value.task_family
  requires_compatibilities = ["FARGATE"]
  network_mode             = "awsvpc"
  cpu                      = each.value.task_cpu
  memory                   = each.value.task_memory
  execution_role_arn       = aws_iam_role.execution.arn
  task_role_arn            = aws_iam_role.task.arn

  container_definitions = jsonencode([{
    name      = each.value.container_name
    image     = "${local.ecr_base}:${each.value.image_tag}"
    essential = true

    portMappings = [
      { containerPort = 80, protocol = "tcp" },
      { containerPort = 443, protocol = "tcp" },
    ]

    mountPoints = [{
      sourceVolume  = "efs-wordpress"
      containerPath = "/var/www/html/"
      readOnly      = false
    }]

    secrets = [
      # Secret criado automaticamente pelo RDS via manage_master_user_password.
      {
        name      = "DB_PASSWORD"
        valueFrom = "${aws_db_instance.this.master_user_secret[0].secret_arn}:password::"
      },
      {
        name      = "DB_USER"
        valueFrom = "${aws_db_instance.this.master_user_secret[0].secret_arn}:username::"
      }
    ]

    environment = concat(
      [
        { name = "DB_HOST", value = "${aws_db_instance.this.address}:${aws_db_instance.this.port}" },
        { name = "WP_SITEURL", value = "${each.value.domain_name}" },
        { name = "DB_NAME_AR", value = each.value.db_name_ar },
        { name = "DB_NAME_EC", value = each.value.db_name_ec },
        { name = "DB_NAME", value = each.value.db_name }
      ]
    )

    logConfiguration = {
      logDriver = "awslogs"
      options = {
        "awslogs-group"         = aws_cloudwatch_log_group.site[each.key].name
        "awslogs-region"        = var.region
        "awslogs-stream-prefix" = each.value.container_name
      }
    }

    healthCheck = {
      command     = ["CMD-SHELL", "curl --head -fsS http://localhost:80/wp-config.php >> /var/log/wp-health.log 2>&1 || exit 0"]
      interval    = 30
      timeout     = 5
      retries     = 3
      startPeriod = 120
    }
  }])

  volume {
    name = "efs-wordpress"
    efs_volume_configuration {
      file_system_id          = aws_efs_file_system.site[each.key].id
      root_directory          = "/"
      transit_encryption      = "ENABLED"
      transit_encryption_port = 2049
    }
  }

  tags = merge(var.common_tags, { Name = each.value.task_family })
}

# ---------- ECS Services -----------------------------------------------------

resource "aws_ecs_service" "site" {
  for_each = var.sites

  name            = each.value.service_name
  cluster         = aws_ecs_cluster.main.id
  task_definition = aws_ecs_task_definition.site[each.key].arn
  launch_type     = "FARGATE"
  desired_count   = 1

  deployment_circuit_breaker {
    enable   = true
    rollback = true
  }

  deployment_minimum_healthy_percent = each.value.deployment_min_percent
  deployment_maximum_percent         = each.value.deployment_max_percent

  # grace period para WordPress inicializar
  health_check_grace_period_seconds = 120

  enable_execute_command = true

  network_configuration {
    subnets          = data.aws_subnets.private.ids
    security_groups  = [aws_security_group.alb.id]
    assign_public_ip = false
  }

  load_balancer {
    target_group_arn = aws_lb_target_group.site[each.key].arn
    container_name   = each.value.container_name
    container_port   = 80
  }

  propagate_tags          = "SERVICE"
  enable_ecs_managed_tags = true

  tags = merge(var.common_tags, { Name = each.value.service_name })

  # Evita que o Terraform recrie o serviço ao mudar a task definition
  # (rolling update é feito pelo ECS automaticamente)
  # lifecycle {
  #   ignore_changes = [task_definition]
  # }

  depends_on = [
    aws_lb_listener.http,
  ]
}
