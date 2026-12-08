# =============================================================================
# IAM — Roles compartilhadas pelas 4 task definitions WordPress
# =============================================================================
# DÉBITO TÉCNICO CONHECIDO:
#   task_role_arn tem Allow *:* em * (acesso total).
#   Manter idêntico ao existente para garantir o import sem quebrar o serviço.
#   Reduzir ao mínimo necessário em sprint dedicada de hardening IAM.
# =============================================================================

# ---------- Trust policy compartilhada (ecs-tasks.amazonaws.com) -------------
data "aws_iam_policy_document" "ecs_assume" {
  statement {
    effect  = "Allow"
    actions = ["sts:AssumeRole"]
    principals {
      type        = "Service"
      identifiers = ["ecs-tasks.amazonaws.com"]
    }
  }
}

# ---------- Execution Role ---------------------------------------------------
# Permite ao agente ECS: pull de imagem no ECR, escrita de logs no CloudWatch,
# leitura de segredos no Secrets Manager e operações EFS.
resource "aws_iam_role" "execution" {
  name               = "${var.organization_name}-${var.environment}-${var.application_name}-ecs_execution_role"
  assume_role_policy = data.aws_iam_policy_document.ecs_assume.json
  tags               = merge(var.common_tags, { Name = "${var.organization_name}-${var.environment}-${var.application_name}-ecs_execution_role" })
}

resource "aws_iam_role_policy" "execution" {
  name = "ecs_execution_role_policy"
  role = aws_iam_role.execution.id

  policy = jsonencode({
    Version = "2012-10-17"
    Statement = [
      {
        Sid    = "ECRPull"
        Effect = "Allow"
        Action = [
          "ecr:GetDownloadUrlForLayer",
          "ecr:BatchGetImage",
          "ecr:BatchCheckLayerAvailability",
          "ecr:GetAuthorizationToken",
        ]
        Resource = "*"
      },
      {
        Sid    = "Logs"
        Effect = "Allow"
        Action = [
          "logs:CreateLogStream",
          "logs:PutLogEvents",
        ]
        Resource = "*"
      },
      {
        Sid      = "SecretsManager"
        Effect   = "Allow"
        Action   = ["secretsmanager:GetSecretValue"]
        Resource = "*"
      },
      {
        Sid      = "KMS"
        Effect   = "Allow"
        Action   = ["kms:Decrypt"]
        Resource = "*"
      },
      {
        Sid    = "EFS"
        Effect = "Allow"
        Action = [
          "elasticfilesystem:ClientMount",
          "elasticfilesystem:ClientWrite",
          "elasticfilesystem:DescribeMountTargets",
          "elasticfilesystem:DescribeFileSystems",
          "elasticfilesystem:DescribeMountTargetSecurityGroups",
          "elasticfilesystem:ModifyMountTargetSecurityGroups",
          "elasticfilesystem:PutAccountPreferences",
          "elasticfilesystem:CreateFileSystem",
          "elasticfilesystem:DescribeAccountPreferences",
        ]
        Resource = "*"
      },
    ]
  })
}

# ---------- Task Role --------------------------------------------------------
# Role assumida pelo container em execução.
# DÉBITO: inline policy com Allow *:* — reduzir ao mínimo necessário.
resource "aws_iam_role" "task" {
  name               = "${var.organization_name}-${var.environment}-${var.application_name}-ecs_task_role"
  assume_role_policy = data.aws_iam_policy_document.ecs_assume.json
  tags               = merge(var.common_tags, { Name = "${var.organization_name}-${var.environment}-${var.application_name}-ecs_task_role" })
}

resource "aws_iam_role_policy" "task" {
  name = "task_role_arn_policy"
  role = aws_iam_role.task.id

  # TODO: reduzir ao mínimo necessário para cada site WordPress.
  # Manter *:* apenas durante a migração para não quebrar o comportamento atual.
  policy = jsonencode({
    Version = "2012-10-17"
    Statement = [{
      Sid      = "AllowAll"
      Effect   = "Allow"
      Action   = ["*"]
      Resource = ["*"]
    }]
  })
}
