terraform {
  backend "s3" {
    key          = "kubernetes/terraform.tfstate"
    region       = "us-east-1"
    use_lockfile = true
  }
}
