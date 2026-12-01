data "aws_ami" "debian" {
  most_recent = true
  owners      = ["136693071363"] # compte officiel Debian

  filter {
    name   = "name"
    values = ["debian-12-amd64-*"]
  }

  filter {
    name   = "virtualization-type"
    values = ["hvm"]
  }
}

# La pile web commune a dev et prod, epinglee sur un tag : les deux environnements
# appellent exactement le meme code.
module "web" {
  #checkov:skip=CKV_TF_1:Le cahier des charges impose un appel par tag (ref=vX.Y.Z) ; tag jamais modifie apres publication (voir SECURITE.md)
  source = "git::https://github.com/FrampoD/terraform-aws-ec2-server.git?ref=v2.1.0"

  environment           = var.environment
  aws_region            = var.aws_region
  vpc_id                = module.vpc.vpc_id
  subnet_ids            = module.vpc.public_subnets
  ami_id                = data.aws_ami.debian.id
  instance_type         = var.instance_type
  instance_profile_name = var.instance_profile_name

  # Le secret doit exister avant que les instances demarrent et le lisent.
  depends_on = [aws_ssm_parameter.db_password]
}
