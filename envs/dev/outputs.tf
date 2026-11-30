output "alb_dns_name" {
  description = "URL de l'application : http://<alb_dns_name>/"
  value       = module.web.alb_dns_name
}

output "vpc_id" {
  description = "VPC de l'environnement"
  value       = module.vpc.vpc_id
}

output "asg_name" {
  description = "Groupe d'auto-scaling (pour retrouver les instances)"
  value       = module.web.asg_name
}
