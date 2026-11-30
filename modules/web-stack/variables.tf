variable "project" {
  description = "Nom du projet, prefixe des ressources et du chemin du secret (/<project>/<environment>/...)"
  type        = string
  default     = "novasphere"

  validation {
    condition     = can(regex("^[a-z][a-z0-9-]{2,20}$", var.project))
    error_message = "project : minuscules, chiffres et tirets, 3 a 21 caracteres."
  }
}

variable "environment" {
  description = "Environnement deploye : dev ou prod"
  type        = string

  validation {
    condition     = contains(["dev", "prod"], var.environment)
    error_message = "environment doit valoir dev ou prod."
  }
}

variable "aws_region" {
  description = "Region utilisee par le script de demarrage pour lire le secret"
  type        = string
  default     = "us-east-1"
}

variable "vpc_id" {
  description = "VPC dans lequel creer les Security Groups et le target group"
  type        = string
}

variable "subnet_ids" {
  description = "Subnets publics (au moins deux zones) pour l'ALB et l'ASG"
  type        = list(string)

  validation {
    condition     = length(var.subnet_ids) >= 2
    error_message = "L'ALB exige au moins deux subnets dans deux zones differentes."
  }
}

variable "ami_id" {
  description = "AMI des instances (Debian 12)"
  type        = string
}

variable "instance_type" {
  description = "Type d'instance EC2"
  type        = string
  default     = "t3.micro"
}

variable "instance_profile_name" {
  description = "Profil IAM des instances ; dans le Learner Lab, seul LabInstanceProfile est disponible"
  type        = string
  default     = "LabInstanceProfile"
}

variable "min_size" {
  description = "Nombre minimal d'instances dans l'ASG"
  type        = number
  default     = 2

  validation {
    condition     = var.min_size >= 2
    error_message = "min_size doit valoir au moins 2 (haute disponibilite exigee par le socle)."
  }
}

variable "max_size" {
  description = "Nombre maximal d'instances dans l'ASG"
  type        = number
  default     = 4
}

variable "desired_capacity" {
  description = "Nombre d'instances souhaite dans l'ASG"
  type        = number
  default     = 2
}
