output "nome_do_cluster" {
  description = "Nome do cluster EKS criado"
  value       = aws_eks_cluster.oficina.name
}

output "regiao" {
  description = "Regiao onde o cluster foi criado"
  value       = var.regiao
}

output "comando_do_kubeconfig" {
  description = "Comando que aponta o kubectl para o cluster criado"
  value       = "aws eks update-kubeconfig --region ${var.regiao} --name ${aws_eks_cluster.oficina.name}"
}

output "namespace" {
  description = "Namespace onde a aplicacao e publicada"
  value       = kubernetes_namespace_v1.oficina.metadata[0].name
}

output "painel_do_new_relic" {
  description = "Endereco do dashboard Oficina no New Relic, recriado a cada apply"
  value       = newrelic_one_dashboard_json.oficina.permalink
}
