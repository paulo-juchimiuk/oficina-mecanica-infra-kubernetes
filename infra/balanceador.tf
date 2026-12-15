resource "aws_security_group" "balanceador" {
  name        = "${var.nome_do_cluster}-balanceador"
  description = "Balanceador interno que recebe o trafego do API Gateway"
  vpc_id      = aws_vpc.oficina.id

  tags = {
    Name = "${var.nome_do_cluster}-balanceador"
  }
}

resource "aws_vpc_security_group_egress_rule" "balanceador_para_os_nos" {
  security_group_id            = aws_security_group.balanceador.id
  referenced_security_group_id = aws_eks_cluster.oficina.vpc_config[0].cluster_security_group_id
  from_port                    = var.porta_da_aplicacao_no_no
  to_port                      = var.porta_da_aplicacao_no_no
  ip_protocol                  = "tcp"
}

resource "aws_vpc_security_group_ingress_rule" "nos_a_partir_do_balanceador" {
  security_group_id            = aws_eks_cluster.oficina.vpc_config[0].cluster_security_group_id
  referenced_security_group_id = aws_security_group.balanceador.id
  from_port                    = var.porta_da_aplicacao_no_no
  to_port                      = var.porta_da_aplicacao_no_no
  ip_protocol                  = "tcp"
}

resource "aws_lb" "oficina" {
  name               = var.nome_do_cluster
  internal           = true
  load_balancer_type = "application"
  security_groups    = [aws_security_group.balanceador.id]
  subnets            = aws_subnet.publica[*].id
}

resource "aws_lb_target_group" "aplicacao" {
  name        = "${var.nome_do_cluster}-aplicacao"
  port        = var.porta_da_aplicacao_no_no
  protocol    = "HTTP"
  target_type = "instance"
  vpc_id      = aws_vpc.oficina.id

  health_check {
    path                = "/actuator/health/readiness"
    matcher             = "200"
    interval            = 15
    healthy_threshold   = 2
    unhealthy_threshold = 3
  }
}

resource "aws_lb_listener" "http" {
  load_balancer_arn = aws_lb.oficina.arn
  port              = 80
  protocol          = "HTTP"

  default_action {
    type             = "forward"
    target_group_arn = aws_lb_target_group.aplicacao.arn
  }
}

resource "aws_autoscaling_attachment" "nos_no_balanceador" {
  autoscaling_group_name = aws_eks_node_group.oficina.resources[0].autoscaling_groups[0].name
  lb_target_group_arn    = aws_lb_target_group.aplicacao.arn
}
