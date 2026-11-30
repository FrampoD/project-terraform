# Module web-stack

Module de l'équipe : la « pile web » commune à dev et prod.

Il est appelé pour l'instance en chemin local (`../../modules/web-stack`). Le cahier des charges demande de le publier dans son propre dépôt Git public (`terraform-aws-novasphere-web`) et de l'appeler par un tag, comme dans l'exemple ci-dessous.

Il crée : Security Groups (ALB public en HTTP, instances joignables depuis l'ALB seulement), Launch Template (IMDSv2, profil IAM, amorçage par `bootstrap.sh`), ALB, target group, listener HTTP et Auto Scaling Group (minimum 2, health check ELB).

## Utilisation

```hcl
module "web" {
  source = "git::https://github.com/FrampoD/terraform-aws-novasphere-web.git?ref=v1.0.0"

  environment = var.environment
  vpc_id      = module.vpc.vpc_id
  subnet_ids  = module.vpc.public_subnets
  ami_id      = data.aws_ami.debian.id
}
```

Le module ne contient pas de bloc `provider` : c'est l'appelant qui le configure.

## Entrées principales

| Variable | Rôle | Défaut |
|---|---|---|
| `environment` | `dev` ou `prod` (validé) | — |
| `vpc_id`, `subnet_ids` | réseau (au moins 2 subnets, validé) | — |
| `ami_id` | AMI Debian 12 | — |
| `instance_type` | type d'instance | `t3.micro` |
| `instance_profile_name` | profil IAM | `LabInstanceProfile` |
| `min_size` / `max_size` / `desired_capacity` | taille de l'ASG (`min_size >= 2`, validé) | 2 / 4 / 2 |

## Sorties

`alb_dns_name`, `target_group_arn`, `asg_name`, `web_security_group_id`.

## Le secret

Le script de démarrage lit `/<project>/<environment>/db_password` dans Parameter Store. Le paramètre est créé par l'environnement appelant, pas par le module. La page affiche « Secret charge : oui/non », jamais la valeur.

## Versions

Une version par évolution, publiée par un tag `vX.Y.Z` qu'on ne modifie jamais après publication.
