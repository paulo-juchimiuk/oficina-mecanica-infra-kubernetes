resource "aws_eks_addon" "metrics_server" {
  cluster_name                = aws_eks_cluster.oficina.name
  addon_name                  = "metrics-server"
  resolve_conflicts_on_create = "OVERWRITE"

  depends_on = [aws_eks_node_group.oficina]
}
