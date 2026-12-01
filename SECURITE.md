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

## 5. Résultats du scan

Commande : `checkov -d . --download-external-modules true` en local, ou le job `checkov` du workflow `terraform-pr.yml`, lancé à chaque pull request (`soft_fail` : les résultats sont lus dans le run, sans bloquer la PR).

### Premier scan (PR #1, 1er décembre 2026)

Résultat : une seule règle en échec, `CKV_TF_1` (« Ensure Terraform module sources use a commit hash »), sur 4 emplacements : `envs/dev/main.tf`, `envs/prod/main.tf` (module de l'équipe) et `envs/dev/network.tf`, `envs/prod/network.tf` (module VPC du registre).

Constat associé : ce premier scan **n'analysait pas le code du module**. Depuis qu'il est appelé par tag depuis son dépôt, checkov ne le télécharge pas par défaut. Corrigé en activant `download_external_modules` dans le job.

| Règle | Emplacement | Traitement |
|---|---|---|
| Source de module par hash de commit (CKV_TF_1) | Appel du module de l'équipe | Documenté (`#checkov:skip`) : le cahier des charges impose un appel par tag `ref=vX.Y.Z`. Risque : un tag Git peut être déplacé. Maîtrise : dépôt du module contrôlé par l'équipe, règle « un tag publié n'est jamais modifié » (CONTRIBUTING.md). |
| Source de module par hash de commit (CKV_TF_1) | Module VPC du registre | Documenté (`#checkov:skip`) : un module du registre est référencé par version, pas par hash ; contrainte `~> 6.0`. |

### Contrôles attendus sur le module (à confirmer par le scan avec `download_external_modules`)

| Règle | Ressource | Traitement |
|---|---|---|
| IMDSv2 (CKV_AWS_79) | Launch Template | Corrigé : `http_tokens = "required"` |
| En-têtes HTTP invalides (CKV_AWS_131) | ALB | Corrigé : `drop_invalid_header_fields = true` |
| Description des règles de SG (CKV_AWS_23) | SG | Corrigé : chaque règle a une description |
| Logs d'accès ALB (CKV_AWS_91) | ALB | Documenté : pas de bucket de logs dans le périmètre |
| Protection contre la suppression (CKV_AWS_150) | ALB | Documenté : l'infra est détruite à chaque fin de session |
| HTTPS (CKV_AWS_2, CKV_AWS_103, CKV2_AWS_20) | Listener | Documenté : ni domaine ni certificat dans le lab (extension HTTPS possible) |
| WAF (CKV2_AWS_28) | ALB | Documenté : hors périmètre |
| Ingress 0.0.0.0/0 (CKV_AWS_260) | SG alb | Documenté : ALB public par conception, port 80 seulement |
| Clé KMS client (CKV_AWS_337) | Paramètre SSM | Documenté : clé gérée AWS ; clé client non prévue dans le lab |

_Ce tableau reprend les `#checkov:skip` et corrections présents dans le code du module ; il est à confirmer ou corriger avec la sortie du scan suivant._

Avertissement GitHub relevé au même run : `actions/checkout@v4` s'exécute sur Node.js 20, déprécié. Corrigé : passage à `actions/checkout@v5`.
