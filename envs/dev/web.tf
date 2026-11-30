locals {
  name = "novasphere-${var.environment}"
}

# --- Security Groups ---------------------------------------------------------
# L'ALB est le seul point d'entree public ; les instances n'acceptent que lui.

resource "aws_security_group" "alb" {
  name        = "${local.name}-alb"
  description = "ALB ${local.name} : HTTP public"
  vpc_id      = module.vpc.vpc_id
}

resource "aws_vpc_security_group_ingress_rule" "alb_http" {
  #checkov:skip=CKV_AWS_260:ALB public par conception, HTTP seulement (pas de domaine dans le lab, voir SECURITE.md)
  security_group_id = aws_security_group.alb.id
  description       = "HTTP depuis Internet"
  ip_protocol       = "tcp"
  from_port         = 80
  to_port           = 80
  cidr_ipv4         = "0.0.0.0/0"
}

resource "aws_vpc_security_group_egress_rule" "alb_to_web" {
  security_group_id            = aws_security_group.alb.id
  description                  = "Vers les instances web uniquement"
  ip_protocol                  = "tcp"
  from_port                    = 80
  to_port                      = 80
  referenced_security_group_id = aws_security_group.web.id
}

resource "aws_security_group" "web" {
  name        = "${local.name}-web"
  description = "Instances web ${local.name} : trafic depuis l'ALB seulement"
  vpc_id      = module.vpc.vpc_id
}

resource "aws_vpc_security_group_ingress_rule" "web_from_alb" {
  security_group_id            = aws_security_group.web.id
  description                  = "HTTP depuis l'ALB seulement"
  ip_protocol                  = "tcp"
  from_port                    = 80
  to_port                      = 80
  referenced_security_group_id = aws_security_group.alb.id
}

resource "aws_vpc_security_group_egress_rule" "web_https" {
  security_group_id = aws_security_group.web.id
  description       = "HTTPS sortant : depots Debian, API SSM"
  ip_protocol       = "tcp"
  from_port         = 443
  to_port           = 443
  cidr_ipv4         = "0.0.0.0/0"
}

resource "aws_vpc_security_group_egress_rule" "web_http" {
  security_group_id = aws_security_group.web.id
  description       = "HTTP sortant : miroirs Debian (apt)"
  ip_protocol       = "tcp"
  from_port         = 80
  to_port           = 80
  cidr_ipv4         = "0.0.0.0/0"
}

# --- Launch Template ---------------------------------------------------------

resource "aws_launch_template" "web" {
  name_prefix   = "${local.name}-"
  image_id      = data.aws_ami.debian.id
  instance_type = var.instance_type

  vpc_security_group_ids = [aws_security_group.web.id]

  # Le script ne recoit que des noms (projet, environnement, region), jamais de secret.
  user_data = base64encode(templatefile("${path.module}/bootstrap.sh", {
    project     = "novasphere"
    environment = var.environment
    region      = var.aws_region
    secret_path = aws_ssm_parameter.db_password.name
  }))

  iam_instance_profile {
    name = var.instance_profile_name
  }

  metadata_options {
    http_endpoint               = "enabled"
    http_tokens                 = "required" # IMDSv2 exige
    http_put_response_hop_limit = 1
  }

  tag_specifications {
    resource_type = "instance"
    tags          = { Name = "${local.name}-web" }
  }
}

# --- ALB, target group, listener ---------------------------------------------

resource "aws_lb" "web" {
  #checkov:skip=CKV_AWS_91:Logs d'acces ALB hors perimetre (bucket de logs non prevu, voir SECURITE.md)
  #checkov:skip=CKV_AWS_150:Pas de protection contre la suppression : l'infra est detruite apres chaque session de lab
  #checkov:skip=CKV2_AWS_28:Pas de WAF dans le perimetre du projet
  name                       = local.name
  load_balancer_type         = "application"
  subnets                    = module.vpc.public_subnets
  security_groups            = [aws_security_group.alb.id]
  drop_invalid_header_fields = true
}

resource "aws_lb_target_group" "web" {
  name     = "${local.name}-web"
  port     = 80
  protocol = "HTTP"
  vpc_id   = module.vpc.vpc_id

  health_check {
    path    = "/"
    matcher = "200"
  }
}

resource "aws_lb_listener" "http" {
  #checkov:skip=CKV_AWS_2:HTTP seulement, pas de domaine ni de certificat dans le lab (voir SECURITE.md)
  #checkov:skip=CKV_AWS_103:Idem, pas de TLS sans certificat
  #checkov:skip=CKV2_AWS_20:Idem, pas de redirection HTTPS sans listener 443
  load_balancer_arn = aws_lb.web.arn
  port              = 80
  protocol          = "HTTP"

  default_action {
    type             = "forward"
    target_group_arn = aws_lb_target_group.web.arn
  }
}

# --- Auto Scaling Group ------------------------------------------------------

resource "aws_autoscaling_group" "web" {
  name                = "${local.name}-web"
  min_size            = 2
  max_size            = 4
  desired_capacity    = 2
  vpc_zone_identifier = module.vpc.public_subnets
  target_group_arns   = [aws_lb_target_group.web.arn]

  # Remplace une instance que l'ALB juge en mauvaise sante, pas seulement une instance arretee.
  health_check_type         = "ELB"
  health_check_grace_period = 300

  # Le secret doit exister avant que les instances demarrent et le lisent.
  depends_on = [aws_ssm_parameter.db_password]

  launch_template {
    id      = aws_launch_template.web.id
    version = aws_launch_template.web.latest_version
  }

  # Une nouvelle version du Launch Template remplace les instances progressivement.
  instance_refresh {
    strategy = "Rolling"
    preferences {
      min_healthy_percentage = 50
    }
  }

  tag {
    key                 = "Name"
    value               = "${local.name}-web"
    propagate_at_launch = true
  }
}
