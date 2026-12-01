# Fiche de cadrage (séance 8)

**Équipe** : [à compléter] **Classe** : [à compléter]

| Membre | Rôle (référent Git, référent AWS, autre) | Compte GitHub |
|---|---|---|
| [à compléter] | Référent Git : propriétaire des dépôts, réglages GitHub (protection de `main`, environnement `prod`) | `FrampoD` |
| [à compléter] | Référent AWS : Learner Lab de l'équipe (bucket de state, infrastructure, identifiants de la CI) | `dmarta` |
| Tristan | Autre : module de l'équipe, workflows CI, sécurité et documentation | `Oobvious` |

**Learner Lab de l'équipe (référent AWS)** : celui de `dmarta` (trigramme `dma`, bucket `novasphere-tfstate-dma`) **Suppléant** : [à compléter]

**Dépôts publics** : projet `FrampoD/project-terraform`, module `FrampoD/terraform-aws-ec2-server` (tag `v2.1.1`). Collaborateurs : les membres et l'intervenant, personne d'autre.

## Contexte

NovaSphere, le contexte du cours, conservé (le cahier des charges l'autorise). Un site web qui doit rester disponible et être déployé en continu, sans aucun secret en clair. Les instances servent une page web statique (nginx) qui indique l'environnement, la version du module et si le secret applicatif a été chargé, sans jamais l'afficher. Environnements : `dev` (validation) et `prod` (protégé par une approbation).

## Extension choisie (une seule)

Aucune. L'équipe donne la priorité au socle : la chaîne complète (PR, plan, merge, déploiement par la CI, secret lu par l'instance) doit être fiable avant tout ajout.

Ce qu'elle exige en plus du socle (ressources, coût horaire, temps estimé) : sans objet.

## Ce que l'équipe écarte, et pourquoi

- NAT Gateway et subnets privés : coût horaire dans le lab.
- Workspaces : interdits, et moins lisibles que des répertoires séparés.
- OIDC : impossible dans le lab, documenté seulement.

## Validation

Validée par l'intervenant le [à compléter] : [ ] telle quelle [ ] réduite à : [à compléter]
