variable "regiao" {
  description = "Regiao da AWS onde a rede e o cluster sao criados"
  type        = string
  default     = "us-east-1"
}

variable "nome_do_cluster" {
  description = "Nome do cluster EKS, usado tambem como prefixo da rede, das roles e do balanceador"
  type        = string
  default     = "oficina"
}

variable "versao_do_kubernetes" {
  description = "Versao do Kubernetes do cluster, dentro do suporte padrao da AWS"
  type        = string
  default     = "1.35"
}

variable "tipo_do_no" {
  description = "Tipo de instancia EC2 dos nos do cluster"
  type        = string
  default     = "t3.medium"
}

variable "quantidade_de_nos" {
  description = "Numero fixo de nos do cluster; a escala e de Pods, pelo HPA da aplicacao"
  type        = number
  default     = 2
}

variable "cidr_da_vpc" {
  description = "Faixa de enderecos da VPC, dividida em uma sub-rede publica e uma privada por zona"
  type        = string
  default     = "10.0.0.0/16"
}

variable "arn_do_administrador" {
  description = "ARN do usuario IAM que administra o cluster pelo Terraform e pelo kubectl"
  type        = string
}

variable "arn_da_pipeline" {
  description = "ARN da role que a pipeline assume por OIDC para provisionar e publicar"
  type        = string
}

variable "namespace" {
  description = "Namespace que isola os objetos da oficina dentro do cluster"
  type        = string
  default     = "oficina"
}

variable "porta_da_aplicacao_no_no" {
  description = "NodePort em que o Service da aplicacao responde nos nos, alvo do balanceador"
  type        = number
  default     = 30080
}

variable "conta_do_new_relic" {
  description = "ID da conta do New Relic que recebe a telemetria do cluster, da aplicacao, da funcao e do banco"
  type        = number
}

variable "chave_de_usuario_do_new_relic" {
  description = "User key do New Relic, com que o Terraform cria o dashboard, os alertas e o vinculo com a AWS"
  type        = string
  sensitive   = true
}

variable "chave_de_licenca_do_new_relic" {
  description = "License key do New Relic, com que a aplicacao e o cluster enviam telemetria"
  type        = string
  sensitive   = true
}

variable "email_dos_alertas" {
  description = "Endereco que recebe o e-mail de cada incidente da politica de alertas Oficina"
  type        = string
  sensitive   = true
}
