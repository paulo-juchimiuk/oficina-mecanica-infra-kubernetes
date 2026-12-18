locals {
  conta_aws_do_new_relic = "754728514883"
  aplicacao_no_new_relic = "oficina-mecanica-api"
  rotas_de_ordem_servico = "(transactionName LIKE '%SpringController/ordens-servico%' OR transactionName LIKE '%SpringController/acompanhamento%')"
}

resource "helm_release" "new_relic" {
  name             = "newrelic-bundle"
  repository       = "https://helm-charts.newrelic.com"
  chart            = "nri-bundle"
  version          = "9.0.5"
  namespace        = "newrelic"
  create_namespace = true
  timeout          = 600

  values = [yamlencode({
    global = {
      cluster = aws_eks_cluster.oficina.name
    }
    "newrelic-infrastructure" = {
      enabled = true
      controlPlane = {
        enabled = false
      }
    }
    "kube-state-metrics" = {
      enabled = true
    }
    "nri-metadata-injection" = {
      enabled = false
    }
  })]

  set_sensitive = [
    {
      name  = "global.licenseKey"
      value = var.chave_de_licenca_do_new_relic
    }
  ]

  depends_on = [aws_eks_node_group.oficina, time_sleep.propagacao_do_acesso]
}

resource "kubernetes_secret_v1" "observabilidade" {
  metadata {
    name      = "observabilidade"
    namespace = kubernetes_namespace_v1.oficina.metadata[0].name
  }

  data = {
    NEW_RELIC_LICENSE_KEY = var.chave_de_licenca_do_new_relic
  }
}

resource "aws_iam_role" "new_relic" {
  name = "NewRelicInfrastructure-Integrations"

  assume_role_policy = jsonencode({
    Version = "2012-10-17"
    Statement = [
      {
        Effect    = "Allow"
        Principal = { AWS = "arn:aws:iam::${local.conta_aws_do_new_relic}:root" }
        Action    = "sts:AssumeRole"
        Condition = { StringEquals = { "sts:ExternalId" = tostring(var.conta_do_new_relic) } }
      }
    ]
  })
}

resource "aws_iam_role_policy_attachment" "new_relic" {
  role       = aws_iam_role.new_relic.name
  policy_arn = "arn:aws:iam::aws:policy/ReadOnlyAccess"
}

resource "time_sleep" "propagacao_da_role_do_new_relic" {
  create_duration = "30s"

  depends_on = [aws_iam_role_policy_attachment.new_relic]
}

resource "newrelic_cloud_aws_link_account" "oficina" {
  name                   = "oficina"
  arn                    = aws_iam_role.new_relic.arn
  metric_collection_mode = "PULL"

  depends_on = [time_sleep.propagacao_da_role_do_new_relic]
}

resource "newrelic_cloud_aws_integrations" "oficina" {
  linked_account_id = newrelic_cloud_aws_link_account.oficina.id

  lambda {
    aws_regions              = [var.regiao]
    fetch_tags               = true
    metrics_polling_interval = 300
  }

  rds {
    aws_regions              = [var.regiao]
    fetch_tags               = true
    metrics_polling_interval = 300
  }
}

resource "newrelic_one_dashboard_json" "oficina" {
  json = templatefile("${path.module}/dashboards/oficina.json.tftpl", {
    conta     = var.conta_do_new_relic
    aplicacao = local.aplicacao_no_new_relic
    cluster   = aws_eks_cluster.oficina.name
    namespace = kubernetes_namespace_v1.oficina.metadata[0].name
  })
}

resource "newrelic_alert_policy" "oficina" {
  name                = "Oficina"
  incident_preference = "PER_CONDITION"
}

resource "newrelic_nrql_alert_condition" "falha_no_processamento_de_os" {
  policy_id                      = newrelic_alert_policy.oficina.id
  type                           = "static"
  name                           = "Falha no processamento de ordem de serviço"
  description                    = "Resposta 5xx numa rota de ordem de serviço ou do cliente: a operação na OS não aconteceu."
  enabled                        = true
  violation_time_limit_seconds   = 3600
  aggregation_window             = 60
  aggregation_method             = "event_timer"
  aggregation_timer              = 30
  expiration_duration            = 300
  open_violation_on_expiration   = false
  close_violations_on_expiration = true

  nrql {
    query = "SELECT count(*) FROM TransactionError WHERE appName = '${local.aplicacao_no_new_relic}' AND ${local.rotas_de_ordem_servico}"
  }

  critical {
    operator              = "above"
    threshold             = 0
    threshold_duration    = 60
    threshold_occurrences = "at_least_once"
  }

  depends_on = [aws_eks_node_group.oficina]
}

resource "newrelic_nrql_alert_condition" "aplicacao_sem_sinal" {
  policy_id                      = newrelic_alert_policy.oficina.id
  type                           = "static"
  name                           = "Aplicação sem sinal"
  description                    = "Nenhuma transação da aplicação, nem das sondas de saúde, por três minutos."
  enabled                        = true
  violation_time_limit_seconds   = 3600
  aggregation_window             = 60
  expiration_duration            = 180
  open_violation_on_expiration   = true
  close_violations_on_expiration = true

  nrql {
    query = "SELECT count(*) FROM Transaction WHERE appName = '${local.aplicacao_no_new_relic}'"
  }

  critical {
    operator              = "below"
    threshold             = 1
    threshold_duration    = 180
    threshold_occurrences = "all"
  }

  depends_on = [aws_eks_node_group.oficina]
}

resource "newrelic_notification_destination" "email" {
  name = "Oficina, e-mail do responsável"
  type = "EMAIL"

  property {
    key   = "email"
    value = var.email_dos_alertas
  }
}

resource "newrelic_notification_channel" "email" {
  name           = "Oficina, e-mail"
  type           = "EMAIL"
  product        = "IINT"
  destination_id = newrelic_notification_destination.email.id

  property {
    key   = "subject"
    value = "Oficina: {{ issueTitle }}"
  }
}

resource "newrelic_workflow" "oficina" {
  name                  = "Oficina"
  muting_rules_handling = "NOTIFY_ALL_ISSUES"

  issues_filter {
    name = "Política Oficina"
    type = "FILTER"

    predicate {
      attribute = "labels.policyIds"
      operator  = "EXACTLY_MATCHES"
      values    = [newrelic_alert_policy.oficina.id]
    }
  }

  destination {
    channel_id = newrelic_notification_channel.email.id
  }
}
