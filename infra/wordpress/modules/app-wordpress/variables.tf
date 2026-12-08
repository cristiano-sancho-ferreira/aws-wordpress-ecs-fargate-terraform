variable "organization_name" {
  description = "Nome da organização (prefixo de todos os recursos)"
  type        = string
}

variable "application_name" {
  description = "Nome da aplicação"
  type        = string
}

variable "environment" {
  description = "Ambiente (prd, dev)"
  type        = string
}

variable "region" {
  description = "Região AWS"
  type        = string
}

variable "common_tags" {
  description = "Tags padrão"
  type        = map(string)
}

# ── Imagens ECR ───────────────────────────────────────────────────────────────
variable "ecr_account_id" {
  description = "ID da conta AWS que hospeda o repositório ECR de imagens WordPress"
  type        = string
}

variable "ecr_region" {
  description = "Região do repositório ECR"
  type        = string
  default     = "us-east-1"
}

# ── Certificado ACM ───────────────────────────────────────────────────────────
variable "certificate_arn" {
  description = "ARN do certificado ACM do ALB"
  type        = string
}

# ── WAF ───────────────────────────────────────────────────────────────────────
variable "waf_rate_limit" {
  description = "Requisicoes por 5 minutos por IP antes de bloquear"
  type        = number
}

# ── Sites WordPress ───────────────────────────────────────────────────────────
# Cada entrada representa um site independente com seu próprio ECS service,
# ALB, target group e EFS. CloudFront e WAF são gerenciados fora desta stack.
variable "sites" {
  description = "Mapa de sites WordPress. Chave = identificador lógico do site."
  type = map(object({
    # Nome do ECS service existente
    service_name = string
    # Família da task definition (sem revisão)
    task_family = string
    # Nome do container dentro da task definition
    container_name = string
    # Tag da imagem no repositório ECR wordpress (conta 767397979679)
    image_tag = string
    # CPU e memória da task (unidades ECS: 256, 512, 1024...)
    task_cpu    = number
    task_memory = number
    # Deployment min/max percent
    deployment_min_percent = number
    deployment_max_percent = number
    # Nome do ALB existente
    alb_name = string
    # Nome do target group existente
    target_group_name = string
    # Path do health check do ALB
    health_check_path = string
    # O listener HTTP:80 faz forward ou fixed-response?
    http_listener_forward = bool
    # Dominio customizado de PRD; nos demais ambientes sera usado o dominio padrao CloudFront.
    domain_name = string
    # Objeto raiz do CloudFront (ex: index.html). Omitir (null) para nao definir default root object.
    default_root_object = optional(string)
    # Nome da base de dados.
    db_name = optional(string)
  }))
}
