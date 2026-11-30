#!/bin/bash
# Amorcage : installe et demarre nginx, lit le secret de SON environnement.
# Rendu par templatefile : project, environment, region et secret_path sont des noms, pas des secrets.
set -euo pipefail

apt-get update -y
apt-get install -y nginx awscli

# Le secret est lu grace au profil IAM de l'instance ; il n'est jamais affiche ni journalise.
umask 027
mkdir -p /etc/${project}
if aws ssm get-parameter --region ${region} --name "${secret_path}" \
  --with-decryption --query Parameter.Value --output text > /etc/${project}/app.conf; then
  SECRET_LOADED=oui
else
  SECRET_LOADED=non
fi

umask 022
cat > /var/www/html/index.html <<EOF
<h1>NovaSphere - ${environment}</h1>
<p>Environnement : ${environment}</p>
<p>Instance : $(hostname)</p>
<p>Secret charge : $SECRET_LOADED</p>
EOF

systemctl enable --now nginx
