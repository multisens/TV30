#!/bin/bash
# Temporary test: simulates a fresh machine (no tv3ws/.env) and brings the
# stack up with a single command. It brings the stack down and up from
# scratch; at the end (trap EXIT) it restores tv3ws/.env and recreates tv3ws.
# If the restore fails, the path of the backup (mktemp) is printed.
set -u
cd "$(dirname "$0")/.." || exit 1

BAK=$(mktemp -d "${TMPDIR:-/tmp}/tv30-virgin-up.XXXXXX") || exit 1
HAD_ENV=0

restore() {
  set +e
  local ok=1
  if [ "$HAD_ENV" = 1 ]; then
    if cp -p "$BAK/tv3ws.env" tv3ws/.env; then
      echo "[test] tv3ws/.env restaurado"
    else
      ok=0
      echo "[test] ERRO restaurando tv3ws/.env: o original esta em $BAK/tv3ws.env"
    fi
  fi
  if [ "$ok" = 1 ]; then
    if [ "$HAD_ENV" = 1 ] && [ "$(docker inspect -f '{{.State.Running}}' tv3ws 2>/dev/null)" = true ]; then
      if docker compose up -d --force-recreate --no-deps tv3ws >/dev/null 2>&1; then
        echo "[test] tv3ws recriado com o .env original"
      else
        echo "[test] ATENCAO: recrie o tv3ws (docker compose up -d --force-recreate tv3ws)"
      fi
    fi
    rm -rf "$BAK"
  fi
  echo "[test] fim"
}
trap restore EXIT
trap 'exit 130' INT TERM

if [ -f tv3ws/.env ]; then
  cp -p tv3ws/.env "$BAK/tv3ws.env" || exit 1
  rm -f tv3ws/.env || exit 1
  HAD_ENV=1
  echo "[test] tv3ws/.env afastado (copia em $BAK)"
fi

docker compose down --remove-orphans >/dev/null 2>&1
echo "[test] stack derrubado; subindo do zero..."
docker compose up -d 2>&1 | tail -5

sleep 12
echo "== edgegateway boot =="
docker logs edgegateway 2>&1 | head -4
echo "== tv3ws boot =="
docker logs tv3ws 2>&1 | head -6
echo "== containers =="
docker ps -a --format '{{.Names}}\t{{.Status}}' | sort
