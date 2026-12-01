module "vpc" {
  #checkov:skip=CKV_TF_1:Module du registre epingle par contrainte de version (~> 6.0), integrite garantie par le registre (voir SECURITE.md)
  source  = "terraform-aws-modules/vpc/aws"
  version = "~> 6.0"

  name = "novasphere-${var.environment}"
  cidr = "10.0.0.0/16"

  azs            = ["us-east-1a", "us-east-1b"]
  public_subnets = ["10.0.1.0/24", "10.0.2.0/24"]

  # Pas de NAT Gateway (facturee a l'heure) : les instances sont en subnet public,
  # mais leur Security Group n'accepte que le trafic venant de l'ALB.
  enable_nat_gateway      = false
  map_public_ip_on_launch = true

  # SG par defaut du VPC gere par Terraform, sans aucune regle : tout trafic bloque.
  manage_default_security_group  = true
  default_security_group_ingress = []
  default_security_group_egress  = []
}
