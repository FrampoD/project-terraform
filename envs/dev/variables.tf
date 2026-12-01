variable "aws_region" {
  description = "Region AWS de deploiement (imposee par le Learner Lab)"
  type        = string
  default     = "us-east-1"
}

variable "owner" {
  description = "Trigramme du referent, utilise pour tagger les ressources"
  type        = string

  validation {
    condition     = can(regex("^[a-z]{3}$", var.owner))
    error_message = "Le trigramme doit etre compose de 3 lettres minuscules."
  }
}

variable "environment" {
  description = "dev ou prod"
  type        = string

  validation {
    condition     = contains(["dev", "prod"], var.environment)
    error_message = "environment doit valoir dev ou prod."
  }
}

variable "instance_type" {
  description = "Type d'instance EC2"
  type        = string
  default     = "t3.micro"
}

variable "instance_profile_name" {
  description = "Profil IAM des instances (LabInstanceProfile dans le Learner Lab, creation de role interdite)"
  type        = string
  default     = "LabInstanceProfile"
}

variable "db_password" {
  description = "Secret applicatif, fourni uniquement par TF_VAR_db_password ; jamais ecrit dans le state ni le plan"
  type        = string
  ephemeral   = true
  sensitive   = true
  # Pas de valeur par defaut : un defaut serait un secret dans le code.
}

variable "db_password_version" {
  description = "A incrementer pour pousser une nouvelle valeur du secret (value_wo n'est pas compare)"
  type        = number
  default     = 1
}

variable "variable_tag" {
  description = "Définir le lien du tag"
  type        = string
  default     = "git::https://github.com/FrampoD/terraform-aws-ec2-server.git?ref=v2.1.0"
}
