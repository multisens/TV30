#!/bin/bash
# Test of the development scenario: starts the MINIMUM of containers and
# runs REAL modules (tv3ws, aop-shell or the example component of the
# template) outside Docker, with `npm ci && npm run dev`, checking the
# communication between the host and the Docker network in four
# combinations:
#
#   1  tv3ws on the host | containers: redis, mqtt-broker, edgegateway (windows
#      variant: backends on host.docker.internal:44654/44655), aop-shell,
#      aop-cc, bcast-sim
#   2  aop-shell on the host | containers: redis, mqtt-broker, edgegateway
#      (linux variant), tv3ws, aop-cc, bcast-sim
#   3  tv3ws and aop-shell on the host AT THE SAME TIME | containers: redis,
#      mqtt-broker, edgegateway (windows variant), aop-cc, bcast-sim
#   4  a new component on the host (the example of templates/componente) |
#      containers: redis and mqtt-broker; the edge is STOPPED during the
#      scenario
#
# aop-cc and bcast-sim run only in containers: the compose fixes the address
# by which the other containers reach them.
#
# Every scenario checks host->Redis and host->MQTT from the environment of
# the module, its connection logs and the specific path of the scenario, with
# a negative proof after killing the host process. At the end, the default
# stack comes back (the .env configuration) if it was up before, or goes
# down (docker compose down). The edge always runs on the bridge; the SSDP
# announcement (./tv30 up) is not part of this test.
#
# "Host" = a process on the host network. Two ways (DEVHOST_MODE):
#   node    node/npm of the PATH, on a temporary copy of the module (without
#           node_modules/.env; public/ goes in as a link)
#   docker  docker run --network host <node image> with the module mounted
#           read-only on /src and copied to /app: a network identical to the
#           host one, for machines without node (e.g. WSL without node)
#   auto    node if there is a Linux node in the PATH, otherwise docker
#           (default)
#
# Ports on the host: 44654/44655 and 45000-45199 (tv3ws, scenarios 1 and 3),
# 8080 (aop-shell, 2 and 3) and 8090 (component, 4); 8080 and 45000-45199 are
# those of the container of the module, which the scenario stops first. The
# script checks that 44654, 8080 and 8090 are free before starting the
# process.
#
# Usage: ./scripts/test-dev-host.sh [--scenario N[,N...]] [--build] [-h]
#   --scenario 1, 2, 3 and/or 4 (default: all, in order)
#   --build    passes --build to docker compose up (e.g. an edge with a new
#              plugin)
#
# Optional variables:
#   DEVHOST_MODE     auto | node | docker            (default auto)
#   DEVHOST_IMAGE    node image of the docker mode   (default node:23-alpine,
#                    the same base as aop-shell/Dockerfile and tv3ws/Dockerfile)
#   DEVHOST_TIMEOUT  seconds for the module to answer (default 300; includes
#                    npm ci in docker mode)
#   JWT_SECRET, JWT_ISSUER, SERVER_URL: shell > root .env > compose default.
#                    JWT_SECRET applies to the edge and to the tv3ws on the
#                    host. The MQTT over WebSocket port of the aop-shell on the
#                    host comes from Docker (mqtt_ws_port).
#   npm proxy and registry (HTTP_PROXY, HTTPS_PROXY, NO_PROXY,
#   NPM_CONFIG_REGISTRY, NPM_CONFIG_STRICT_SSL) are passed to the container.
#
# Native Linux and WSL2 with Docker Engine in WSL itself. Native Windows (Git
# Bash or PowerShell with Docker in WSL) is NOT covered: host-gateway points
# to the WSL VM, not to Windows. See docs/dev-local.md.
set -u
# Associative arrays (declare -A) need bash 4; /bin/bash of macOS is 3.2.
if [ "${BASH_VERSINFO[0]}" -lt 4 ]; then
  echo "test-dev-host.sh precisa do bash 4 ou mais novo (este e o $BASH_VERSION)." >&2
  echo "No macOS: brew install bash e rode /opt/homebrew/bin/bash scripts/test-dev-host.sh" >&2
  exit 2
fi
cd "$(dirname "$0")/.." || exit 2
ROOT=$(pwd)

usage() {
  sed -n '2,/^set -u/p' "$0" | sed -e '$d' -e 's/^# \{0,1\}//'
}

SCENARIOS="1 2 3 4"
BUILD=""
while [ $# -gt 0 ]; do
  case "$1" in
    --scenario)
      if [ $# -lt 2 ]; then
        echo "--scenario precisa de um valor"
        exit 2
      fi
      SCENARIOS=$2
      shift 2
      ;;
    --scenario=*)
      SCENARIOS=${1#*=}
      shift
      ;;
    --build)
      BUILD="--build"
      shift
      ;;
    -h|--help)
      usage
      exit 0
      ;;
    *)
      echo "opcao desconhecida: $1 (veja --help)"
      exit 2
      ;;
  esac
done
SCENARIOS=${SCENARIOS//,/ }
for n in $SCENARIOS; do
  case "$n" in
    1|2|3|4) ;;
    *)
      echo "cenario invalido: $n (use 1, 2, 3 ou 4)"
      exit 2
      ;;
  esac
done

case "$(uname -s)" in
  MINGW*|MSYS*|CYGWIN*)
    echo "Windows nativo nao e coberto por este teste: rode no WSL2 ou em Linux."
    echo "(com o Docker no WSL, host.docker.internal aponta para a VM do WSL, nao"
    echo " para o Windows — ver docs/dev-local.md)"
    exit 2
    ;;
esac

require_cmd() {
  if ! command -v "$1" >/dev/null 2>&1; then
    echo "falta '$1' no PATH"
    exit 2
  fi
}
require_cmd docker
require_cmd curl
if ! docker compose version >/dev/null 2>&1; then
  echo "falta o Docker Compose v2 (docker compose)"
  exit 2
fi

# ------------------------------------------------------------------ config ---

# Value of a variable in the root .env (without quotes); empty if absent.
dotenv_get() {
  [ -f .env ] || return 0
  sed -n "s/^[[:space:]]*$1=//p" .env | tail -n 1 | tr -d '\r' \
    | sed -e 's/^"\(.*\)"$/\1/' -e "s/^'\(.*\)'$/\1/"
}
# Precedence: shell > root .env > default (the same as docker compose).
cfg() {
  local v="${!1:-}"
  [ -n "$v" ] || v=$(dotenv_get "$1")
  [ -n "$v" ] || v=$2
  printf '%s' "$v"
}

# Exported, so that the compose (edge and tv3ws in a container) and the
# tv3ws on the host read the same value.
JWT_SECRET=$(cfg JWT_SECRET tv30-dev-secret-nao-usar-em-producao)
export JWT_SECRET
JWT_ISSUER=$(cfg JWT_ISSUER GenericIssuer)
export JWT_ISSUER
# Host port where Docker published the 9001 of mqtt-broker; empty if the
# broker is not up.
mqtt_ws_port() {
  docker port mqtt-broker 9001/tcp 2>/dev/null | head -1 | sed 's/.*://'
}
SERVER_URL_CFG=$(cfg SERVER_URL localhost)

TIMEOUT=${DEVHOST_TIMEOUT:-300}
IMAGE=${DEVHOST_IMAGE:-node:23-alpine}
MODE=${DEVHOST_MODE:-auto}
if [ "$MODE" = auto ]; then
  # A Windows node.exe/npm visible in the WSL PATH (/mnt/...) would run on the
  # Windows network, not the Docker one: in that case the docker mode is used.
  n=$(command -v node 2>/dev/null || true)
  m=$(command -v npm 2>/dev/null || true)
  if [ -n "$n" ] && [ -n "$m" ] && [ "${n#/mnt/}" = "$n" ] && [ "${m#/mnt/}" = "$m" ]; then
    MODE=node
  else
    MODE=docker
  fi
fi
case "$MODE" in
  node)
    require_cmd node
    require_cmd npm
    require_cmd pgrep
    ;;
  docker) ;;
  *)
    echo "DEVHOST_MODE invalido: $MODE (auto, node ou docker)"
    exit 2
    ;;
esac

LOGDIR=$(mktemp -d "${TMPDIR:-/tmp}/tv30-devhost-logs.XXXXXX")

# Every compose call enables both profiles: tv3ws, aop-shell, aop-cc and
# bcast-sim have the "linux" profile and mqtt-broker "mqtt". The edge of
# the test starts in warn mode (DEVHOST_AUTH_ENFORCE changes it): in enforce,
# the test token (a sub not in clients:authorized) would get 107 before
# reaching the module on the host. The restore (compose_env) goes back to the
# mode of the .env.
compose() {
  COMPOSE_FILE=docker-compose.yml AUTH_ENFORCE=${DEVHOST_AUTH_ENFORCE:-warn} \
    docker compose --profile mqtt --profile linux "$@"
}
# Restore: the configuration of the .env (COMPOSE_FILE included).
compose_env() {
  docker compose --profile mqtt --profile linux "$@"
}

# Basic infrastructure.
INFRA="redis mqtt-broker edgegateway"
# The transport layer: the broadcaster side and the Common Core that acquires
# it and serves the applications.
TRANSPORT="aop-cc bcast-sim"

# Leftovers of an interrupted run: the tv30-devhost-<module> container (host
# network) would hold the port of the module, and the scenarios would fail
# with "port in use". The name belongs to this script only; removed before
# starting.
LEFTOVERS=$(docker ps -aq --filter name='^tv30-devhost-' 2>/dev/null | tr '\n' ' ')
if [ -n "${LEFTOVERS// /}" ]; then
  echo "removendo restos de uma execucao interrompida: $(docker ps -a --filter name='^tv30-devhost-' --format '{{.Names}}' | tr '\n' ' ')"
  docker rm -f $LEFTOVERS >/dev/null 2>&1
fi

# Services of the stack running before the test (they define the restore).
BEFORE=$(docker ps --filter label=com.docker.compose.project=tv30 \
          --format '{{.Label "com.docker.compose.service"}}' 2>/dev/null | sort -u | tr '\n' ' ')

# ------------------------------------------------------------------ report ---

SCN="-"
PASS=0
FAIL=0
SUMMARY=()
ok() {
  PASS=$((PASS + 1))
  SUMMARY+=("PASS  [cenario $SCN] $1")
  echo "  PASS  $1"
}
fail() {
  FAIL=$((FAIL + 1))
  SUMMARY+=("FAIL  [cenario $SCN] $1")
  echo "  FAIL  $1"
}
info() {
  echo "  info  $1"
}
title() {
  echo
  echo "=================================================================="
  echo "$1"
  echo "=================================================================="
}

# Response body plus a final HTTP_STATUS=<code> line (patterns may match
# either).
response() {
  curl -s -m 5 -w '\nHTTP_STATUS=%{http_code}' "$@" 2>/dev/null
}
excerpt() {
  printf '%s' "$1" | tr '\n' ' ' | cut -c1-200
}

# check_http <description> <url> <pattern> <attempts> [curl args...]
check_http() {
  local desc=$1 url=$2 pattern=$3 n=$4 i=0 r=""
  shift 4
  while [ "$i" -lt "$n" ]; do
    r=$(response "$@" "$url")
    if printf '%s' "$r" | grep -q -e "$pattern"; then
      ok "$desc"
      return 0
    fi
    i=$((i + 1))
    sleep 2
  done
  fail "$desc — resposta: $(excerpt "$r")"
  return 1
}

# check_http_gone <description> <url> <pattern> <attempts> [curl args...]:
# passes when the pattern STOPS appearing (proof that the response came from
# the host process).
check_http_gone() {
  local desc=$1 url=$2 pattern=$3 n=$4 i=0 r=""
  shift 4
  while [ "$i" -lt "$n" ]; do
    r=$(response "$@" "$url")
    if ! printf '%s' "$r" | grep -q -e "$pattern"; then
      ok "$desc"
      return 0
    fi
    i=$((i + 1))
    sleep 2
  done
  fail "$desc — ainda responde: $(excerpt "$r")"
  return 1
}

port_free() {
  ! (exec 3<>"/dev/tcp/127.0.0.1/$1") 2>/dev/null
}

container_running() {
  [ "$(docker inspect -f '{{.State.Running}}' "$1" 2>/dev/null)" = true ]
}

# State and log tail of a container, when a check that depends on it fails
# (the container may be recreated later and take its log along).
diag_container() {
  info "$1: $(docker inspect -f 'status={{.State.Status}} reinicios={{.RestartCount}} inicio={{.State.StartedAt}}' "$1" 2>&1)"
  docker logs --tail 15 "$1" 2>&1 | sed 's/^/    | /'
}

# bring_up <EDGE_VARIANT> <services...> (extra variables: a VAR=value
# prefix on the call)
bring_up() {
  local variant=$1
  shift
  echo "  ...   docker compose up -d $* (EDGE_VARIANT=$variant)"
  if ! EDGE_VARIANT=$variant compose up -d $BUILD "$@" >>"$LOGDIR/compose.log" 2>&1; then
    fail "docker compose up -d $* (ver $LOGDIR/compose.log)"
    tail -n 15 "$LOGDIR/compose.log" | sed 's/^/    | /'
    return 1
  fi
}

# stop_service <service> [reason]: the module on the host cannot coexist
# with the container (same port and same fixed MQTT clientId: tv3ws-client,
# aop-core); the reason changes only the message (e.g. the edge in
# scenario 4).
stop_service() {
  compose stop "$1" >>"$LOGDIR/compose.log" 2>&1 || true
  if container_running "$1"; then
    fail "container $1 continua rodando"
    return 1
  fi
  ok "container $1 parado (${2:-o modulo roda so no host})"
}

# ------------------------------------------------------------ host process ---

# HOST_* describe the CURRENT module, the one host_alive, host_logs, host_node
# and host_stop act on. More than one module may be on the host at the same
# time (scenario 3): the REG_* registry keeps the state of each, host_use
# makes another one current and host_stop_all stops all of them.
HOST_MOD=""
HOST_PID=""
HOST_DIR=""
HOST_CTR=""
HOST_LOG=""
declare -A REG_PID=() REG_DIR=() REG_CTR=() REG_LOG=()
# Modules up on the host, in the order they started.
HOST_LIST=""

# Folder of the module, relative to the root (the component of scenario 4 is
# the example of the template; the other modules have a folder of their own
# name).
module_dir() {
  case "$1" in
    componente) printf 'templates/componente' ;;
    *) printf '%s' "$1" ;;
  esac
}

# Saves the state of the current module in the registry.
host_register() {
  REG_PID[$HOST_MOD]=$HOST_PID
  REG_DIR[$HOST_MOD]=$HOST_DIR
  REG_CTR[$HOST_MOD]=$HOST_CTR
  REG_LOG[$HOST_MOD]=$HOST_LOG
  case " $HOST_LIST " in
    *" $HOST_MOD "*) ;;
    *) HOST_LIST="${HOST_LIST:+$HOST_LIST }$HOST_MOD" ;;
  esac
}

# host_use <module>: makes current a module that is on the host.
host_use() {
  case " $HOST_LIST " in
    *" $1 "*) ;;
    *)
      fail "$1 nao esta rodando no host"
      return 1
      ;;
  esac
  HOST_MOD=$1
  HOST_PID=${REG_PID[$1]}
  HOST_DIR=${REG_DIR[$1]}
  HOST_CTR=${REG_CTR[$1]}
  HOST_LOG=${REG_LOG[$1]}
}

# copy_module <source> <target>
copy_module() {
  local f name
  for f in "$1"/* "$1"/.[!.]* "$1"/..?*; do
    [ -e "$f" ] || continue
    name=${f##*/}
    case "$name" in
      node_modules|.env|.git|public) continue ;;
    esac
    cp -R "$f" "$2/"
  done
  if [ -d "$1/public" ]; then
    ln -s "$1/public" "$2/public"
  fi
  return 0
}

# The same copy, inside the container of the docker mode (alpine sh).
COPY_SH='mkdir -p /app && cd /src && for f in * .[!.]* ..?*; do [ -e "$f" ] || continue; case "$f" in node_modules|.env|.git|public) ;; *) cp -R "$f" /app/ ;; esac; done; if [ -d /src/public ]; then ln -s /src/public /app/public; fi'

# host_start <module> VAR=value...: the new module becomes the current one.
host_start() {
  local mod=$1 kv src
  shift
  src=$(module_dir "$mod")
  case " $HOST_LIST " in
    *" $mod "*)
      fail "$mod ja esta rodando no host"
      return 1
      ;;
  esac
  HOST_MOD=$mod
  HOST_PID=""
  HOST_DIR=""
  HOST_CTR=""
  HOST_LOG="$LOGDIR/cenario$SCN-$mod.log"
  echo "  ...   $mod ($src) no host (modo $MODE): $(printf '%s ' "$@" | sed -E 's/(JWT_SECRET=)[^ ]*/\1***/')npm run dev"
  if [ "$MODE" = node ]; then
    HOST_DIR=$(mktemp -d "${TMPDIR:-/tmp}/tv30-devhost-$mod.XXXXXX")
    # Registered already here: host_stop_all removes the copy if npm ci fails.
    host_register
    copy_module "$ROOT/$src" "$HOST_DIR"
    echo "  ...   npm ci em $HOST_DIR"
    if ! ( cd "$HOST_DIR" && npm ci --include=dev --no-audit --no-fund ) >"$HOST_LOG" 2>&1; then
      fail "npm ci ($mod) — ver $HOST_LOG"
      tail -n 20 "$HOST_LOG" | sed 's/^/    | /'
      return 1
    fi
    ( cd "$HOST_DIR" && exec env "$@" npm run dev ) >>"$HOST_LOG" 2>&1 &
    HOST_PID=$!
    host_register
  else
    HOST_CTR="tv30-devhost-$mod"
    host_register
    docker rm -f "$HOST_CTR" >/dev/null 2>&1
    local envs=()
    for kv in "$@"; do
      envs+=(-e "$kv")
    done
    for kv in HTTP_PROXY HTTPS_PROXY NO_PROXY http_proxy https_proxy no_proxy \
              NPM_CONFIG_REGISTRY NPM_CONFIG_STRICT_SSL npm_config_registry npm_config_strict_ssl; do
      if [ -n "${!kv:-}" ]; then
        envs+=(-e "$kv")
      fi
    done
    if ! docker run -d --init --name "$HOST_CTR" --network host \
           -v "$ROOT/$src:/src:ro" \
           -v tv30-devhost-npm:/root/.npm \
           "${envs[@]}" "$IMAGE" \
           sh -c "$COPY_SH; cd /app && npm ci --include=dev --no-audit --no-fund && exec npm run dev" \
           >>"$LOGDIR/compose.log" 2>&1; then
      fail "docker run do $mod (imagem $IMAGE) — ver $LOGDIR/compose.log"
      return 1
    fi
  fi
}

host_alive() {
  if [ "$MODE" = node ]; then
    [ -n "$HOST_PID" ] && kill -0 "$HOST_PID" 2>/dev/null
  else
    container_running "$HOST_CTR"
  fi
}

host_logs() {
  if [ "$MODE" = node ]; then
    cat "$HOST_LOG" 2>/dev/null
  else
    docker logs "$HOST_CTR" 2>&1
  fi
}

# Runs node -e <js> in the SAME network and file environment as the module
# on the host.
# host_node <js> VAR=value...
host_node() {
  local js=$1 kv
  shift
  if [ "$MODE" = node ]; then
    ( cd "$HOST_DIR" && env "$@" node -e "$js" )
  else
    local e=()
    for kv in "$@"; do
      e+=(-e "$kv")
    done
    docker exec ${e[@]+"${e[@]}"} -w /app "$HOST_CTR" node -e "$js"
  fi
}

# The process and its descendants.
process_tree() {
  local p=$1 c
  echo "$p"
  for c in $(pgrep -P "$p" 2>/dev/null); do
    process_tree "$c"
  done
}

host_stop() {
  [ -n "$HOST_MOD" ] || return 0
  if [ "$MODE" = node ]; then
    if [ -n "$HOST_PID" ]; then
      local pids i=0
      pids=$(process_tree "$HOST_PID")
      kill -TERM $pids 2>/dev/null
      while [ "$i" -lt 20 ] && kill -0 $pids 2>/dev/null; do
        sleep 0.5
        i=$((i + 1))
      done
      kill -KILL $pids 2>/dev/null
      wait "$HOST_PID" 2>/dev/null
    fi
    [ -n "$HOST_DIR" ] && rm -rf "$HOST_DIR"
  else
    docker logs "$HOST_CTR" >"$HOST_LOG" 2>&1
    docker stop -t 10 "$HOST_CTR" >/dev/null 2>&1
    docker rm -f "$HOST_CTR" >/dev/null 2>&1
  fi
  echo "  ...   $HOST_MOD do host encerrado (log: $HOST_LOG)"
  # Leaves the registry.
  local m rest=""
  for m in $HOST_LIST; do
    [ "$m" = "$HOST_MOD" ] || rest="${rest:+$rest }$m"
  done
  HOST_LIST=$rest
  unset "REG_PID[$HOST_MOD]" "REG_DIR[$HOST_MOD]" "REG_CTR[$HOST_MOD]" "REG_LOG[$HOST_MOD]"
  HOST_MOD=""
  HOST_PID=""
  HOST_DIR=""
  HOST_CTR=""
}

# Stops every module on the host, from the last one started to the first.
host_stop_all() {
  local m reversed=""
  for m in $HOST_LIST; do
    reversed="$m${reversed:+ $reversed}"
  done
  for m in $reversed; do
    host_use "$m" && host_stop
  done
  # A current module outside the registry (there should be none); no-op if
  # empty.
  host_stop
}

# Waits for the module on the host to answer; fails early if the process
# dies.
# wait_module <description> <url> <pattern>
wait_module() {
  local desc=$1 url=$2 pattern=$3 t0=$SECONDS r=""
  while [ $((SECONDS - t0)) -lt "$TIMEOUT" ]; do
    r=$(response "$url")
    if printf '%s' "$r" | grep -q -e "$pattern"; then
      ok "$desc ($((SECONDS - t0))s)"
      return 0
    fi
    if ! host_alive; then
      fail "$desc — o processo do host morreu"
      host_logs | tail -n 30 | sed 's/^/    | /'
      return 1
    fi
    sleep 3
  done
  fail "$desc — sem resposta em ${TIMEOUT}s"
  host_logs | tail -n 30 | sed 's/^/    | /'
  return 1
}

# check_log <description> <regex>: evidence from the module itself.
check_log() {
  local i=0
  while [ "$i" -lt 10 ]; do
    if host_logs | grep -qE -e "$2"; then
      ok "$1"
      return 0
    fi
    i=$((i + 1))
    sleep 1
  done
  fail "$1 — log sem /$2/"
  return 1
}

# host -> Redis: PING over a raw socket, from the environment of the module
# (no dependency).
JS_REDIS='const s=require("net").connect(6379,"127.0.0.1");
const t=setTimeout(()=>{console.log("timeout");process.exit(1)},4000);
s.on("connect",()=>s.write("PING\r\n"));
s.on("data",d=>{const r=d.toString().trim();console.log(r);clearTimeout(t);s.destroy();process.exit(r==="+PONG"?0:1)});
s.on("error",e=>{console.log(e.message);process.exit(1)});'

# host -> MQTT: subscribes and publishes on its own topic, under the schema
# of the template example (tv30/+/exemplo/ping), with the mqtt
# library of the module.
JS_MQTT='const mqtt=require("mqtt");const tp="tv30/devhost-"+process.pid+"-"+Date.now()+"/exemplo/ping";
const c=mqtt.connect("mqtt://127.0.0.1:1883",{connectTimeout:4000,reconnectPeriod:0});
const t=setTimeout(()=>{console.log("timeout");process.exit(1)},8000);
c.on("connect",()=>c.subscribe(tp,e=>{if(e){console.log(e.message);process.exit(1)}c.publish(tp,"ping")}));
c.on("message",(x,m)=>{if(m.toString()==="ping"){console.log("pub/sub ok em "+tp);clearTimeout(t);c.end(true,()=>process.exit(0))}});
c.on("error",e=>{console.log(e.message);process.exit(1)});'

# HS256 accessToken with the same claims tv3ws issues (manager.ts).
JS_TOKEN='const c=require("crypto");const b=o=>Buffer.from(JSON.stringify(o)).toString("base64url");
const n=Math.floor(Date.now()/1000);
const h=b({alg:"HS256",typ:"JWT"}),p=b({iat:n,nbf:n,exp:n+600,iss:process.env.ISS,sub:"tv30-devhost-teste",class:"standAlone"});
process.stdout.write(h+"."+p+"."+c.createHmac("sha256",process.env.SEC).update(h+"."+p).digest("base64url"));'

# Both checks run in the environment of the CURRENT module; the label says
# which one (useful when there is more than one on the host, scenario 3).
check_redis_host() {
  local r
  if r=$(host_node "$JS_REDIS" 2>&1); then
    ok "host ($HOST_MOD) -> Redis 127.0.0.1:6379 (PING: $r)"
  else
    fail "host ($HOST_MOD) -> Redis 127.0.0.1:6379 (PING: $(excerpt "$r"))"
  fi
}
# Requires the mqtt library of the module (tv3ws and aop-shell have it; the
# component does not).
check_mqtt_host() {
  local r
  if r=$(host_node "$JS_MQTT" 2>&1); then
    ok "host ($HOST_MOD) -> MQTT 127.0.0.1:1883 ($r)"
  else
    fail "host ($HOST_MOD) -> MQTT 127.0.0.1:1883 ($(excerpt "$r"))"
  fi
}
check_redis_mqtt() {
  check_redis_host
  check_mqtt_host
}

# GET /tv3/current-service through the edge, with the accessToken: the
# response must come from the Express of tv3ws (X-Powered-By). With a service
# in use, 200 with serviceContextId; without one (the case of scenario 1),
# 404 {"error":300} (C.6.3.1, Table C.8); either passes. It proves the path
# edge -> tv3ws on the host, NOT the shared JWT_SECRET: in warn the edge
# passes on even an invalid token. aop/currentService is not published to
# force the 200: the retained value would stay in the broker after the test.
# check_current_service_host <token>
check_current_service_host() {
  local desc="borda 44642 GET /tv3/current-service (Bearer assinado com o JWT_SECRET da borda) -> tv3ws no host"
  local i=0 h="" r=""
  while [ "$i" -lt 5 ]; do
    : >"$LOGDIR/current-service.body"
    h=$(curl -s -m 5 -D - -o "$LOGDIR/current-service.body" -H "Authorization: Bearer $1" \
          http://127.0.0.1:44642/tv3/current-service 2>/dev/null | tr -d '\r')
    r=$(cat "$LOGDIR/current-service.body" 2>/dev/null)
    if printf '%s' "$h" | grep -qi '^X-Powered-By: Express'; then
      if printf '%s' "$r" | grep -q '"serviceContextId"'; then
        ok "$desc: servico em uso, 200 com serviceContextId"
        return 0
      fi
      if printf '%s' "$r" | grep -q '^{"error":300,'; then
        ok "$desc: sem servico em uso, 404 {error:300} do tv3ws (C.6.3.1)"
        return 0
      fi
    fi
    i=$((i + 1))
    sleep 2
  done
  fail "$desc — resposta: $(excerpt "$r")"
  return 1
}

# Edge (44642) -> tv3ws on the host: /health and GET /tv3/current-service
# with an HS256 accessToken signed in the environment of the tv3ws on the
# host, with the same JWT_SECRET as the edge. The tv3ws on the host must be
# the current module.
check_edge_tv3ws_host() {
  check_http "borda 44642 /health -> tv3ws no host" \
    http://127.0.0.1:44642/health '"status":"ok"' 15
  local tk h
  tk=$(host_node "$JS_TOKEN" SEC="$JWT_SECRET" ISS="$JWT_ISSUER" 2>/dev/null)
  if [ -n "$tk" ]; then
    check_current_service_host "$tk"
    h=$(curl -s -m 5 -o /dev/null -D - -H "Authorization: Bearer $tk" \
          http://127.0.0.1:44642/tv3/current-service 2>/dev/null | tr -d '\r' | grep -i '^X-TV30-Auth-Warn:' || true)
    # The sub of the test token is not in clients:authorized: 107 even with
    # the right JWT_SECRET.
    info "X-TV30-Auth-Warn com token valido de cliente fora de clients:authorized (esperado 107): ${h:-ausente}"
  else
    fail "nao consegui gerar o accessToken de teste no ambiente do modulo"
  fi
  h=$(curl -s -m 5 -o /dev/null -D - http://127.0.0.1:44642/tv3/current-service 2>/dev/null \
        | tr -d '\r' | grep -i '^X-TV30-Auth-Warn:' || true)
  info "X-TV30-Auth-Warn sem token: ${h:-ausente} (em AUTH_ENFORCE=warn a borda deixa passar)"
}

# Selects the service 1002 of the bcast-sim example in the catalog of
# aop-shell: aop-shell tunes it (tlm/tuned), and aop-cc launches its broadcast
# application (AUTOSTART) on the origin of its Application Context ID,
# http://ctx-<h>.apps.localhost:8081, once its entry point has passed in the
# carousel, writing that origin to origins:associated.
SID_1002="urn:sbtvd:tv3.0:service:1002"
open_app_1002() {
  curl -s -m 5 -o /dev/null -X POST -H 'Content-Type: application/json' -d "{\"id\":\"$SID_1002\"}" \
    http://127.0.0.1:8080/api/application-catalog/select
}

# Closes the Bootstrap Application and goes back to the catalog.
close_bootstrap() {
  curl -s -m 5 -o /dev/null -X POST -H 'Content-Type: application/json' -d '{"screen":"application-catalog"}' \
    http://127.0.0.1:8080/api/bootstrap-application/close
}

# HOST_APP = host:port of the open application, read from the origin aop-cc
# wrote to origins:associated; empty if none appeared in 30 s (the entry
# point passes in the carousel every 10 s). The request goes to
# 127.0.0.1:8081 with that Host, without depending on the resolver of the
# test environment knowing *.localhost.
HOST_APP=""
check_app_origin() {
  local o="" i=0
  HOST_APP=""
  while [ "$i" -lt 30 ]; do
    o=$(docker exec redis redis-cli --raw HKEYS origins:associated 2>/dev/null \
        | grep -m1 -E '^http://ctx-[0-9a-f]{16}\.apps\.localhost:8081$')
    [ -n "$o" ] && break
    i=$((i + 1))
    sleep 1
  done
  if [ -z "$o" ]; then
    fail "aop-cc gravou a origem da app em origins:associated — nenhuma ctx-<h>.apps.localhost:8081"
    return 1
  fi
  HOST_APP=${o#http://}
  ok "aop-cc gravou a origem da app em origins:associated: $o"
}

# check_app_open <description>: the entry point of the application answers
# on its own origin, through the object proxy, with the bridge of the
# platform. Depends on HOST_APP.
check_app_open() {
  [ -n "$HOST_APP" ] || return 1
  check_http "$1" http://127.0.0.1:8081/index.html '/.tv30/bridge.js' 10 -H "Host: $HOST_APP"
}

# close_app <description>: Escape on the aop-shell under test, which asks
# aop-cc to end the application (end-request); aop-cc removes the origin from
# origins:associated. Then back to the catalog. Depends on HOST_APP.
close_app() {
  [ -n "$HOST_APP" ] || return 1
  response "http://127.0.0.1:8080/keydown/27" >/dev/null
  local i=0
  while [ "$i" -lt 10 ]; do
    if ! docker exec redis redis-cli --raw HKEYS origins:associated 2>/dev/null | grep -q -F -x "http://$HOST_APP"; then
      ok "$1"
      close_bootstrap
      return 0
    fi
    i=$((i + 1))
    sleep 1
  done
  fail "$1 — a origem http://$HOST_APP continua em origins:associated"
  close_bootstrap
  return 1
}

# check_mqtt_ws_aop <description>: the aop-shell on the host serves the MQTT
# of the TV page over WebSocket on /mqtt and passes it on to mqtt-broker on the
# port Docker published (mqtt_ws_port). 101 = the handshake reached the
# broker; an empty or wrong port would give 502.
check_mqtt_ws_aop() {
  local r
  r=$(curl -s -i -N --max-time 3 -H "Connection: Upgrade" -H "Upgrade: websocket" \
        -H "Sec-WebSocket-Version: 13" -H "Sec-WebSocket-Key: dGhlIHNhbXBsZSBub25jZQ==" \
        -H "Sec-WebSocket-Protocol: mqtt" http://127.0.0.1:8080/mqtt 2>/dev/null | head -1 | tr -d '\r')
  if printf '%s' "$r" | grep -q ' 101'; then
    ok "$1 (porta publicada da 9001: $(mqtt_ws_port))"
  else
    fail "$1 — resposta: ${r:-nenhuma} (porta publicada da 9001: '$(mqtt_ws_port)')"
  fi
}

# Component of scenario 4 (the example of templates/componente/index.js): a
# name of this test's own, so that a template container that is up
# (meu-componente) does not answer in place of the host process. Topic and
# key come from the name, as in index.js.
COMP_NAME="devhost-componente-$$"
COMP_TOPIC="tv30/$COMP_NAME/exemplo"
COMP_KEY="tv30:$COMP_NAME:exemplo"
COMP_PORT=8090
# 1 when the test key may have been left in Redis.
COMP_DIRTY=""

# ping_component <value> <message> <wait_s>: writes <value> to the key of
# the example, publishes <message> on <topic>/ping and echoes the pong
# received (empty if none in <wait_s>). A test client in the broker
# container; the component is on the host.
ping_component() {
  local val=$1 msg=$2 w=$3 out="$LOGDIR/pong-cenario$SCN" bg
  docker exec redis redis-cli SET "$COMP_KEY" "$val" >/dev/null 2>&1
  : >"$out"
  docker exec mqtt-broker mosquitto_sub -h localhost -C 1 -W "$w" -t "$COMP_TOPIC/pong" >"$out" 2>/dev/null &
  bg=$!
  sleep 1
  docker exec mqtt-broker mosquitto_pub -h localhost -t "$COMP_TOPIC/ping" -m "$msg" >/dev/null 2>&1
  wait "$bg" 2>/dev/null
  cat "$out"
}

clean_component() {
  [ -n "$COMP_DIRTY" ] || return 0
  docker exec redis redis-cli DEL "$COMP_KEY" >/dev/null 2>&1 && COMP_DIRTY=""
  return 0
}

# --------------------------------------------------------------- scenarios ---

scenario_1() {
  SCN=1
  title "CENARIO 1 — tv3ws no host | containers: infra (borda windows) + aop-shell + aop-cc + bcast-sim"
  stop_service tv3ws || return
  bring_up windows $INFRA aop-shell $TRANSPORT || return
  if ! port_free 44654; then
    fail "porta 44654 ja ocupada no host"
    return
  fi
  host_start tv3ws MQTT_HOST=127.0.0.1 REDIS_HOST=127.0.0.1 REDIS_PORT=6379 \
    HTTP_PORT=44654 HTTPS_PORT=44655 JWT_SECRET="$JWT_SECRET" JWT_ISSUER="$JWT_ISSUER" \
    OBJECT_PROXY_URL=http://127.0.0.1:8081/ APPS_DOMAIN=apps.localhost \
    SERVER_URL="$SERVER_URL_CFG" WS_PORT_MIN=45000 WS_PORT_MAX=45199 \
    LISTEN_ATTEMPTS=10 MAX_REGISTRATIONS=32 MAX_SESSIONS_PER_DEVICE=30 SESSION_SUSPENSION_MS=60000 PING_INTERVAL_MS=15000 LOG_LEVEL=INFO || return
  wait_module "tv3ws no host respondendo em 44654/health" \
    http://127.0.0.1:44654/health '"status":"ok"' || {
    host_stop
    return
  }
  check_redis_mqtt
  check_log "tv3ws do host conectou no Redis do container" '\[redis\] pronto em 127\.0\.0\.1:6379'
  check_log "tv3ws do host conectou no broker do container" 'Connected to MQTT broker'

  check_edge_tv3ws_host

  host_stop
  check_http_gone "sem o tv3ws do host a borda para de responder /health (resposta vinha do host)" \
    http://127.0.0.1:44642/health '"status":"ok"' 10
}

scenario_2() {
  SCN=2
  title "CENARIO 2 — aop-shell no host | containers: infra (borda linux) + tv3ws + aop-cc + bcast-sim"
  stop_service aop-shell || return
  bring_up linux $INFRA tv3ws $TRANSPORT || return
  if ! port_free 8080; then
    fail "porta 8080 ja ocupada no host"
    return
  fi
  host_start aop-shell PORT=8080 MQTT_HOST=127.0.0.1 MQTT_WS_PORT="$(mqtt_ws_port)" \
    REDIS_HOST=127.0.0.1 REDIS_PORT=6379 || return
  wait_module "aop-shell no host servindo 8080" \
    http://127.0.0.1:8080/api/application-catalog/items 'HTTP_STATUS=200' || {
    host_stop
    return
  }
  check_redis_mqtt
  check_log "aop-shell do host leu os perfis no Redis do container" 'Loaded [0-9]+ users from Redis'
  check_log "aop-shell do host conectou no broker do container" 'Connected to MQTT broker'
  check_http "aop-shell do host montou o catalogo pela LLS que o aop-cc publicou (MQTT)" \
    http://127.0.0.1:8080/api/application-catalog/items 'Sintetico' 30
  open_app_1002
  check_app_origin && check_app_open "sintonia do aop-shell do host -> aplicacao lancada pelo aop-cc na comporta"
  check_mqtt_ws_aop "aop-shell do host -> mqtt-broker em container pelo WebSocket /mqtt"
  close_app "Esc no aop-shell do host -> aop-cc encerrou a aplicacao (end-request)"
  check_http "borda (linux) 44642 /health -> tv3ws em container" \
    http://127.0.0.1:44642/health '"status":"ok"' 30 || diag_container tv3ws
  host_stop
  check_http_gone "sem o aop-shell do host a 8080 para de responder (resposta vinha do host)" \
    http://127.0.0.1:8080/api/application-catalog/items 'Sintetico' 5
}

scenario_3() {
  SCN=3
  title "CENARIO 3 — tv3ws e aop-shell no host | containers: infra (borda windows) + aop-cc + bcast-sim"
  stop_service tv3ws || return
  stop_service aop-shell || return
  bring_up windows $INFRA $TRANSPORT || return
  local p
  for p in 44654 8080; do
    if ! port_free "$p"; then
      fail "porta $p ja ocupada no host"
      return
    fi
  done

  # tv3ws: the same variables as scenario 1 (the windows edge looks for
  # 44654).
  host_start tv3ws MQTT_HOST=127.0.0.1 REDIS_HOST=127.0.0.1 REDIS_PORT=6379 \
    HTTP_PORT=44654 HTTPS_PORT=44655 JWT_SECRET="$JWT_SECRET" JWT_ISSUER="$JWT_ISSUER" \
    OBJECT_PROXY_URL=http://127.0.0.1:8081/ APPS_DOMAIN=apps.localhost \
    SERVER_URL="$SERVER_URL_CFG" WS_PORT_MIN=45000 WS_PORT_MAX=45199 \
    LISTEN_ATTEMPTS=10 MAX_REGISTRATIONS=32 MAX_SESSIONS_PER_DEVICE=30 SESSION_SUSPENSION_MS=60000 PING_INTERVAL_MS=15000 LOG_LEVEL=INFO || return
  wait_module "tv3ws no host respondendo em 44654/health" \
    http://127.0.0.1:44654/health '"status":"ok"' || return

  host_start aop-shell PORT=8080 MQTT_HOST=127.0.0.1 MQTT_WS_PORT="$(mqtt_ws_port)" \
    REDIS_HOST=127.0.0.1 REDIS_PORT=6379 || return
  wait_module "aop-shell no host servindo 8080" \
    http://127.0.0.1:8080/api/application-catalog/items 'HTTP_STATUS=200' || return
  info "no host ao mesmo tempo: $HOST_LIST"

  # host -> Redis/MQTT from the environment of EACH module, and the
  # connection logs.
  host_use tv3ws || return
  check_redis_mqtt
  check_log "tv3ws do host conectou no Redis do container" '\[redis\] pronto em 127\.0\.0\.1:6379'
  check_log "tv3ws do host conectou no broker do container" 'Connected to MQTT broker'
  host_use aop-shell || return
  check_redis_mqtt
  check_log "aop-shell do host leu os perfis no Redis do container" 'Loaded [0-9]+ users from Redis'
  check_log "aop-shell do host conectou no broker do container" 'Connected to MQTT broker'

  # Edge (container) -> tv3ws on the host.
  host_use tv3ws || return
  check_edge_tv3ws_host

  # aop-cc (container) -> broker -> aop-shell on the host, and the tuning of
  # the aop-shell on the host -> aop-cc.
  check_http "aop-shell do host montou o catalogo pela LLS que o aop-cc publicou (MQTT)" \
    http://127.0.0.1:8080/api/application-catalog/items 'Sintetico' 30
  open_app_1002
  check_app_origin && check_app_open "sintonia do aop-shell do host -> aplicacao lancada pelo aop-cc na comporta"
  check_mqtt_ws_aop "aop-shell do host -> mqtt-broker em container pelo WebSocket /mqtt"
  close_app "Esc no aop-shell do host -> aop-cc encerrou a aplicacao (end-request)"

  # Negative proofs: each response came from the host process.
  host_use tv3ws && host_stop
  check_http_gone "sem o tv3ws do host a borda para de responder /health (resposta vinha do host)" \
    http://127.0.0.1:44642/health '"status":"ok"' 10
  host_use aop-shell && host_stop
  check_http_gone "sem o aop-shell do host a 8080 para de responder (resposta vinha do host)" \
    http://127.0.0.1:8080/api/application-catalog/items 'Sintetico' 5
}

scenario_4() {
  SCN=4
  title "CENARIO 4 — componente novo no host (templates/componente) | containers: redis, mqtt-broker (borda parada)"
  bring_up linux redis mqtt-broker || return
  # Proof that the path does not go through the edge: it stays stopped during
  # the scenario (another scenario or the restore brings it back).
  stop_service edgegateway "a borda fica fora do caminho: o componente fala direto com Redis e broker" || return
  if ! port_free "$COMP_PORT"; then
    fail "porta $COMP_PORT ja ocupada no host (container meu-componente do template de pe?)"
    return
  fi
  host_start componente COMPONENTE_NOME="$COMP_NAME" MQTT_HOST=127.0.0.1 MQTT_PORT=1883 \
    REDIS_HOST=127.0.0.1 REDIS_PORT=6379 PORT="$COMP_PORT" || return
  wait_module "componente no host respondendo em $COMP_PORT/health (so abre com Redis e broker conectados)" \
    "http://127.0.0.1:$COMP_PORT/health" '"status":"ok"' || return
  check_redis_host
  check_log "componente do host falou com o Redis do container por 127.0.0.1" \
    '\['"$COMP_NAME"'\] redis 127\.0\.0\.1:6379 PING -> PONG'
  check_log "componente do host conectou no broker do container por 127.0.0.1" \
    '\['"$COMP_NAME"'\] mqtt 127\.0\.0\.1:1883 conectado'

  # Ping through the broker; the component reads the key in Redis and answers
  # on /pong.
  local i=0 val="" msg="" r=""
  COMP_DIRTY=1
  while [ "$i" -lt 3 ]; do
    val="v-$$-$RANDOM"
    msg="ping-$$-$RANDOM"
    r=$(ping_component "$val" "$msg" 10)
    if printf '%s' "$r" | grep -q -F -e "\"ping\":\"$msg\"" \
       && printf '%s' "$r" | grep -q -F -e "\"valor\":\"$val\""; then
      break
    fi
    i=$((i + 1))
  done
  if [ "$i" -lt 3 ]; then
    ok "ping em $COMP_TOPIC/ping voltou em /pong com o valor gravado agora no Redis (pub/sub e leitura do componente)"
  else
    fail "ping/pong do componente — esperado ping=$msg e valor=$val, recebido: $(excerpt "$r")"
  fi
  check_log "o proprio componente do host registrou o ping respondido" '\['"$COMP_NAME"'\] ping .* -> pong'

  host_stop
  r=$(ping_component "v-$$-fim" "ping-$$-fim" 5)
  if [ -z "$r" ]; then
    ok "sem o componente do host o ping fica sem pong (a resposta vinha do host)"
  else
    fail "pong recebido com o componente do host encerrado: $(excerpt "$r")"
  fi
  clean_component
}

# ------------------------------------------------------------------ restore ---

RESTORED=""
restore() {
  [ -z "$RESTORED" ] || return 0
  RESTORED=1
  host_stop_all
  # Test key of scenario 4, if it was interrupted.
  clean_component
  SCN="-"
  if [ -n "${BEFORE// /}" ]; then
    title "restaurando a stack padrao (EDGE_VARIANT=linux; COMPOSE_FILE do .env)"
    if EDGE_VARIANT=linux compose_env up -d >>"$LOGDIR/compose.log" 2>&1; then
      echo "  ok    stack padrao de pe"
    else
      echo "  ERRO  falha ao restaurar (ver $LOGDIR/compose.log)"
    fi
  else
    title "a stack nao estava de pe antes do teste: docker compose down"
    compose_env down >>"$LOGDIR/compose.log" 2>&1 || echo "  ERRO  falha no down (ver $LOGDIR/compose.log)"
  fi
}
trap 'restore' EXIT
# HUP too: closing the session (e.g. wsl.exe ended on the Windows side)
# sends SIGHUP, which without a trap would kill the script without restoring.
trap 'echo; echo "interrompido"; exit 130' INT TERM HUP

# --------------------------------------------------------------------- main ---

echo "TV30 — teste dev-host: cenarios [$SCENARIOS], modo $MODE$( [ "$MODE" = docker ] && echo " ($IMAGE)")"
echo "stack antes do teste: ${BEFORE:-nada rodando}"
echo "logs: $LOGDIR"

for n in $SCENARIOS; do
  "scenario_$n"
  host_stop_all
done

restore

title "SUMMARY ($PASS PASS, $FAIL FAIL)"
for l in ${SUMMARY[@]+"${SUMMARY[@]}"}; do
  echo "  $l"
done
echo "logs dos modulos e do compose: $LOGDIR"
[ "$FAIL" -eq 0 ]
