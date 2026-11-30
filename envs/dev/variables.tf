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
