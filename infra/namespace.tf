resource "kubernetes_namespace_v1" "oficina" {
  metadata {
    name = var.namespace
  }

  depends_on = [time_sleep.propagacao_do_acesso]
}
