terraform {
  backend "s3" {
    bucket = "novasphere-tfstate-dma"
    key = "novasphere/terraform.tfstate"
    region = "us-east-1"
    encrypt = true
    use_lockfile = true
  }
}
