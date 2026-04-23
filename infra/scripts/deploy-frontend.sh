#!/usr/bin/env bash
# Deploy do frontend (estáticos). Executado na VPS via SSH pelo pipeline.
# Uso: deploy-frontend.sh <caminho-do-artefato-tar.gz>
set -euo pipefail

ARTIFACT="${1:?artefato tar.gz obrigatório}"
TARGET=/var/www/agenda-frontend
BACKUP="/var/www/agenda-frontend.prev"

test -f "$ARTIFACT" || { echo "Artefato $ARTIFACT não encontrado"; exit 1; }

echo ">> Backup da versão atual"
if [[ -d "$TARGET" ]]; then
  sudo rm -rf "$BACKUP"
  sudo mv "$TARGET" "$BACKUP"
fi

echo ">> Extraindo nova versão"
sudo mkdir -p "$TARGET"
sudo tar -xzf "$ARTIFACT" -C "$TARGET"
sudo chown -R www-data:www-data "$TARGET"

echo ">> Reload Nginx (sem downtime)"
sudo nginx -t
sudo systemctl reload nginx

echo ">> Frontend atualizado"
