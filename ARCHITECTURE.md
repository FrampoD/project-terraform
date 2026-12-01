# Architecture

## Schéma (un environnement ; dev et prod sont identiques et séparés)

```
                 Internet
                    │ HTTP :80
          ┌─────────▼──────────┐   SG alb : entrée 80 depuis 0.0.0.0/0
          │  Application Load  │            sortie 80 vers SG web seulement
          │     Balancer       │
          └─────────┬──────────┘
                    │ listener :80 → target group (health check GET / = 200)
     ┌──────────────┴──────────────┐
┌────▼─────┐                  ┌────▼─────┐   Auto Scaling Group : min 2, max 4
│ EC2 web  │  us-east-1a      │ EC2 web  │  us-east-1b      health_check_type = ELB
│ nginx    │  10.0.1.0/24     │ nginx    │  10.0.2.0/24
└────┬─────┘                  └────┬─────┘   SG web : entrée 80 depuis SG alb seulement, pas de SSH
     │ au démarrage (bootstrap.sh, profil IAM, IMDSv2)
     ▼
SSM Parameter Store  /novasphere/<env>/db_password  (SecureString)

VPC 10.0.0.0/16 (module terraform-aws-modules/vpc), 2 subnets publics, Internet Gateway, sans NAT
State : s3://novasphere-tfstate-<trigramme>/novasphere/<env>/terraform.tfstate (verrou use_lockfile)
```

## Décisions et alternatives écartées

| Décision | Pourquoi | Alternative écartée |
|---|---|---|
| Un répertoire par environnement (`envs/dev`, `envs/prod`) | State séparé, clé de backend visible dans le code, impossible de se tromper d'environnement | Workspaces : un seul code et un état implicite, interdits par le cahier des charges |
| Un module d'équipe dans son propre dépôt (`terraform-aws-ec2-server`), appelé par tag (`v2.1.1`) | dev et prod exécutent le même code ; une évolution passe par un nouveau tag, testé en dev avant prod | Module local (`../../modules`) : pas de version, une modification touche les deux environnements à la fois |
| VPC du registre public | Module maintenu et documenté, inutile de réécrire VPC, subnets, routes et IGW | VPC écrit à la main : plus de code, aucun gain |
| Subnets publics sans NAT Gateway | La NAT est facturée à l'heure et consomme le budget du lab ; les instances restent protégées par leur SG | Subnets privés + NAT : plus propre en production, trop cher dans le lab |
| ALB + ASG (min 2, health check ELB) | Haute disponibilité sur deux zones ; une instance défaillante est remplacée automatiquement | Instances seules (`fin-S7` prod) : pas de répartition, pas d'auto-réparation |
| ASG recréé à chaque version du Launch Template (module `v2.1.0` et suivants) : nom de l'ASG lié à la version, `create_before_destroy`, `min_elb_capacity` | Le lab refuse `autoscaling:StartInstanceRefresh`. Terraform crée le nouvel ASG, attend 2 instances saines derrière l'ALB, puis supprime l'ancien : pas de coupure | Bloc `instance_refresh` (module `v2.0.0`) : l'apply aurait échoué à la première modification du Launch Template |
| Amorçage par script court (user_data via `templatefile`) | Lisible, reproductible ; le script reçoit seulement le nom de son environnement | Image Packer ou Ansible : relèvent des extensions |
| Secret dans Parameter Store, `value_wo` + variable `ephemeral` | La valeur n'est jamais dans le code, le state, le plan ni le user_data | Secret dans `user_data` ou en `default` : fuite garantie |
| Profil `LabInstanceProfile` | Le lab interdit de créer des rôles IAM | Rôle dédié à moindre privilège : décrit dans SECURITE.md |
| CI par identifiants de session du lab | OIDC impossible dans le lab (création du fournisseur refusée) | OIDC : documenté dans `ci_oidc_compte_classique.tf.exemple` |

## Extension choisie

Aucune. L'équipe a donné la priorité au socle : la chaîne complète (PR, plan, merge, déploiement par la CI, secret lu par l'instance) devait être fiable avant tout ajout.

Pistes non réalisées, par ordre de priorité : contrôles de sécurité dans la CI (Gitleaks, Checkov bloquant, analyse des workflows, scan DAST de dev), puis, sur un compte AWS classique, OIDC, HTTPS (certificat ACM) et un rôle IAM par environnement.

Le dossier `ansible/` vient du dépôt de départ des TP, où il configurait nginx sur l'instance unique. Il n'est pas utilisé par le déploiement actuel : la configuration passe par `bootstrap.sh`, dans le module.
