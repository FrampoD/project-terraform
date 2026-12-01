# Reste à faire (séance 9)

_La fiche signée en fin de séance 9 n'a pas été recopiée. Ce tableau donne l'état au 1er décembre 2026. Les responsables sont déduits de l'historique Git et des pull requests ; l'équipe les corrige si besoin._

| Item | Responsable | État |
|---|---|---|
| Publier le module dans `terraform-aws-ec2-server` et poser le tag `v2.0.0` | Tristan | Fait |
| Configurer les secrets AWS du dépôt (identifiants du lab de `dmarta`) et `DB_PASSWORD_*` | Tristan pour les secrets AWS ; `DB_PASSWORD_*` : [à confirmer] | Fait |
| Configurer la variable `OWNER`, les environnements, la protection de `main` et les relecteurs de `prod` | `FrampoD` [à confirmer] | Fait (dépôt passé en public pour activer les relecteurs obligatoires) |
| Premier plan en PR, merge, apply dev puis prod par la CI | Tristan (PR #1) | Fait |
| Lancer checkov, mettre à jour SECURITE.md | Tristan | Fait (trois scans, section 5) |
| Module `v2.1.0` : ASG recréé à chaque version du Launch Template (instance refresh refusé par le lab) | Tristan | Fait |
| Module `v2.1.1`, montée de version dans dev et prod (PR #6 et #7) | Tristan, `FrampoD` (relecture et merge) | Fait |
| Réparer prod après l'apply interrompu (verrou, ASG *deposed*), documenter les incidents | Tristan | Fait (SECURITE.md, section 6) |
| Répéter la démonstration (PR, plan, merge, CI, ALB, secret) | Équipe | À faire |
| Poser le tag `rendu-final` avant la date de gel | [à compléter] | À faire |
