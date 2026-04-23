#!/usr/bin/env bash
# Reverte o symlink 'current' para a release imediatamente anterior e reinicia o serviço.
set -euo pipefail

BASE=/opt/agenda/backend
CURRENT_TARGET="$(readlink -f "$BASE/current" || true)"

if [[ -z "$CURRENT_TARGET" ]]; then
  echo "Nenhuma release ativa — nada a reverter." >&2
  exit 1
fi

PREV=$(ls -1dt "$BASE/releases/"*/ 2>/dev/null \
        | grep -v "^${CURRENT_TARGET%/}/\?$" \
        | head -n 1 || true)

if [[ -z "$PREV" ]]; then
  echo "Sem release anterior disponível." >&2
  exit 2
fi

echo ">> Revertendo para $PREV"
ln -sfn "${PREV%/}" "$BASE/current"
sudo systemctl restart agenda-backend
echo ">> Rollback concluído"
