output "alb_dns_name" {
  description = "Nom DNS public de l'ALB (URL de l'application)"
  value       = aws_lb.web.dns_name
}

output "target_group_arn" {
  description = "ARN du target group des instances web"
  value       = aws_lb_target_group.web.arn
}

output "asg_name" {
  description = "Nom du groupe d'auto-scaling"
  value       = aws_autoscaling_group.web.name
}

output "web_security_group_id" {
  description = "Security Group des instances web"
  value       = aws_security_group.web.id
}
