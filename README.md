# oficina-mecanica-infra-kubernetes

Infraestrutura da oficina mecânica na AWS: a rede, o cluster Kubernetes gerenciado (Amazon EKS) onde a aplicação roda, o balanceador interno que recebe o tráfego do API Gateway e a observabilidade no New Relic, provisionados por Terraform e publicados pelo GitHub Actions.

É um dos quatro repositórios da solução (ADR-030):

| Repositório | O que contém |
|---|---|
| [`oficina-mecanica-api`](https://github.com/paulo-juchimiuk/oficina-mecanica-api) | a aplicação, os manifestos do Kubernetes, os RFCs e os ADRs |
| **`oficina-mecanica-infra-kubernetes`** | **este: rede, cluster EKS, balanceador interno e observabilidade** |
| [`oficina-mecanica-infra-banco`](https://github.com/paulo-juchimiuk/oficina-mecanica-infra-banco) | o banco de dados gerenciado (Amazon RDS for PostgreSQL) |
| [`oficina-mecanica-autenticacao`](https://github.com/paulo-juchimiuk/oficina-mecanica-autenticacao) | a função de autenticação por CPF e o API Gateway |

As decisões que este repositório materializa estão no [`docs/decisoes.md`](https://github.com/paulo-juchimiuk/oficina-mecanica-api/blob/main/docs/decisoes.md) da aplicação: ADR-030 (os quatro repositórios e o contrato entre eles), ADR-031 (o cluster e o banco), ADR-032 (a pipeline), ADR-036 (a borda), ADR-037 (branches e ambientes) e ADR-038 (a observabilidade).

## Tecnologias

| Tecnologia | Versão | Para quê |
|---|---|---|
| Terraform | 1.16.1 (piso 1.16 em `required_version`) | o provisionamento |
| Provider `hashicorp/aws` | 6.72.0 | rede, IAM, EKS, balanceador, segredo e parâmetros |
| Provider `hashicorp/kubernetes` | 3.5.0 | o namespace da aplicação dentro do cluster |
| Providers `hashicorp/random` e `hashicorp/time` | 3.9.1 e 0.14.2 | o segredo gerado e as esperas pela permissão no cluster e pela role do New Relic |
| Provider `hashicorp/helm` | 3.3.0 | a instalação do chart do New Relic no cluster |
| Provider `newrelic/newrelic` | 3.104.2 | o dashboard, os alertas e o vínculo com a AWS, como código |
| New Relic | plano gratuito; chart `nri-bundle` 9.0.5 | a observabilidade: o cluster, a aplicação, a função e o banco (RFC-004) |
| Amazon EKS | Kubernetes 1.35, suporte padrão | o cluster |
| Amazon EC2 | 2 nós `t3.medium`, Amazon Linux 2023 | os nós do cluster |
| Elastic Load Balancing | Application Load Balancer interno | a entrada do tráfego do API Gateway |
| AWS Secrets Manager e SSM Parameter Store | | o segredo do JWT de funcionário e o contrato com os outros repositórios |
| Amazon S3 | | o estado do Terraform, com a trava do próprio backend |
| GitHub Actions | runner `ubuntu-24.04` | a conferência, a publicação e os botões de `apply` e `destroy` |

**Dockerfile não se aplica:** o repositório só declara infraestrutura e não tem processo próprio a empacotar.

## O que é criado

São 57 recursos, um assunto por arquivo, em [`infra/`](infra/):

| Arquivo | Recursos | O que é |
|---|---|---|
| `rede.tf` | VPC, 2 sub-redes públicas, 2 sub-redes privadas, internet gateway, route table, 2 associações | A VPC `10.0.0.0/16` com resolução de nomes; uma sub-rede pública em cada uma de duas zonas, para os nós e o balanceador, com rota de saída para a internet; e uma sub-rede privada em cada zona, sem rota para fora da VPC, onde o banco fica |
| `iam.tf` | 2 roles, 4 anexações de política | As identidades que o cluster e os nós assumem na AWS, só com políticas gerenciadas pela própria AWS |
| `eks.tf` | o cluster | O EKS `oficina`, Kubernetes 1.35 em suporte padrão, com acesso concedido por access entry |
| `nos.tf` | o node group | Dois nós `t3.medium`, em número fixo, com disco de 20 GiB |
| `acesso.tf` | 2 access entries, 2 associações, 1 espera | Quem administra o cluster: o usuário de quem aplica e a role da pipeline, com `AmazonEKSClusterAdminPolicy`; e a espera para essa permissão valer dentro do cluster |
| `complementos.tf` | `metrics-server` | O coletor de CPU e memória que o HPA da aplicação consulta, como complemento do EKS |
| `namespace.tf` | namespace `oficina` | O namespace onde a aplicação é publicada |
| `balanceador.tf` | security group, 2 regras, balanceador, target group, listener, ligação ao Auto Scaling Group | O Application Load Balancer interno, que encaminha para a porta `30080` dos nós, e a regra que abre essa porta só para ele (ADR-036) |
| `segredos.tf` | senha gerada, segredo, versão do segredo | O segredo de assinatura do JWT de funcionário, `oficina/aplicacao/jwt-segredo`, gerado na nuvem |
| `contrato.tf` | 9 parâmetros do SSM | O que este repositório oferece aos outros três (tabela em "O contrato") |
| `observabilidade.tf` | chart do New Relic, Secret, role e anexação, espera, vínculo e integrações da AWS, dashboard, política, 2 condições, destino, canal e workflow | A coleta do cluster, a chave de licença para a aplicação, a consulta à função e ao banco, o dashboard "Oficina" e os alertas por e-mail (seção "A observabilidade") |

As variáveis estão em `variables.tf`, todas com `description` e `type`, e com valor padrão as que têm um valor razoável para qualquer conta; os dois ARNs e os quatro valores do New Relic não têm, porque são da conta de quem aplica. O `terraform.tfvars.example` traz os seis. Os providers são fixados em versão exata, e o `.terraform.lock.hcl` versionado traz as somas de Linux, nas arquiteturas Intel e ARM, de macOS Intel e ARM e de Windows.

## O desenho

![Diagrama de implantação do cluster: a conta AWS, a VPC com as sub-redes públicas e privadas, o balanceador interno, o cluster EKS com os namespaces oficina, newrelic e kube-system, e o banco nas sub-redes privadas](docs/arquitetura/implantacao-kubernetes.svg)

O desenho segue o diagrama de implantação do C4 Model. Os nós descem da conta AWS à VPC, às sub-redes, ao cluster e aos três namespaces, e cada caixa diz se é criada por este repositório ou de qual outro ela vem:
- **daqui:**
  - a rede, o balanceador interno e o cluster com o `metrics-server`;
  - o namespace `oficina`, o segredo do JWT de funcionário e os parâmetros do contrato;
  - a coleta do New Relic, o Secret `observabilidade`, o dashboard e os alertas;
- **da aplicação:** a API REST, com o serviço de e-mail e a carga;
- **do repositório do banco:** o banco, nas sub-redes privadas;
- **do repositório da autenticação:** o API Gateway e o VPC Link.

## O contrato com os outros repositórios

Os outros repositórios leem o que este cria por parâmetros do SSM, com o prefixo `/oficina/`, e nunca pelo estado do Terraform (ADR-030):

| Parâmetro | Valor | Lido por |
|---|---|---|
| `/oficina/rede/vpc-id` | o ID da VPC | banco, autenticação |
| `/oficina/rede/sub-redes` | as duas sub-redes públicas, separadas por vírgula | autenticação |
| `/oficina/rede/sub-redes-privadas` | as duas sub-redes privadas | banco, autenticação |
| `/oficina/rede/sg-dos-nos` | o security group dos nós | banco |
| `/oficina/cluster/nome` | o nome do cluster | aplicação |
| `/oficina/balanceador/listener-arn`, `/oficina/balanceador/sg` | o listener e o security group do balanceador | autenticação |
| `/oficina/balanceador/target-group-arn` | o target group do balanceador | a conferência da saúde dos nós, em "Como conferir" |
| `/oficina/aplicacao/segredo-jwt-arn` | o ARN do segredo do JWT de funcionário | aplicação |

## A ordem com os outros repositórios

Este é o primeiro a subir e o último a descer, porque os outros leem o contrato dele (ADR-032):

1. **este repositório**, `apply`;
2. [`oficina-mecanica-infra-banco`](https://github.com/paulo-juchimiuk/oficina-mecanica-infra-banco), `apply`;
3. [`oficina-mecanica-autenticacao`](https://github.com/paulo-juchimiuk/oficina-mecanica-autenticacao), `apply`;
4. [`oficina-mecanica-api`](https://github.com/paulo-juchimiuk/oficina-mecanica-api), a publicação da aplicação.

Para derrubar, a ordem inversa: autenticação, banco e, por último, este.

## Pré-requisitos

| Ferramenta | Versão | Por quê |
|---|---|---|
| Conta AWS | com permissão de administrador para quem aplica | o Terraform cria rede, IAM, EKS e instâncias |
| `aws` CLI | 2.x, testado com 2.37.9 | é a credencial do Terraform e do `kubectl`, que pede o token do cluster com `aws eks get-token` |
| Terraform | 1.16 ou superior | declarado em `required_version` |
| `kubectl` | um minor de distância do servidor 1.35, testado com 1.35.9 | para conferir o cluster depois do `apply` |
| Conta New Relic | plano gratuito, região US | o ID da conta, a User key, com que o Terraform cria o dashboard e os alertas, e a License key, com que a aplicação e o cluster enviam dados |

**Custo:** cerca de US$ 0,22 por hora com este repositório de pé (plano de controle US$ 0,10, os dois nós cerca de US$ 0,08, o balanceador cerca de US$ 0,02, os IPs públicos e os discos completam). O ambiente é feito para subir e descer na mesma sessão de uso.

### Uma vez por conta, antes do primeiro `apply`

Quatro coisas existem antes do primeiro `apply`, criadas uma vez e fora do Terraform, porque o próprio Terraform depende delas. O bucket e a role servem aos quatro repositórios.

1. **O bucket do estado**, com versionamento ligado. O nome é único no mundo, então leva o ID da conta. Cada repositório guarda o próprio estado nele, numa chave própria; a deste é `kubernetes/terraform.tfstate`.

   ```bash
   aws s3api create-bucket --bucket <nome-do-bucket>
   aws s3api put-bucket-versioning --bucket <nome-do-bucket> \
     --versioning-configuration Status=Enabled
   ```

2. **A identidade da pipeline:** o provedor de identidade do GitHub na conta e a role que as pipelines dos quatro repositórios assumem. A AWS recusa uma access entry para um principal que não existe, então a role nasce antes do cluster.

   ```bash
   aws iam create-open-id-connect-provider \
     --url https://token.actions.githubusercontent.com \
     --client-id-list sts.amazonaws.com
   aws iam create-role --role-name oficina-github-actions \
     --assume-role-policy-document file://politica-de-confianca.json
   aws iam attach-role-policy --role-name oficina-github-actions \
     --policy-arn arn:aws:iam::aws:policy/AdministratorAccess
   ```

   O `politica-de-confianca.json` aceita oito assuntos, um por repositório e por ambiente do GitHub, no formato com os IDs do dono e do repositório, que a API pública do GitHub devolve (`gh api repos/<dono>/<repositório> --jq '.id, .owner.id'`). Uma linha por repositório e ambiente, das oito:

   ```json
   {
     "Version": "2012-10-17",
     "Statement": [
       {
         "Effect": "Allow",
         "Principal": {
           "Federated": "arn:aws:iam::<id-da-conta>:oidc-provider/token.actions.githubusercontent.com"
         },
         "Action": "sts:AssumeRoleWithWebIdentity",
         "Condition": {
           "StringEquals": {
             "token.actions.githubusercontent.com:aud": "sts.amazonaws.com",
             "token.actions.githubusercontent.com:sub": [
               "repo:<dono>@<id-do-dono>/oficina-mecanica-infra-kubernetes@<id-do-repositorio>:environment:homologacao",
               "repo:<dono>@<id-do-dono>/oficina-mecanica-infra-kubernetes@<id-do-repositorio>:environment:producao"
             ]
           }
         }
       }
     ]
   }
   ```

   Por que o assunto é o ambiente, e não a branch, está no ADR-032: todo job que assume a role declara o ambiente da própria branch, e o ambiente só aceita essa branch (ADR-037).

3. **Cota de pelo menos 4 vCPUs sob demanda** na região, para os dois `t3.medium`. Conta nova começa com 5:

   ```bash
   aws service-quotas get-service-quota --service-code ec2 \
     --quota-code L-1216C47A --query Quota.Value
   ```

4. **A conta New Relic**, no plano gratuito e na região US, com três valores, que vão para o `terraform.tfvars` e para os segredos da pipeline. As duas chaves ficam na tela de chaves, em `https://one.newrelic.com/api-keys`, que o menu do usuário abre em **API keys**: a **License key** é a do tipo **Ingest - License**, que a conta já traz, e é com ela que a aplicação e o cluster enviam dados; a **User key** se cria ali, em **Create a key**, com o tipo **User**, e é com ela que o Terraform cria o dashboard, os alertas e o vínculo com a AWS. O **ID da conta** está em **Administration > Access management > Accounts**, pelo mesmo menu.

## Como aplicar pelo terminal

```bash
cp infra/backend.hcl.example infra/backend.hcl
cp infra/terraform.tfvars.example infra/terraform.tfvars
terraform -chdir=infra init -backend-config=backend.hcl
terraform -chdir=infra fmt -check && terraform -chdir=infra validate
terraform -chdir=infra plan -out=plano.tfplan
terraform -chdir=infra apply plano.tfplan
```

No `backend.hcl` vai o nome do bucket do estado; no `terraform.tfvars`, o ARN do usuário de quem aplica, o da role da pipeline, o ID da conta New Relic, as duas chaves dela e o e-mail que recebe os alertas. O `plan` mostra 57 recursos a criar. **O `apply` levou 14m25s na medição**, quase todo esperando a AWS: o cluster levou 11m14s, o node group 2m9s e o chart do New Relic 30s. Ele termina com as saídas na tela. O mesmo `apply`, sobre o mesmo estado, roda pela pipeline, pelo botão do workflow "Infraestrutura"; os dois caminhos usam a trava do estado, então nunca rodam ao mesmo tempo.

Todos os comandos deste README rodam da raiz do repositório; por isso o Terraform é chamado com `-chdir=infra`.

## Como conferir

```bash
aws eks update-kubeconfig --region us-east-1 --name oficina
kubectl get nodes
kubectl -n kube-system get pods
kubectl get namespace oficina
aws ssm get-parameters-by-path --path /oficina/ --recursive --query 'Parameters[].Name'
terraform -chdir=infra output
```

Dois nós `Ready`, os Pods de `kube-system` todos `Running` (entre eles o `metrics-server`), o namespace `oficina` criado e os nove parâmetros do contrato. A observabilidade se confere na seção "A observabilidade". O `update-kubeconfig` acrescenta o cluster ao `~/.kube/config` e o torna o contexto corrente; quem usa o `kubectl` com outros clusters volta para o seu com `kubectl config use-context <nome>`.

O balanceador só marca os nós como saudáveis depois que a aplicação é publicada, porque a sonda dele é a de prontidão da aplicação. Com ela publicada:

```bash
aws elbv2 describe-target-health \
  --target-group-arn "$(aws ssm get-parameter --name /oficina/balanceador/target-group-arn --query Parameter.Value --output text)" \
  --query 'TargetHealthDescriptions[].TargetHealth.State'
```

devolve `healthy` para os dois nós.

## A observabilidade

A ferramenta é o New Relic, no plano gratuito (RFC-004 e ADR-038). Este repositório cria tudo o que fica fora da aplicação:

- **A coleta do cluster**, pelo chart `nri-bundle` no namespace `newrelic`: um Pod por nó lendo o kubelet, e o kube-state-metrics. Deles saem a CPU, a memória e a prontidão de cada Pod e de cada nó.
- **O Secret `observabilidade`**, no namespace `oficina`, com a License key, que o Deployment da aplicação lê para ligar o agente Java.
- **A consulta à AWS**, a cada 5 minutos, da função de autenticação e do banco, pela role `NewRelicInfrastructure-Integrations`, só de leitura, que confia só na conta AWS do New Relic e exige como external ID o número da conta New Relic.
- **O dashboard "Oficina"**, em [`infra/dashboards/oficina.json.tftpl`](infra/dashboards/oficina.json.tftpl), com o que o enunciado pede monitorar e expor:

| Painel | Item do enunciado | De onde vem |
|---|---|---|
| Latência das APIs, p95 e p99 por rota | Latência das APIs | as transações da aplicação, menos as sondas de saúde |
| CPU por Pod, memória por Pod, e CPU e memória por nó | Consumo de recursos do Kubernetes | a coleta do cluster, contra os `requests` e o alocável de cada nó |
| Disponibilidade e Pods prontos | Healthchecks e uptime | o percentual de respostas 200 das sondas de saúde, e a prontidão dos Pods do namespace `oficina` |
| Logs da aplicação | Logs estruturados, com correlação entre requisições | os logs em JSON que o agente encaminha, com o `requisicao_id` e o `trace.id` |
| Volume diário de ordens de serviço abertas | Volume diário de ordens de serviço | as criações de OS respondidas com 201, por dia do calendário de Brasília, nos últimos 7 dias |
| Tempo médio por OS em cada status | Tempo médio de execução por status | o evento `TransicaoDeStatus` da aplicação: Diagnóstico é o tempo em `EM_DIAGNOSTICO`, Execução o tempo em `EM_EXECUCAO` e Finalização o tempo entre `FINALIZADA` e `ENTREGUE`, em média por OS (ADR-008) |
| Erros e falhas nas integrações | Erros e falhas nas integrações | os erros 5xx da aplicação pela classe da exceção, que separa o banco do e-mail, e os erros das duas funções da autenticação como a AWS os conta, a invocação que termina em exceção ou em tempo esgotado. A falha que a função de autenticação trata, como o banco fora, responde 500 com `ERRO_INTERNO` e fica no log dela, no CloudWatch (ADR-038) |

- **A política de alertas "Oficina"**, com duas condições, e o e-mail de cada incidente:
  - **Falha no processamento de ordem de serviço:** qualquer resposta 5xx numa rota de ordem de serviço ou do cliente. Erro do cliente, de 400 a 499, não conta. O incidente fecha sozinho quando o sinal expira, depois de cinco minutos sem erro novo.
  - **Aplicação sem sinal:** nenhuma transação da aplicação, nem das sondas, por três minutos.

O gateway fica fora da consulta, porque ela não cobre o tipo HTTP API: as métricas e o log de acesso dele ficam no CloudWatch, e o log de acesso traz o mesmo identificador que a aplicação grava como `requisicao_id`.

**Como conferir, com a aplicação publicada:**

```bash
kubectl -n newrelic get pods
kubectl -n oficina get secret observabilidade
terraform -chdir=infra output painel_do_new_relic
```

Os Pods do `newrelic` todos `Running`; o cluster `oficina` aparece na tela de Kubernetes do New Relic, a aplicação `oficina-mecanica-api` no APM, e a última saída é o endereço do dashboard.

**O alerta disparando de verdade**, pelo gateway, com o usuário administrativo e a OS 1 da carga de demonstração, que está recebida:

```bash
URL=$(aws ssm get-parameter --name /oficina/gateway/url --query Parameter.Value --output text)
TOKEN=$(curl -s -X POST "$URL/api/v1/auth/login" -H 'Content-Type: application/json' \
  -d '{"login":"admin","senha":"admin123"}' | sed -E 's/.*"token":"([^"]+)".*/\1/')
OS=d0000000-0000-4000-8000-000000000001
kubectl -n oficina scale deployment email --replicas=0
kubectl -n oficina wait --for=delete pod -l app=email --timeout=60s
curl -s -o /dev/null -w '%{http_code}\n' -X POST -H "Authorization: Bearer $TOKEN" "$URL/api/v1/ordens-servico/$OS/diagnostico/inicio"
kubectl -n oficina scale deployment email --replicas=1
```

A transição responde 500, porque a OS não muda de status sem o e-mail ao cliente (ADR-026). O `wait` espera o Pod do e-mail sair: com ele ainda terminando, a conexão fica sem resposta, e o gateway corta o pedido em 30 segundos com 503. O incidente abre na política "Oficina" e o e-mail chega cerca de um minuto e meio depois do pedido que falhou; ele fecha sozinho cerca de seis minutos depois do último erro, 6m05s na medição, com um segundo e-mail.

## Como destruir

Antes, a autenticação e o banco, que dependem desta rede.

```bash
terraform -chdir=infra plan -destroy -out=destruicao.tfplan
terraform -chdir=infra apply destruicao.tfplan
```

A destruição apaga tudo o que este repositório criou. **Ela levou 10m39s na medição**, dos quais 8m17s esperando a AWS drenar e remover os nós. A mesma destruição roda pelo botão do workflow "Infraestrutura".

**Conferência de que nada ficou cobrando**, depois de derrubar os três repositórios de infraestrutura. Cada linha devolve uma lista vazia; a VPC padrão da conta e os recursos dela não aparecem nessas consultas:

```bash
aws eks list-clusters --query 'clusters'
aws ec2 describe-instances --filters Name=instance-state-name,Values=pending,running,stopping,stopped --query 'Reservations[].Instances[].InstanceId'
aws ec2 describe-volumes --query 'Volumes[].[VolumeId,State]'
aws ec2 describe-addresses --query 'Addresses[].PublicIp'
aws ec2 describe-network-interfaces --query 'NetworkInterfaces[].[NetworkInterfaceId,Status]'
aws elbv2 describe-load-balancers --query 'LoadBalancers[].LoadBalancerName'
aws elbv2 describe-target-groups --query 'TargetGroups[].TargetGroupName'
aws ec2 describe-vpcs --query 'Vpcs[?IsDefault==`false`].VpcId'
aws rds describe-db-instances --query 'DBInstances[].DBInstanceIdentifier'
aws secretsmanager list-secrets --include-planned-deletion --query 'SecretList[].Name'
aws ssm get-parameters-by-path --path /oficina/ --recursive --query 'Parameters[].Name'
aws iam list-roles --query "Roles[?starts_with(RoleName, 'oficina-') || RoleName == 'NewRelicInfrastructure-Integrations'].RoleName"
```

A última lista pode trazer a role da pipeline, que é permanente e não é criada aqui; qualquer outra é resto. No New Relic, o dashboard, a política de alertas e o vínculo com a AWS saem com a destruição; os dados recebidos ficam, pelo tempo de retenção do plano.

**Quando a destruição não resolve:**

- **A rede não sai** (`DependencyViolation` na VPC ou numa sub-rede): sobrou interface de rede, balanceador ou security group. A quinta consulta, filtrada por `Name=vpc-id,Values=<vpc>`, mostra o que prende; uma interface `available` se apaga com `aws ec2 delete-network-interface`, e uma `in-use` pertence a um recurso que ainda existe, quase sempre de um repositório derrubado fora da ordem.
- **O Terraform não alcança o cluster** (cluster apagado por fora, ou access entry removida): o estado guarda o namespace, o Secret `observabilidade` e o chart do New Relic, que só se apagam pela API do cluster e morrem com ele. A saída é tirá-los do estado e destruir o resto:

  ```bash
  terraform -chdir=infra state rm kubernetes_namespace_v1.oficina kubernetes_secret_v1.observabilidade helm_release.new_relic
  terraform -chdir=infra plan -destroy -out=destruicao.tfplan
  terraform -chdir=infra apply destruicao.tfplan
  ```

## A pipeline

Dois workflows do GitHub Actions, os dois em runner hospedado pelo GitHub (`ubuntu-24.04`), entrando na AWS por OIDC, sem chave guardada (ADR-032):

- [`.github/workflows/ci.yml`](.github/workflows/ci.yml), o **"CI"**. Em todo pull request para `main` ou `homologacao`, o job **Conferência** roda `init -backend=false`, `fmt -check` e `validate`, sem credencial e sem estado. Em todo push nessas duas branches, que é o merge de um pull request, o job **Publicação** assume a role no ambiente da branch, procura a VPC `oficina` e, se ela existe, roda o `plan` e aplica o plano salvo. **Se ela não existe, escreve "Publicação pulada: o ambiente está derrubado." no resumo e termina verde**: o merge atualiza o ambiente de pé, mas nunca o cria do zero, porque criar é ação explícita de quem paga.
- [`.github/workflows/infra.yml`](.github/workflows/infra.yml), o **"Infraestrutura"**. Só pelo botão **Run workflow** da aba Actions, com a escolha entre `apply` e `destroy`, sobre o mesmo estado do terminal. Imprime o plano no log antes de aplicar, e as saídas no resumo da execução.

As duas branches, `homologacao` e `main`, só recebem mudança por pull request, e cada uma publica no ambiente do GitHub de mesmo papel, `homologacao` e `producao`; os dois apontam para o mesmo ambiente na AWS (ADR-037). Os dois workflows dividem a fila `infra`, então dois `apply` deste repositório nunca rodam juntos.

Os workflows leem oito segredos do repositório, em **Settings, Secrets and variables, Actions**: `AWS_ROLE_ARN`, o ARN da role; `TF_STATE_BUCKET`, o nome do bucket do estado; `TF_VAR_ARN_DO_ADMINISTRADOR` e `TF_VAR_ARN_DA_PIPELINE`, os dois ARNs que o Terraform recebe como administradores do cluster; `NEW_RELIC_ACCOUNT_ID`, `NEW_RELIC_API_KEY` e `NEW_RELIC_LICENSE_KEY`, o ID da conta New Relic, a User key e a License key; e `TF_VAR_EMAIL_DOS_ALERTAS`, o e-mail que recebe os alertas.

**Deploy ativo:** o ambiente é efêmero, criado e destruído a cada sessão de uso, então não há endereço permanente a apontar. A evidência de cada publicação é a execução dela na aba **Actions** deste repositório. Um merge com o ambiente derrubado termina verde com a publicação pulada, então a execução mais recente pode não ser uma publicação. A última que publicou, com o ambiente de pé, é a [CI #19](https://github.com/paulo-juchimiuk/oficina-mecanica-infra-kubernetes/actions/runs/50301974392), de 18/12/2026.

## As decisões deste repositório

**Os nós ficam na rede pública, e o banco na privada.** Os nós saem para a internet pelo internet gateway, para baixar as imagens e falar com a API do cluster; sub-rede privada para eles exigiria um NAT gateway, que cobra por hora e por volume. Nenhuma porta dos nós é aberta para fora: a única entrada é a `30080`, e só a partir do balanceador. As sub-redes privadas não têm rota para fora da VPC e não precisam de NAT, porque o banco só recebe conexões (ADR-031).

**Duas zonas, e nunca a `use1-az3`.** O EKS e o grupo de sub-redes do RDS exigem duas zonas, e o EKS não aceita a zona de ID `use1-az3` de `us-east-1`. O nome de zona que aponta para esse ID muda de conta para conta, então as zonas são escolhidas pela lista da região já sem ele.

**Dois nós, em número fixo.** Dois `t3.medium` somam 4 vCPUs, dentro da cota inicial de uma conta nova, e comportam a aplicação em até 4 réplicas e a caixa de e-mail. O número de réplicas da aplicação escala sozinho, pelo HPA; o número de nós, não.

**Quem cria o cluster não vira administrador sozinho.** O cluster usa o modo de acesso `API`, sem a permissão automática de quem o criou, e declara os dois administradores por access entry: o usuário de quem aplica pelo terminal e a role da pipeline. Os dois caminhos chegam ao cluster pelo mesmo mecanismo.

**O namespace espera 60 segundos pela permissão.** A associação da política de administrador é aceita pela AWS antes de valer dentro do cluster, e um objeto pedido no mesmo segundo é recusado com `forbidden`. A espera fica entre as associações e o namespace.

**A rota de saída vive mais que os nós.** Os nós falam com a API do cluster pelo endereço público dela, então dependem do internet gateway. O node group depende das associações da route table, e por isso a destruição só tira a rota depois dos nós.

**O balanceador nasce aqui, e não no cluster.** Ele é criado pelo Terraform, com o target group ligado ao Auto Scaling Group do node group, e não por um controlador dentro do cluster, cujo balanceador ficaria fora do estado e sobreviveria ao `destroy` (ADR-036). O security group dele tem a saída declarada só para a porta `30080` dos nós, porque o Terraform remove a regra de saída padrão; a entrada é acrescentada pelo repositório da autenticação, a partir do VPC Link do API Gateway.

**O segredo do JWT de funcionário é gerado aqui.** O valor do `docker-compose.yml` da aplicação é público e serve só ao ambiente local; na nuvem, o segredo é gerado pelo Terraform, guardado no Secrets Manager e entregue à aplicação pela publicação dela. O nome é fixo e a janela de recuperação é zero, porque um segredo apagado com a janela padrão fica 30 dias agendado para exclusão e bloqueia o nome no `apply` seguinte.

**O Helm entra só para o chart do New Relic.** O `helm_release` é o caminho de instalação que o fornecedor suporta; o manifesto que o `helm template` produz é o que a documentação dele chama de não suportado. A aplicação continua em manifestos YAML aplicados com `kubectl`, no repositório dela (ADR-032). Do chart, ficam só a coleta do kubelet e o kube-state-metrics; o injetor de metadados, ligado por padrão no chart, sai, e o coletor do plano de controle também, porque só agenda em nós de plano de controle, e o do EKS é da AWS.

**O painel e os alertas vivem no estado do cluster.** Eles nascem com o `apply` e saem com o `destroy`, como o resto do ambiente. As duas condições saem antes dos nós, então descer o ambiente não abre incidente de perda de sinal; e a perda de sinal só começa a contar depois do primeiro dado, então subir o cluster antes da aplicação também não abre.

## As APIs

Este repositório não expõe API. As da aplicação estão documentadas no contrato OpenAPI, [`openapi.yaml`](https://github.com/paulo-juchimiuk/oficina-mecanica-api/blob/main/openapi.yaml), servido pelo Swagger da própria aplicação em `http://localhost:8080/swagger-ui.html` na execução local, e a forma de chamá-las está no README do [`oficina-mecanica-api`](https://github.com/paulo-juchimiuk/oficina-mecanica-api). A collection do Postman, [`oficina-demo.postman_collection.json`](https://github.com/paulo-juchimiuk/oficina-mecanica-api/blob/main/docs/oficina-demo.postman_collection.json), percorre a solução pelo API Gateway, da autenticação do cliente pelo CPF até uma Ordem de Serviço entregue.
