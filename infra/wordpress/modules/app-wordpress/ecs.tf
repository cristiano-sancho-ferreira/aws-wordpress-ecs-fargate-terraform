# =============================================================================
# ECS — Cluster, Task Definitions e Services (4 sites WordPress)
# =============================================================================

# ---------- CloudWatch Log Groups --------------------------------------------
# DÉBITO TÉCNICO #2: tasks atuais não têm logConfiguration.
# Log groups criados aqui para serem associados nas novas revisões das tasks.
# A primeira aplicação do IaC criará os log groups; a nova task definition
# revision ativará o envio de logs. Retenção de 7 dias como baseline.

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
#
# DÉBITO TÉCNICO #2 (logs): logConfiguration adicionada aqui.
#   Impacto: nova revisão da task; o ECS service fará rolling update (1 task,
#   min 100% / max 200% = nova task sobe antes da antiga descer → sem downtime).
#
# DÉBITO TÉCNICO #3 (circuit breaker): habilitado com rollback aqui.
#
# DÉBITO TÉCNICO #9 (health check grace period): definido como 120s aqui
#   para dar tempo ao WordPress inicializar antes do ALB checar saúde.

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

  # DÉBITO TÉCNICO #3: circuit breaker habilitado com rollback
  deployment_circuit_breaker {
    enable   = true
    rollback = true
  }

  deployment_minimum_healthy_percent = each.value.deployment_min_percent
  deployment_maximum_percent         = each.value.deployment_max_percent

  # DÉBITO TÉCNICO #9: grace period para WordPress inicializar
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
    aws_lb_listener.http_fixed,
  ]
}
