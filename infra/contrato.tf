locals {
  contrato = {
    "/oficina/rede/vpc-id"                  = aws_vpc.oficina.id
    "/oficina/rede/sub-redes"               = join(",", aws_subnet.publica[*].id)
    "/oficina/rede/sub-redes-privadas"      = join(",", aws_subnet.privada[*].id)
    "/oficina/rede/sg-dos-nos"              = aws_eks_cluster.oficina.vpc_config[0].cluster_security_group_id
    "/oficina/cluster/nome"                 = aws_eks_cluster.oficina.name
    "/oficina/balanceador/listener-arn"     = aws_lb_listener.http.arn
    "/oficina/balanceador/sg"               = aws_security_group.balanceador.id
    "/oficina/balanceador/target-group-arn" = aws_lb_target_group.aplicacao.arn
    "/oficina/aplicacao/segredo-jwt-arn"    = aws_secretsmanager_secret.jwt_de_funcionario.arn
  }
}

resource "aws_ssm_parameter" "contrato" {
  for_each = local.contrato

  name  = each.key
  type  = "String"
  value = each.value
}
