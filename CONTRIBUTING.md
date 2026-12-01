# Règles d'équipe

- Une branche par changement, nommée `feat/…` ou `fix/…`, dans **ce dépôt** (jamais de fork : un fork ne reçoit pas les secrets de la CI).
- Chaque membre commite depuis son poste, sous son propre nom.
- Pull request obligatoire. Elle est relue et approuvée par **un autre membre**, qui lit **intégralement** le plan posté par la CI avant de valider.
- Avant de pousser : `terraform fmt -recursive` et `terraform validate` en local. Aucun identifiant AWS n'est nécessaire pour ça.
- Les `apply` passent par la CI. En local, uniquement pour un diagnostic, sur le poste du référent AWS ou en sa présence.
- Ne jamais commiter : `*.tfstate*`, `*.tfvars` (seul `*.tfvars.example` l'est), `*.pem`, `.env`, `.terraform/`.
- Le module d'équipe évolue par un **nouveau tag** `vX.Y.Z`, jamais en modifiant un tag existant. Une PR monte la version dans `envs/dev` et `envs/prod` ensemble : la CI applique dev d'abord, puis prod seulement après l'approbation d'un autre membre (environnement `prod` protégé).
- Avant un merge, vérifier qu'il reste au moins 30 minutes de session dans le lab.
- `terraform force-unlock` seulement après avoir vérifié que personne n'a d'opération en cours.
- À chaque Start Lab, le référent lance `scripts/ci-secrets.sh`.
- En fin de session : `terraform destroy` sur prod puis dev. Rien ne tourne entre deux sessions.
- Lecture S1 : la documentation du backend S3 indique que `dynamodb_table` est déprécié au profit de `use_lockfile`.
