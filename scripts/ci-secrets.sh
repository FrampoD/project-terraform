#!/usr/bin/env bash
# A lancer par le referent AWS apres chaque "Start Lab" (les identifiants expirent apres 4 h).
# Prerequis : coller le bloc "AWS CLI" de AWS Details du Learner Lab dans ~/.aws/credentials
# (profil [default]), et etre connecte a GitHub CLI (gh auth login).
# Les valeurs passent par stdin : elles n'apparaissent ni a l'ecran, ni dans l'historique du shell.
set -euo pipefail

REPO="${1:-FrampoD/project-terraform}"
PROFILE="${AWS_PROFILE:-default}"

for key in aws_access_key_id aws_secret_access_key aws_session_token; do
  value="$(aws configure get "$key" --profile "$PROFILE")"
  if [ -z "$value" ]; then
    echo "Valeur $key absente du profil $PROFILE" >&2
    exit 1
  fi
  name="$(echo "$key" | tr '[:lower:]' '[:upper:]')"
  printf '%s' "$value" | gh secret set "$name" --repo "$REPO"
  echo "Secret $name mis a jour."
done

# Verification : les identifiants sont valides.
aws sts get-caller-identity --profile "$PROFILE" --query Account --output text > /dev/null
echo "Identifiants valides. Relancer le dernier workflow si besoin."
