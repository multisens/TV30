#!/bin/bash
# Smoke test of the broker (plugin without ACL, schema validation) and of
# routes of the AoP.
set -u
cd "$(dirname "$0")/.." || exit 1

docker compose up -d >/dev/null 2>&1
sleep 8

echo "== log do broker (plugin carregado, sem espera de Redis) =="
docker logs mqtt-broker 2>&1 | grep -iE "plugin loaded|Waiting for Redis" | tail -2

echo "== validacao de schema: payload INVALIDO deve ser rejeitado =="
docker exec mqtt-broker mosquitto_pub -t 'tv30/smoke/exemplo/pong' -m '{"x":1}' 2>&1
sleep 1
docker logs mqtt-broker 2>&1 | grep -i "Validation FAILED" | tail -1

echo "== topico SEM esquema deve ser rejeitado (SCHEMA_ENFORCE=enforce) =="
docker exec mqtt-broker mosquitto_pub -t 'tv30/smoke/sem-esquema' -m '{"x":1}' 2>&1
sleep 1
docker logs mqtt-broker 2>&1 | grep -E "Topic without a schema" | tail -1

echo "== payload VALIDO deve passar =="
docker exec mqtt-broker mosquitto_pub -t 'tv30/smoke/exemplo/ping' -m 'ping' && echo "publicado OK"

echo "== AoP: GET / e /profile-manager/new =="
docker run --rm --network ginga_net alpine:3 sh -c '
  for path in / /profile-manager/new; do
    code=$(wget -q -S -O /dev/null "http://aop-shell:8080$path" 2>&1 \
      | awk "/^  HTTP\\//{c=\$2} END{print c}")
    echo "GET $path -> $code"
  done'

echo "== containers =="
docker ps --format '{{.Names}}\t{{.Status}}' | sort | head -14
