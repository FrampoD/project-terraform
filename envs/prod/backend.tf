terraform {
  backend "s3" {
    bucket       = "novasphere-tfstate-dma"
    key          = "novasphere/prod/terraform.tfstate"
    region       = "us-east-1"
    encrypt      = true
    use_lockfile = true
  }
}
