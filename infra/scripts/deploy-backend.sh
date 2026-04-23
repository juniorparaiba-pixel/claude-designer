#!/usr/bin/env bash
# Deploy idempotente do backend. Executado na VPS via SSH pelo pipeline.
# Uso: deploy-backend.sh <release-id>
set -euo pipefail

REL="${1:?release id obrigatório (ex.: git sha)}"
BASE=/opt/agenda/backend
RELDIR="$BASE/releases/$REL"

if [[ ! -f "$RELDIR/agenda-backend.jar" ]]; then
  echo "JAR não encontrado em $RELDIR" >&2
  exit 1
fi

echo ">> Trocando symlink para release $REL"
ln -sfn "$RELDIR" "$BASE/current"

echo ">> Reiniciando agenda-backend"
sudo systemctl restart agenda-backend

echo ">> Aguardando readiness"
for i in {1..30}; do
  if curl -fsS http://127.0.0.1:8080/actuator/health/readiness > /dev/null; then
    echo ">> Readiness OK"
    exit 0
  fi
  sleep 2
done

echo ">> Readiness falhou — executando rollback"
/opt/agenda/scripts/rollback.sh
exit 1
