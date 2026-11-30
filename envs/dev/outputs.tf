output "alb_dns_name" {
  description = "URL de l'application : http://<alb_dns_name>/"
  value       = aws_lb.web.dns_name
}

output "vpc_id" {
  description = "VPC de l'environnement"
  value       = module.vpc.vpc_id
}

output "asg_name" {
  description = "Groupe d'auto-scaling (pour retrouver les instances)"
  value       = aws_autoscaling_group.web.name
}
