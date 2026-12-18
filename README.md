# WordPress na AWS com ECS Fargate e Terraform

Este projeto automatiza a implantação de um portal WordPress na AWS. A infraestrutura é descrita como código com Terraform e pode ser implantada em diferentes ambientes, como desenvolvimento e produção.

## Índice

- [Resumo funcional](#resumo-funcional)
- [Arquitetura](#arquitetura)
- [Fluxo de uma requisição](#fluxo-de-uma-requisicao)
- [Ambientes e entrega](#ambientes-e-entrega)
- [Estrutura do projeto](#estrutura-do-projeto)
- [Infraestrutura técnica](#infraestrutura-tecnica)
- [Segurança e dados](#seguranca-e-dados)
- [Observabilidade](#observabilidade)
- [Como executar localmente](#como-executar-localmente)
- [Como implantar na AWS](#como-implantar-na-aws)
- [Recuperação e operação](#recuperacao-e-operacao)
- [Pontos de atenção](#pontos-de-atencao)

## Resumo funcional

O projeto disponibiliza o WordPress como um serviço em nuvem:

- Os visitantes acessam o portal por HTTPS.
- A AWS distribui o acesso globalmente e aplica controles de segurança.
- O WordPress executa em containers gerenciados pela AWS, sem necessidade de administrar servidores.
- Arquivos, imagens e plugins são armazenados separadamente do banco de dados.
- O banco de dados usa MySQL gerenciado pela AWS.
- Alterações de infraestrutura podem ser versionadas, revisadas e implantadas por pipeline.
- Produção possui uma aprovação manual antes da aplicação das alterações.

O projeto representa maior disponibilidade, padronização e rastreabilidade das alterações do portal, além de reduzir o trabalho operacional associado à manutenção manual de servidores.

## Arquitetura

![Desenho da arquitetura WordPress](./arquitetura-wordpress.gif)

O desenho original editável está disponível em [Arquitetura WordPress.drawio](./Arquitetura%20WordPress.drawio).

```mermaid
flowchart LR
    U[Usuário] --> CF[Amazon CloudFront]
    CF --> WAF[AWS WAF]
    WAF --> ALB[Application Load Balancer]

    subgraph AWS["Conta AWS"]
        subgraph VPC["VPC existente"]
            subgraph PUB["Subnets públicas"]
                ALB
            end

            subgraph PRIV["Subnets privadas"]
                ECS["ECS Fargate<br/>Container WordPress"]
                EFS[Amazon EFS<br/>Arquivos do WordPress]
                RDS[Amazon RDS<br/>MySQL]
            end
        end

        ECR[Amazon ECR<br/>Imagem WordPress]
        SM[AWS Secrets Manager<br/>Credenciais do banco]
        CW[Amazon CloudWatch Logs]
    end

    ALB --> ECS
    ECS --> EFS
    ECS --> RDS
    ECS --> CW
    ECS -. baixa imagem .-> ECR
    ECS -. obtém credenciais .-> SM
    RDS -. credencial gerenciada .-> SM

    subgraph CICD["Entrega contínua"]
        CC[AWS CodeCommit]
        CP[CodePipeline]
        CB[CodeBuild]
        S3[Amazon S3]
    end

    DEV[Desenvolvimento] --> CC
    CC --> CP
    CP --> CB
    CB --> S3
    CB --> ECS
```

### Componentes importantes

| Componente | Responsabilidade |
|---|---|
| Amazon CloudFront | Entrega global, TLS/HTTPS, domínio público e proteção integrada ao WAF. |
| AWS WAF | Bloqueia ameaças conhecidas, IPs com reputação ruim e excesso de requisições. |
| Application Load Balancer | Distribui o tráfego HTTP/HTTPS entre as tasks do ECS. |
| Amazon ECS | Executa o cluster e controla os serviços WordPress. |
| AWS Fargate | Executa containers sem administrar instâncias EC2. |
| Amazon RDS MySQL | Hospeda o banco de dados com configurações gerenciadas pela AWS. |
| Amazon EFS | Mantém arquivos persistentes, como plugins, temas e uploads. |
| Amazon ECR | Hospeda a imagem Docker do WordPress usada pela task. |
| AWS Secrets Manager | Guarda as credenciais gerenciadas pelo RDS. |
| Amazon CloudWatch | Recebe logs dos containers e métricas do ECS. |
| CodeCommit, CodeBuild e CodePipeline | Entregam de forma automatizada e auditável as alterações de infraestrutura. |

## Fluxo de uma requisicao

1. O usuário acessa o domínio do portal.
2. O CloudFront recebe a requisição e envia o tráfego para a origem configurada.
3. O WAF avalia regras de reputação de IP, regras comuns da AWS, regras do WordPress e limite de taxa.
4. O Application Load Balancer encaminha a requisição para o container WordPress saudável.
5. O ECS executa o WordPress em uma task Fargate dentro de uma subnet privada.
6. O container lê arquivos compartilhados no EFS.
7. O WordPress consulta o RDS MySQL.
8. As respostas retornam pelo ALB e pelo CloudFront.
9. Os logs da aplicação são enviados ao CloudWatch.

O cache do CloudFront está configurado com TTL igual a zero para não armazenar conteúdo dinâmico do WordPress. Isso ajuda a entregar conteúdo atualizado, mantendo apenas a distribuição TLS e a proteção da borda.

## Ambientes e entrega

O projeto prevê ambientes separados:

| Ambiente | Branch | Comportamento |
|---|---|---|
| Desenvolvimento | `develop` | Implantação automática pelo pipeline. |
| Produção | `main` | Executa plano, aguarda aprovação manual e aplica o Terraform. |

Em produção, o projeto configura:

- Listener HTTPS no ALB.
- Certificado ACM informado por variável.
- Proteção contra exclusão do RDS.
- Snapshot final em caso de remoção do banco.
- Aprovação manual no CodePipeline.
- Retenção maior de backups do RDS.

Em ambientes não produtivos, o CloudFront usa HTTP para a origem. O público continua sendo direcionado para HTTPS pelo CloudFront.

## Estrutura do projeto

```text
.
├── infra/
│   ├── wordpress/
│   │   ├── main.tf
│   │   ├── _backend.tf
│   │   ├── _provider.tf
│   │   ├── _variables.tf
│   │   ├── data.tf
│   │   └── modules/app-wordpress/
│   └── wordpress-cicd/
│       ├── main.tf
│       ├── _backend.tf
│       ├── _provider.tf
│       └── _variables.tf
├── wp-docker-compose/
│   ├── compose.yml
│   └── README.md
├── parameters.py
├── buildspec.yaml
├── buildspec-plan.yaml
└── Arquitetura WordPress.drawio
```

### Finalidades

- [infra/wordpress/main.tf](./infra/wordpress/main.tf): declara o módulo da aplicação e o site `portal-wp`.
- [infra/wordpress/modules/app-wordpress](./infra/wordpress/modules/app-wordpress): concentra recursos ECS, RDS, EFS, ALB, CloudFront, WAF e IAM.
- [infra/wordpress-cicd/main.tf](./infra/wordpress-cicd/main.tf): cria os projetos CodeBuild e os pipelines.
- [parameters.py](./parameters.py): obtém parâmetros JSON do AWS Systems Manager Parameter Store e gera o arquivo `.tfvars`.
- [buildspec-plan.yaml](./buildspec-plan.yaml): baixa o Terraform, inicializa o projeto e gera o plano.
- [buildspec.yaml](./buildspec.yaml): contém o processamento executado pelo estágio de aplicação.
- [wp-docker-compose/compose.yml](./wp-docker-compose/compose.yml): fornece o ambiente WordPress/MySQL para testes locais.

## Infraestrutura tecnica

### Rede

A stack não cria a VPC. Ela utiliza uma VPC existente localizada por meio da tag:

```text
<organization_name>-<environment>-vpc
```

As subnets privadas são localizadas pelas tags:

```text
<organization_name>-<environment>-priv-app-a
<organization_name>-<environment>-priv-app-b
```

O RDS usa pelo menos duas subnets privadas. O ALB é colocado em subnets públicas existentes.

### ECS

Cada entrada do mapa `sites` gera:

- Uma task definition.
- Um ECS service.
- Um ALB.
- Um target group.
- Um EFS.
- Um CloudFront distribution.
- Um CloudWatch log group.

A task utiliza:

- Compatibilidade AWS Fargate.
- Rede `awsvpc`.
- Endereço privado, sem IP público direto.
- Porta HTTP 80.
- Montagem do EFS em `/var/www/html/`.
- Health check do container.
- Circuit breaker e rollback em implantações ECS.
- `enableExecuteCommand` para diagnóstico quando necessário.

O ECS configura inicialmente `desired_count = 1`. Os parâmetros de implantação permitem alterar os percentuais mínimo e máximo de disponibilidade durante atualização.

### RDS

O banco atual é MySQL 8.4.11 em `db.t4g.micro`.

Configurações principais:

- Armazenamento gp3, começando em 20 GB e podendo aumentar até 100 GB.
- Criptografia habilitada.
- Acesso público desabilitado.
- Senha mestre gerenciada pelo RDS.
- Usuário mestre chamado `admin`.
- Backups automáticos.
- Atualizações menores automáticas.
- `apply_immediately = false`.
- Backups com retenção de um dia fora de produção e pretendida retenção maior em produção.
- Exclusão protegida em produção.

### EFS

O EFS usa:

- Criptografia em repouso.
- Criptografia em trânsito.
- Performance mode `generalPurpose`.
- Throughput mode `elastic`.
- Transição para classe IA após 30 dias.
- Dois mount targets em subnets privadas.

Os arquivos persistem independentemente da task ECS. A remoção ou substituição incorreta do EFS pode causar perda de plugins, temas e uploads.

### ALB e CloudFront

O ALB é criado em subnets públicas. O tráfego de ECS é registrado em target groups do tipo `ip`.

O health check padrão utiliza:

- Caminho configurado por site.
- Porta 80.
- Intervalo de 30 segundos.
- Dois testes saudáveis para considerar o destino disponível.
- Dois testes malsucedidos para considerar o destino indisponível.

A política TLS de produção é `ELBSecurityPolicy-TLS13-1-2-2021-06`.

O CloudFront usa IPv6, certificado ACM e redirecionamento de visitante HTTP para HTTPS.

### IAM e contas AWS

O provider assume uma role cross-account:

```text
arn:aws:iam::<account_client>:role/<organization_name>-cross-account-role
```

CloudFront e WAF são criados no provider associado à região `us-east-1`, pois esses recursos são exigidos nesse contexto.

A aplicação usa duas roles ECS:

- **Execution role:** pull de imagem, logs, leitura de segredo e operações relacionadas ao EFS.
- **Task role:** assume permissões disponíveis ao processo WordPress em execução.

## Segurança e dados

- Banco de dados não está publicamente acessível.
- ECS não recebe IP público.
- Credenciais do RDS são obtidas pelo Secrets Manager.
- EFS e RDS possuem criptografia.
- Security groups restringem o fluxo por camada.
- O WAF aplica regras gerenciadas e limite por IP.
- O Terraform usa um backend S3 com lockfile nativo.

O projeto possui um débito conhecido de segurança: a task role concede `Action = "*"` sobre `Resource = "*"`. Isso foi mantido durante a migração para evitar quebrar integrações existentes e deve ser substituído por permissões mínimas necessárias.

O repositório não deve conter `.tfvars` reais ou credenciais. A configuração `.gitignore` já exclui arquivos Terraform sensíveis e arquivos de estado.

## Observabilidade

Cada site possui um CloudWatch Log Group no formato:

```text
/ecs/<task_family>
```

Por padrão, os logs têm retenção de sete dias.

Os recursos relevantes para inspeção são:

- Health check do ALB.
- ECS Service events.
- Deployment circuit breaker.
- ECS container logs.
- RDS status e métricas.
- Logs e métricas do WAF.
- ID e status das distribuições CloudFront.

Para diagnóstico com ECS Exec:

```powershell
aws ecs execute-command \
  --cluster <nome-do-cluster> \
  --task <id-da-task> \
  --container <nome-do-container> \
  --interactive \
  --command "/bin/bash"
```

## Como executar localmente

### Pré-requisitos

- Docker Desktop.
- Docker Compose.
- Porta 8080 disponível.

### Inicialização

Na pasta [wp-docker-compose](./wp-docker-compose):

```powershell
docker compose up
```

Depois, acesse:

```text
http://localhost:8080
```

O ambiente local cria:

- WordPress em `http://localhost:8080`.
- MySQL com banco `wordpress_db`.
- Volume persistente para o banco.
- Volume persistente para os arquivos do WordPress.

Para encerrar:

```powershell
docker compose down
```

Para encerrar e remover também os volumes locais:

```powershell
docker compose down --volumes
```

Não reutilize as credenciais do exemplo local em ambientes reais.

## Como implantar na AWS

### Pré-requisitos

- Terraform 1.15 ou compatível.
- AWS CLI configurado.
- Permissões para assumir a role cross-account.
- VPC e subnets já existentes.
- Bucket S3 para o state do Terraform.
- Certificado ACM do domínio em `us-east-1`.
- Repositório ECR com a imagem `wordpress:<tag>`.
- Parâmetro no SSM em `/<app>/sancho/<env>`.

### Geração das variáveis

O script gera o arquivo `<env>.tfvars` lendo um parâmetro JSON:

```powershell
python parameters.py wordpress dev
```

O parâmetro consultado é:

```text
/wordpress/sancho/dev
```

As chaves JSON devem corresponder às variáveis Terraform esperadas.

### Execução manual

Exemplo para o ambiente de desenvolvimento:

```powershell
cd infra/wordpress

terraform init `
  -var-file="../../dev.tfvars" `
  -backend-config="region=us-east-1" `
  -backend-config="bucket=<bucket-do-state>" `
  -backend-config="key=clients/<account>/<env>/wordpress/terraform.tfstate" `
  -migrate-state

terraform validate
terraform fmt -recursive
terraform plan -var-file="../../dev.tfvars"
terraform apply -var-file="../../dev.tfvars"
```

### Via pipeline

1. Faça a alteração no repositório.
2. Envie para `develop` para o ambiente de desenvolvimento.
3. O pipeline gera o plano Terraform.
4. Faça a revisão do plano.
5. Envie ou mescle a alteração em `main` para produção.
6. O pipeline gera o plano.
7. Um responsável aprova manualmente o estágio de produção.
8. O estágio Apply executa o Terraform.

O plano diário é enviado ao S3 no diretório:

```text
clients/<account>/<environment>/wordpress/
```

## Recuperacao e operacao

### Task não inicia

Verifique:

- A imagem existe no ECR.
- A task possui permissão de pull no ECR.
- O secret do RDS existe.
- A task possui as permissions necessárias.
- Os mount targets EFS estão disponíveis nas subnets privadas.
- Os security groups permitem a comunicação.

### Banco de dados inacessível

Verifique:

- O security group do RDS permite TCP 3306 a partir do security group ECS.
- As tasks estão nas subnets privadas esperadas.
- `DB_HOST` aponta para o endpoint da instância.
- O segredo possui usuário e senha válidos.

### Site inacessível

Verifique nesta ordem:

1. Status da distribuição CloudFront.
2. Regras e métricas do WAF.
3. Status do ALB e dos listeners.
4. Health checks do target group.
5. Status do ECS service e das tasks.
6. Logs do container no CloudWatch.
7. Conectividade do WordPress ao RDS e ao EFS.

### Atualização do WordPress

Recomenda-se a atualização da imagem no ECR seguida de uma nova task definition. A arquitetura atual pode atualizar o ECS por rolling deployment. O backup do EFS e do RDS deve ser confirmado antes de alterações relevantes.

## Pontos de atencao

Antes de utilizar o projeto em produção, revisar:

- O módulo atual declara somente o site `portal-wp`, embora comentários mencionem vários sites.
- A task ECS usa o security group do ALB na configuração de rede. Deve ser validado se o security group ECS deveria ser usado.
- A task role concede acesso completo à conta AWS. Deve ser ajustada para o princípio do menor privilégio.
- O backup automático do EFS verifica `var.environment == "prd1"`, enquanto o ambiente configurado é `prd`. Essa condição deve ser corrigida.
- O estágio `buildspec.yaml` atual contém `destroy` como configuração e pode destruir recursos. Para o pipeline de aplicação, confirmar o comando correto antes da utilização.
- Os nomes de recursos e parâmetros podem depender de uma convenção específica da organização.
- A configuração deve validar que o domínio, o certificado ACM e o registro DNS foram criados ou associados corretamente.
- O RDS atual está configurado sem Multi-AZ. Para requisitos mais rígidos de disponibilidade, avaliar `multi_az = true`.
- A arquitetura atual tem `desired_count = 1`; portanto, múltiplas tasks não são garantidas por padrão.

Esses itens devem ser tratados como itens de estabilização e segurança antes de uma operação crítica em produção.
