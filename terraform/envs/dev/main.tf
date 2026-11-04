data "aws_ami" "debian" {
  most_recent = true
  owners      = ["136693071363"]

  filter {
    name   = "name"
    values = ["debian-13-amd64-*"]
  }

  filter {
    name   = "virtualization-type"
    values = ["hvm"]
  }
}

data "http" "my_ip" {
  url = "https://api.ipify.org"
}

locals {
  my_cidr = "${chomp(data.http.my_ip.response_body)}/32"
  name = "novasphere-${var.environment}-${var.owner}"
}

resource "aws_key_pair" "main" {
  key_name   = "${local.name}-key"
  public_key = file(pathexpand(var.ssh_public_key_path))
}

module "web" {
  source = "git@github.com:FrampoD/terraform-aws-ec2-server.git?ref=v1.0.0"

  name = "${var.environment}-web"
  ami_id = data.aws_ami.debian.id
  instance_type = var.instance_type
  key_name = aws_key_pair.main.key_name
  admin_cidr = local.my_cidr
  open_ports = [80]
}

module "monitoring" {
  source = "git@github.com:FrampoD/terraform-aws-ec2-server.git?ref=v1.0.0"

  name = "${var.environment}-monitoring"
  ami_id = data.aws_ami.debian.id
  instance_type = var.instance_type
  key_name = aws_key_pair.main.key_name
  admin_cidr = local.my_cidr
  open_ports = [80]
}
