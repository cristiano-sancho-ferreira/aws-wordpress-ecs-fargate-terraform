#### Execução local ####

python parameters.py portalrhweb dev

cd infra/app-portalrhweb-cicd
terraform init -var-file="../../dev.tfvars" -backend-config="region=us-east-2" -backend-config="bucket=vicunha-682197557619-terraform-state" -upgrade 
terraform validate
terraform fmt -recursive   
terraform plan -var-file="../../dev.tfvars"
terraform apply -auto-approve -var-file="../../dev.tfvars" -parallelism=3  

# Atualiza as referências remotas
git fetch origin

# Vai para a main e garante que está atualizada
git checkout main
git pull origin main

# Faz o merge da develop na main
git merge develop

# Envia para o remoto
git push origin main