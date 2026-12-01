# Sécurité

## 1. Les secrets et où ils vivent

| Secret | Où il vit | Où il ne doit **jamais** apparaître |
|---|---|---|
| Mot de passe applicatif dev | Secret GitHub `DB_PASSWORD_DEV` → `TF_VAR_db_password` → SSM `/novasphere/dev/db_password` (SecureString) → `/etc/novasphere/app.conf` sur les instances dev (root, 0640) | code, `terraform.tfvars`, state, plan, user_data, logs CI, page web |
| Mot de passe applicatif prod | Idem avec `DB_PASSWORD_PROD` et `/novasphere/prod/...` | idem |
| Identifiants AWS de la CI | Secrets GitHub `AWS_ACCESS_KEY_ID`, `AWS_SECRET_ACCESS_KEY`, `AWS_SESSION_TOKEN` (session du lab, 4 h) | code, logs (masqués par GitHub) |

Mécanismes :

- `variable "db_password"` est `ephemeral = true` et sans valeur par défaut. Terraform ne l'écrit ni dans le state ni dans le fichier de plan.
- `aws_ssm_parameter` utilise `value_wo` (argument en écriture seule). La valeur est envoyée à AWS mais pas mémorisée. Pour changer le secret, on incrémente `db_password_version`.
- Le `user_data` ne contient que le **chemin** du paramètre, rendu par `templatefile`. L'instance lit la valeur au démarrage avec son profil IAM.
- La page affiche `Secret charge : oui/non`, jamais la valeur.

Vérifications à faire avant la soutenance :

```bash
terraform state pull | grep -c "<valeur>"        # 0 attendu
git log -p | grep -c "<valeur>"                  # 0 attendu
aws ec2 describe-launch-template-versions --launch-template-name <nom> \
  --query 'LaunchTemplateVersions[0].LaunchTemplateData.UserData' --output text | base64 -d   # pas de secret
```

## 2. Politique IAM idéale des instances

Le lab impose `LabInstanceProfile`, beaucoup trop large. Hors lab, chaque environnement aurait son propre rôle, limité à la lecture de **son** chemin :

```json
{
  "Version": "2012-10-17",
  "Statement": [
    {
      "Effect": "Allow",
      "Action": "ssm:GetParameter",
      "Resource": "arn:aws:ssm:us-east-1:<compte>:parameter/novasphere/<env>/*"
    },
    {
      "Effect": "Allow",
      "Action": "kms:Decrypt",
      "Resource": "arn:aws:kms:us-east-1:<compte>:alias/aws/ssm"
    }
  ]
}
```

Ainsi, une instance de dev qui tente de lire `/novasphere/prod/...` reçoit `AccessDeniedException`. On y ajouterait `AmazonSSMManagedInstanceCore` pour Session Manager.

## 3. Réseau

- SG alb : seul le port 80 est ouvert sur Internet, et la sortie va uniquement vers le SG web.
- SG web : il n'accepte en entrée que le port 80 venant du SG alb. **Aucun port 22.** En sortie : 80 et 443, pour apt et l'API SSM.
- Il n'y a pas de paire de clés SSH. L'administration passe par Session Manager.
- IMDSv2 est exigé (`http_tokens = "required"`, hop limit 1), ce qui protège contre le vol des identifiants du profil par SSRF.

## 4. CI : écart avec OIDC

| | Learner Lab (utilisé) | Compte classique (documenté) |
|---|---|---|
| Authentification | 3 identifiants de session copiés dans les secrets du dépôt | Fédération OIDC : GitHub présente un jeton signé, AWS délivre des identifiants temporaires du rôle |
| Secret stocké dans GitHub | Oui (expire après 4 h) | Aucun |
| Portée | Tout le lab | Rôle limité à un dépôt et à un environnement (condition `sub`) |
| Raison | Le lab refuse `aws_iam_openid_connect_provider` et la création de rôles | voir `envs/dev/ci_oidc_compte_classique.tf.exemple` |

Mesures complémentaires : `permissions:` minimales dans les workflows, jamais de `pull_request_target`, travail par branches (pas de forks), seuls les membres et l'intervenant sont collaborateurs.

Protections GitHub (actives depuis le passage du dépôt en public, le 1er décembre 2026) :

- `main` protégée : pull request obligatoire avec approbation.
- Environnement `prod` : relecteurs obligatoires et *Prevent self-review*. Le job `apply-prod` attend l'approbation d'un membre qui n'a pas déclenché le déploiement. Seules les branches protégées peuvent déployer.
- Ces règles n'étaient pas disponibles tant que le dépôt était privé : sur l'offre gratuite de GitHub, les relecteurs obligatoires d'un environnement sont réservés aux dépôts publics (documentation GitHub, « Deployments and environments »).

## 5. Résultats du scan

Commande : `checkov -d . --download-external-modules true` en local, ou le job `checkov` du workflow `terraform-pr.yml`, lancé à chaque pull request (`soft_fail` : les résultats sont lus dans le run, sans bloquer la PR).

### Premier scan (PR #1, 1er décembre 2026)

Résultat : une seule règle en échec, `CKV_TF_1` (« Ensure Terraform module sources use a commit hash »), sur 4 emplacements : `envs/dev/main.tf`, `envs/prod/main.tf` (module de l'équipe) et `envs/dev/network.tf`, `envs/prod/network.tf` (module VPC du registre).

Constat associé : ce premier scan **n'analysait pas le code du module**. Depuis qu'il est appelé par tag depuis son dépôt, checkov ne le télécharge pas par défaut. Corrigé en activant `download_external_modules` dans le job.

| Règle | Emplacement | Traitement |
|---|---|---|
| Source de module par hash de commit (CKV_TF_1) | Appel du module de l'équipe | Documenté (`#checkov:skip`) : le cahier des charges impose un appel par tag `ref=vX.Y.Z`. Risque : un tag Git peut être déplacé. Maîtrise : dépôt du module contrôlé par l'équipe, règle « un tag publié n'est jamais modifié » (CONTRIBUTING.md). |
| Source de module par hash de commit (CKV_TF_1) | Module VPC du registre | Documenté (`#checkov:skip`) : un module du registre est référencé par version, pas par hash ; contrainte `~> 6.0`. |

Avertissement GitHub relevé au même run : `actions/checkout@v4` s'exécute sur Node.js 20, déprécié. Corrigé : passage à `actions/checkout@v5`.

### Deuxième scan, module compris (PR #1, 1er décembre 2026)

Avec `download_external_modules`, checkov analyse aussi le module de l'équipe (tag `v2.0.0`) et le module VPC. Cinq règles restent en échec :

| Règle | Ressource | Traitement |
|---|---|---|
| SG par défaut du VPC fermé (CKV2_AWS_12) | `module.vpc` | Faux positif confirmé : `manage_default_security_group = true` avec des listes de règles vides, rendues explicites dans `network.tf` (le SG par défaut ne laisse passer aucun trafic). L'alerte persiste au troisième scan, après ce changement : checkov ne résout pas ces valeurs à travers le module. Vérifiable après déploiement : `aws ec2 describe-security-groups --filters Name=vpc-id,Values=<vpc_id> Name=group-name,Values=default` doit renvoyer des listes `IpPermissions` et `IpPermissionsEgress` vides. |
| Pas d'IP publique par défaut sur les subnets (CKV_AWS_130) | `module.vpc` | Documenté, choix de conception : sans NAT Gateway (facturée à l'heure dans le lab), les instances ont besoin d'une IP publique pour joindre apt et l'API SSM. Compensation : le SG web n'accepte que le trafic venant du SG de l'ALB, aucun port SSH. |
| Redirection HTTP vers HTTPS (CKV2_AWS_20) | ALB (module) | Documenté : ni domaine ni certificat dans le lab ; correspond à l'extension HTTPS. Le `#checkov:skip` du module est posé sur le listener alors que cette règle porte sur l'ALB : à déplacer dans une prochaine version du module (`v2.0.1`). |
| Load balancer en HTTP (CKV_AWS_378) | Target group / listener (module) | Documenté : même cause, HTTP seulement faute de certificat. |
| Entrée 0.0.0.0/0 sur le port 80 (CKV_AWS_260) | SG de l'ALB (module) | Documenté, choix de conception : l'ALB est le point d'entrée public ; seul le port 80 est ouvert, et les instances ne sont pas exposées. |

Règles traitées dans le code du module et **non signalées en échec** au deuxième scan (corrigées ou exception justifiée par `#checkov:skip`) :

| Règle | Ressource | Traitement |
|---|---|---|
| IMDSv2 (CKV_AWS_79) | Launch Template | Corrigé : `http_tokens = "required"` |
| En-têtes HTTP invalides (CKV_AWS_131) | ALB | Corrigé : `drop_invalid_header_fields = true` |
| Logs d'accès ALB (CKV_AWS_91) | ALB | `#checkov:skip` : pas de bucket de logs dans le périmètre |
| Protection contre la suppression (CKV_AWS_150) | ALB | `#checkov:skip` : l'infra est détruite à chaque fin de session |
| HTTPS sur le listener (CKV_AWS_2, CKV_AWS_103) | Listener | `#checkov:skip` : ni domaine ni certificat dans le lab |
| WAF (CKV2_AWS_28) | ALB | `#checkov:skip` : hors périmètre |
| Clé KMS client (CKV_AWS_337) | Paramètre SSM | `#checkov:skip` : clé gérée AWS ; clé client non prévue dans le lab |

Avertissements GitHub du même run : `actions/github-script@v7` (passé en `v8`) et `hashicorp/setup-terraform@v3` s'exécutent sur Node.js 20, déprécié. `setup-terraform` est conservé en `v3` : simple avertissement, sans effet sur le résultat.

### Troisième scan (PR #1, 1er décembre 2026)

Mêmes cinq règles en échec, traitées ci-dessus : `CKV2_AWS_12` (faux positif confirmé), `CKV_AWS_130`, `CKV2_AWS_20`, `CKV_AWS_378` et `CKV_AWS_260` (choix de conception documentés). Seul l'avertissement Node.js 20 de `setup-terraform@v3` subsiste.

Le déplacement du `#checkov:skip` de `CKV2_AWS_20` vers l'ALB n'a pas été fait dans les versions `v2.1.0` et `v2.1.1` du module : l'exception reste documentée ici.

## 6. Incidents d'exploitation (1er décembre 2026)

Tous liés aux contraintes du Learner Lab. Chacun a été diagnostiqué à partir du message d'erreur exact.

| Symptôme | Cause | Correction | Prévention |
|---|---|---|---|
| Jobs CI en échec : `ExpiredToken` | Session du lab expirée (4 h) | Start Lab, mise à jour des trois secrets AWS du dépôt, relance du run | `scripts/ci-secrets.sh` à chaque Start Lab |
| Page « Secret charge : non » | À la fin d'une session, le lab arrête les instances et l'ASG les remplace aussitôt. Les remplaçantes démarrent lab coupé : `ssm:GetParameter` refusé par une SCP (`explicit deny in a service control policy`, lu avec `aws ec2 get-console-output`). Le script de démarrage ne s'exécute qu'une fois | Remplacement des instances une par une, lab actif (`terminate-instance-in-auto-scaling-group` sans réduire la capacité) | Détruire l'infra en fin de session ; vérifier les pages après chaque Start Lab |
| `AccessDenied` sur `StartInstanceRefresh` | Action interdite par une SCP du lab, appelée par le bloc `instance_refresh` du module `v2.0.0` | Module `v2.1.0` : ASG recréé à chaque version du Launch Template (voir ARCHITECTURE.md) | — |
| `apply-prod` en échec : `Error releasing the state lock`, `errored.tfstate` | Session expirée **pendant** l'apply : écriture finale du state et libération du verrou refusées. Le state intermédiaire, déjà enregistré par Terraform, contenait le nouvel ASG et l'ancien en objet *deposed* | Vérification qu'aucun run ne tournait, `terraform force-unlock <ID>`, puis relance de `apply-prod` par la CI. Le plan vérifié avant la relance ne contenait que la suppression de l'ASG *deposed* | Au moins 30 minutes de session restantes avant un merge |
