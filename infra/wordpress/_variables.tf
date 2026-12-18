variable "region" {
  description = "Região AWS de deploy"
  type        = string
  default     = "us-east-1"
}

variable "environment" {
  description = "Ambiente (prd, dev)"
  type        = string
}

variable "account_client" {
  description = "ID da conta AWS alvo"
  type        = string
}

variable "organization_name" {
  description = "Nome da organização (prefixo de todos os recursos)"
  type        = string
}

variable "application_name" {
  description = "Nome da aplicação"
  type        = string
}

variable "common_tags" {
  description = "Tags padrão aplicadas a todos os recursos via default_tags do provider"
  type        = map(string)
  default = {
    ManagedBy  = "terraform"
    Owner      = "sancho"
    aws-apn-id = "pc:00000000000"
  }
}

# ── Imagens ECR ──────────────────────────────────────────────────────────────
variable "ecr_account_id" {
  description = "ID da conta AWS que hospeda o repositório ECR de imagens WordPress (cross-account)"
  type        = string
}

variable "ecr_region" {
  description = "Região do repositório ECR"
  type        = string
  default     = "us-east-1"
}

# ── Certificado ACM manual, exclusivo para PRD ────────────────────────────────
variable "certificate_arn" {
  description = "ARN do certificado ACM criado manualmente para PRD."
  type        = string
}

# ── WAF ───────────────────────────────────────────────────────────────────────
variable "waf_rate_limit" {
  description = "Requisicoes por 5 minutos por IP antes de bloquear"
  type        = number
  default     = 2000
}

variable "domain_name" {
  description = "Domain name for the application"
  type        = string
  default     = "xpto.com"
}
