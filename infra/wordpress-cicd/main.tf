##############################################
# Variable Locals
##############################################
locals {
  common_tags = merge(
    var.common_tags,
    {
      Organization = var.organization_name
      Environment  = var.environment
      Application  = var.application_name
      Project      = "Portal WordPress"
    }
  )
  application           = var.application_name
  codebuild_assume_role = "arn:aws:iam::${data.aws_caller_identity.current.account_id}:role/${var.organization_name}-codebuild-cross-account-role"

  # Mapeamento branch → ambiente
  pipelines = {
    dev = {
      branch = "develop"
      env    = "dev"
    }
    prd = {
      branch = "main"
      env    = "prd"
    }
  }
}

##############################################
# CodeBuild — 4 projetos (plan/apply × dev/prd)
##############################################
resource "aws_codebuild_project" "build_project_plan" {
  for_each = local.pipelines

  name          = join("-", [var.organization_name, local.application, each.key, "deploy-plan"])
  description   = "CodeBuild para ${var.repo_name} (${each.value.env})"
  service_role  = local.codebuild_assume_role
  build_timeout = var.build_timeout

  artifacts {
    type = "CODEPIPELINE"
  }

  environment {
    compute_type    = var.build_compute_type
    image           = var.build_image
    type            = "LINUX_CONTAINER"
    privileged_mode = var.build_privileged_override

    environment_variable {
      name  = "TF_COMMAND"
      value = "apply"
      type  = "PLAINTEXT"
    }
    environment_variable {
      name  = "TF_VERSION"
      value = "1.15.9"
      type  = "PLAINTEXT"
    }
    environment_variable {
      name  = "ACCOUNT_ID"
      value = data.aws_caller_identity.current.account_id
      type  = "PLAINTEXT"
    }
    environment_variable {
      name  = "TF_BUCKET"
      value = var.state_bucket_name
      type  = "PLAINTEXT"
    }
    environment_variable {
      name  = "ENV"
      value = each.value.env
      type  = "PLAINTEXT"
    }
  }

  source {
    type      = "CODEPIPELINE"
    buildspec = "buildspec-plan.yaml"
  }

  tags = merge(local.common_tags, { Environment = each.value.env })
}


resource "aws_codebuild_project" "build_project" {
  for_each = local.pipelines

  name          = join("-", [var.organization_name, local.application, each.key, "deploy-apply"])
  description   = "CodeBuild para ${var.repo_name} (${each.value.env})"
  service_role  = local.codebuild_assume_role
  build_timeout = var.build_timeout

  artifacts {
    type = "CODEPIPELINE"
  }

  environment {
    compute_type    = var.build_compute_type
    image           = var.build_image
    type            = "LINUX_CONTAINER"
    privileged_mode = var.build_privileged_override

    environment_variable {
      name  = "TF_COMMAND"
      value = "apply"
      type  = "PLAINTEXT"
    }
    environment_variable {
      name  = "TF_VERSION"
      value = "1.15.9"
      type  = "PLAINTEXT"
    }
    environment_variable {
      name  = "ACCOUNT_ID"
      value = data.aws_caller_identity.current.account_id
      type  = "PLAINTEXT"
    }
    environment_variable {
      name  = "TF_BUCKET"
      value = var.state_bucket_name
      type  = "PLAINTEXT"
    }
    environment_variable {
      name  = "ENV"
      value = each.value.env
      type  = "PLAINTEXT"
    }
  }

  source {
    type      = "CODEPIPELINE"
    buildspec = "buildspec.yaml"
  }

  tags = merge(local.common_tags, { Environment = each.value.env })
}

##############################################
# CodePipeline — um pipeline por ambiente
##############################################
resource "aws_codepipeline" "codepipeline" {
  for_each = local.pipelines

  name          = join("-", [var.organization_name, "wp", local.application, each.key, "pipeline"])
  role_arn      = aws_iam_role.codepipeline_role[each.key].arn
  pipeline_type = "V2"
  tags          = merge(local.common_tags, { Environment = each.value.env })

  artifact_store {
    location = data.aws_s3_bucket.codepipeline_bucket.bucket
    type     = "S3"
  }

  stage {
    name = "Source"

    action {
      name             = "Source"
      category         = "Source"
      owner            = "AWS"
      provider         = "CodeCommit"
      version          = "1"
      output_artifacts = ["${local.application}_${each.key}_source_output"]

      configuration = {
        RepositoryName = var.repo_name
        BranchName     = each.value.branch
      }
    }
  }

  stage {
    name = "Plan"

    action {
      name             = "Plan"
      category         = "Build"
      owner            = "AWS"
      provider         = "CodeBuild"
      input_artifacts  = ["${local.application}_${each.key}_source_output"]
      output_artifacts = ["${local.application}_${each.key}_plan_output"]
      version          = "1"

      configuration = {
        ProjectName = aws_codebuild_project.build_project_plan[each.key].name
      }
    }
  }

  dynamic "stage" {
    for_each = each.key == "prd" ? [1] : []
    content {
      name = "Approve"

      action {
        name     = "Approve"
        category = "Approval"
        owner    = "AWS"
        provider = "Manual"
        version  = "1"

        configuration = {
          CustomData      = "Revise o Terraform plan antes de aprovar o apply em produção."
          NotificationArn = data.aws_sns_topic.approval.arn
        }
      }
    }
  }

  stage {
    name = "Apply"

    action {
      name             = "Apply"
      category         = "Build"
      owner            = "AWS"
      provider         = "CodeBuild"
      input_artifacts  = ["${local.application}_${each.key}_source_output"]
      output_artifacts = ["${local.application}_${each.key}_apply_output"]
      version          = "1"

      configuration = {
        ProjectName = aws_codebuild_project.build_project[each.key].name
      }
    }
  }
}

##############################################
# IAM — uma role por pipeline
##############################################
resource "aws_iam_role" "codepipeline_role" {
  for_each = local.pipelines

  name = join("-", [var.organization_name, local.application, each.key, data.aws_region.current.region, "pipeline-role"])

  assume_role_policy = jsonencode({
    Version = "2012-10-17"
    Statement = [{
      Effect    = "Allow"
      Principal = { Service = "codepipeline.amazonaws.com" }
      Action    = "sts:AssumeRole"
    }]
  })

  tags = merge(local.common_tags, { Environment = each.value.env })
}

resource "aws_iam_role_policy" "codepipeline_policy" {
  for_each = local.pipelines

  name = join("-", [var.organization_name, local.application, each.key, data.aws_region.current.region, "pipeline-policy"])
  role = aws_iam_role.codepipeline_role[each.key].id

  policy = jsonencode({
    Version = "2012-10-17"
    Statement = [
      {
        Effect = "Allow"
        Action = [
          "s3:GetObject",
          "s3:GetObjectVersion",
          "s3:GetBucketVersioning",
          "s3:PutObjectAcl",
          "s3:PutObject"
        ]
        Resource = [
          "${data.aws_s3_bucket.codepipeline_bucket.arn}",
          "${data.aws_s3_bucket.codepipeline_bucket.arn}/*"
        ]
      },
      {
        Effect = "Allow"
        Action = [
          "codecommit:CancelUploadArchive",
          "codecommit:GetBranch",
          "codecommit:GetCommit",
          "codecommit:GetUploadArchiveStatus",
          "codecommit:UploadArchive"
        ]
        Resource = "*"
      },
      {
        Effect = "Allow"
        Action = [
          "codebuild:BatchGetBuilds",
          "codebuild:StartBuild"
        ]
        Resource = "*"
      },
      {
        Effect   = "Allow"
        Action   = ["codepipeline:PutApprovalResult"]
        Resource = "*"
      },
      {
        Effect   = "Allow"
        Action   = ["sns:Publish"]
        Resource = data.aws_sns_topic.approval.arn
      }
    ]
  })
}
