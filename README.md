# NovaSphere : infrastructure web multi-environnements

Site web NovaSphere déployé sur AWS en deux environnements (`dev`, `prod`) par Terraform et GitHub Actions. Chaque environnement contient un VPC sur deux zones, un ALB et un Auto Scaling Group d'au moins 2 instances Debian (nginx). Le secret applicatif est stocké dans Parameter Store.

- Module de l'équipe (pile web) : [`FrampoD/terraform-aws-ec2-server`](https://github.com/FrampoD/terraform-aws-ec2-server), appelé au tag `v2.1.1`
- Architecture : [ARCHITECTURE.md](ARCHITECTURE.md) · Sécurité : [SECURITE.md](SECURITE.md) · Règles d'équipe : [CONTRIBUTING.md](CONTRIBUTING.md)

## 1. Prérequis

- Un AWS Academy Learner Lab démarré (région `us-east-1`) : celui du **référent AWS**
- Terraform >= 1.14, AWS CLI v2, Git, GitHub CLI (`gh`) pour le script des secrets
- Dans le terminal : le bloc « AWS CLI » de *AWS Details* collé dans `~/.aws/credentials`, puis vérifier :

```bash
aws sts get-caller-identity
```

## 2. Créer le bucket de state (une fois par lab)

Le lab interdit la ressource Terraform `aws_s3_bucket` : le bucket se crée à la CLI. Remplacer `dma` par le trigramme du référent, ici et dans `envs/*/backend.tf`.

```bash
BUCKET=novasphere-tfstate-dma
aws s3api create-bucket --bucket "$BUCKET" --region us-east-1
aws s3api put-bucket-versioning --bucket "$BUCKET" --versioning-configuration Status=Enabled
aws s3api put-bucket-encryption --bucket "$BUCKET" \
  --server-side-encryption-configuration '{"Rules":[{"ApplyServerSideEncryptionByDefault":{"SSEAlgorithm":"AES256"}}]}'
aws s3api put-public-access-block --bucket "$BUCKET" \
  --public-access-block-configuration BlockPublicAcls=true,IgnorePublicAcls=true,BlockPublicPolicy=true,RestrictPublicBuckets=true
```

## 3. Configurer le dépôt GitHub (une fois)

Dans **Settings** :

| Où | Quoi |
|---|---|
| Secrets and variables > Actions > **Secrets** | `AWS_ACCESS_KEY_ID`, `AWS_SECRET_ACCESS_KEY`, `AWS_SESSION_TOKEN` (via le script ci-dessous), `DB_PASSWORD_DEV`, `DB_PASSWORD_PROD` (saisis à la main, valeurs différentes) |
| Secrets and variables > Actions > **Variables** | `OWNER` = trigramme du référent (ex. `dma`) |
| Environments | `dev` (sans règle), `prod` avec *Required reviewers* = les autres membres |
| Branches > protection de `main` | PR obligatoire, 1 approbation, approbations annulées au nouveau push, pas de force-push, appliqué aux administrateurs |
| Collaborators | les membres de l'équipe et l'intervenant, personne d'autre |

À **chaque Start Lab** (les identifiants expirent après 4 h), le référent met à jour les trois secrets AWS :

```bash
./scripts/ci-secrets.sh FrampoD/project-terraform
```

## 4. Déployer (chemin normal : par la CI)

1. Créer une branche, modifier le code, pousser, ouvrir une pull request.
2. La CI lance `fmt -check`, `validate` et poste le **plan de dev et de prod** en commentaire.
3. Un autre membre relit le plan et approuve. On merge.
4. La CI applique **dev** à partir du fichier de plan, puis attend l'**approbation** pour **prod**.
5. L'URL de chaque environnement apparaît dans le résumé du run (*Summary*).

Avant de merger, vérifier qu'il reste au moins 30 minutes de session dans le lab. Si la session expire pendant un apply, le state n'est pas entièrement enregistré et un verrou reste en place (voir SECURITE.md, section 6).

## 5. Déployer en local (diagnostic, poste du référent)

```bash
cd envs/dev                                     # ou envs/prod
cp terraform.tfvars.example terraform.tfvars    # jamais commité
read -rs TF_VAR_db_password && export TF_VAR_db_password   # saisie masquée
terraform init
terraform plan -out=tfplan
terraform apply tfplan
```

## 6. Vérifier

```bash
curl http://$(terraform output -raw alb_dns_name)/
```

La page affiche l'environnement (`dev` ou `prod`), le nom de l'instance (il change entre deux rafraîchissements : l'ALB répartit la charge) et `Secret charge : oui`.

Pour vérifier que le secret ne fuit pas :

```bash
terraform state pull | grep -c "<valeur du secret>"   # doit renvoyer 0
```

## 7. Détruire (fin de chaque session de travail)

L'ALB et les instances sont facturés à l'heure : rien ne tourne entre deux sessions.

```bash
cd envs/prod && terraform destroy
cd ../dev   && terraform destroy
```

Le paramètre SSM est détruit avec le reste. Le bucket de state est conservé. Le prochain `apply` reconstruit tout en quelques minutes.

## Structure

```
envs/dev, envs/prod     mêmes fichiers ; seule la clé du backend diffère, le reste passe par les variables
  versions.tf           provider aws + default_tags
  backend.tf            state S3 chiffré, use_lockfile = true, clé par environnement
  variables.tf          owner, environment (validé), instance_type, db_password (ephemeral, sans défaut)
  network.tf            module VPC du registre : 2 zones, subnets publics, sans NAT Gateway
  main.tf               AMI Debian 12 + appel du module de l'équipe (ref=v2.1.1)
  secrets.tf            aws_ssm_parameter SecureString en value_wo
  outputs.tf            alb_dns_name, vpc_id, asg_name
  ci_oidc_compte_classique.tf.exemple   OIDC documentaire (non appliqué dans le lab)
.github/workflows       terraform-pr.yml (plan en PR), terraform-apply.yml (apply dev/prod, drift)
scripts/ci-secrets.sh   identifiants du lab vers les secrets du dépôt
```
