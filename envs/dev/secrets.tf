# Secret applicatif de l'environnement, dans Parameter Store (SecureString, chiffre par KMS).
# value_wo = ecriture seule : Terraform envoie la valeur a AWS sans jamais l'enregistrer
# dans le state ni dans le plan. Comme il ne la connait pas, il ne detecte un changement
# que par l'increment de value_wo_version.
resource "aws_ssm_parameter" "db_password" {
  #checkov:skip=CKV_AWS_337:Cle KMS geree par AWS (alias/aws/ssm) ; cle client non autorisee dans le lab
  name             = "/novasphere/${var.environment}/db_password"
  description      = "Secret applicatif NovaSphere ${var.environment}"
  type             = "SecureString"
  value_wo         = var.db_password
  value_wo_version = var.db_password_version
}
