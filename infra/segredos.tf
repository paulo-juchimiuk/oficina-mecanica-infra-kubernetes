resource "random_password" "jwt_de_funcionario" {
  length  = 64
  special = false
}

resource "aws_secretsmanager_secret" "jwt_de_funcionario" {
  name                    = "oficina/aplicacao/jwt-segredo"
  recovery_window_in_days = 0
}

resource "aws_secretsmanager_secret_version" "jwt_de_funcionario" {
  secret_id     = aws_secretsmanager_secret.jwt_de_funcionario.id
  secret_string = random_password.jwt_de_funcionario.result
}
