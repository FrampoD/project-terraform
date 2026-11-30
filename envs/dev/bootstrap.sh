#!/bin/bash
# Amorcage : installe et demarre nginx, lit le secret de l'environnement.
set -euo pipefail

apt-get update -y
apt-get install -y nginx awscli

# Le secret est lu grace au profil IAM de l'instance ; il n'est jamais affiche.
umask 027
mkdir -p /etc/novasphere
if aws ssm get-parameter --region us-east-1 --name "/novasphere/dev/db_password" \
  --with-decryption --query Parameter.Value --output text > /etc/novasphere/app.conf; then
  SECRET_LOADED=oui
else
  SECRET_LOADED=non
fi

umask 022
cat > /var/www/html/index.html <<HTML
<h1>NovaSphere - dev</h1>
<p>Instance : $(hostname)</p>
<p>Secret charge : $SECRET_LOADED</p>
HTML

systemctl enable --now nginx
