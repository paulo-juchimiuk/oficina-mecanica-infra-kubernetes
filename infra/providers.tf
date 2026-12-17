terraform {
  required_version = ">= 1.16.0"

  required_providers {
    aws = {
      source  = "hashicorp/aws"
      version = "6.72.0"
    }
    kubernetes = {
      source  = "hashicorp/kubernetes"
      version = "3.5.0"
    }
    helm = {
      source  = "hashicorp/helm"
      version = "3.3.0"
    }
    newrelic = {
      source  = "newrelic/newrelic"
      version = "3.104.2"
    }
    random = {
      source  = "hashicorp/random"
      version = "3.9.1"
    }
    time = {
      source  = "hashicorp/time"
      version = "0.14.2"
    }
  }
}

provider "aws" {
  region = var.regiao
}

provider "kubernetes" {
  host                   = aws_eks_cluster.oficina.endpoint
  cluster_ca_certificate = base64decode(aws_eks_cluster.oficina.certificate_authority[0].data)

  exec {
    api_version = "client.authentication.k8s.io/v1beta1"
    command     = "aws"
    args        = ["eks", "get-token", "--cluster-name", aws_eks_cluster.oficina.name, "--region", var.regiao]
  }
}

provider "helm" {
  kubernetes = {
    host                   = aws_eks_cluster.oficina.endpoint
    cluster_ca_certificate = base64decode(aws_eks_cluster.oficina.certificate_authority[0].data)

    exec = {
      api_version = "client.authentication.k8s.io/v1beta1"
      command     = "aws"
      args        = ["eks", "get-token", "--cluster-name", aws_eks_cluster.oficina.name, "--region", var.regiao]
    }
  }
}

provider "newrelic" {
  account_id = var.conta_do_new_relic
  api_key    = var.chave_de_usuario_do_new_relic
  region     = "US"
}
