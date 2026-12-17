#!/usr/bin/env bash
# test-remote-device-v100.sh: end-to-end test of version 100.0 of the Remote
# device communication APIs (proposal v2 of C.6.15) through the edge, with
# remote devices and local clients connected by WebSocket in communication
# sessions, and the certificate of the device entry point in 2.0 and 100.0.
# Runs against the stack already up, prints PASS/FAIL per case and exits != 0
# if any fails.
#
# Usage: bash scripts/test-remote-device-v100.sh
#
# Needs Node.js 22 or later on the host (global WebSocket). Puts two test
# clients in clients:authorized through the function of the schema, issues
# their access tokens with the secret of the edge and, at the end (trap
# EXIT), removes the clients and the devices they registered.
set -u
cd "$(dirname "$0")/.." || exit 1

H_INT=${H_INT:-http://localhost:44642}
# HTTPS surface of TV 3.0 WebServices; with EDGE_EXT_PUBLISH=44643 (the
# number alone) Docker chooses the host port.
EXT_PORT=$(docker port edgegateway 44643/tcp 2>/dev/null | head -1 | sed 's/.*://')
H_EXT=${H_EXT:-https://localhost:${EXT_PORT:-44643}}
RUN="$$$(date +%s)"
CLIENT="tv30-test-rd100-$RUN"
OTHER_CLIENT="tv30-test-rd100-b-$RUN"
DEVICE_CLASS="tv30-test-rd100-$RUN"
MIN_NODE_MAJOR=22
TMP=$(mktemp -d)

die() { echo "ERRO: $*" >&2; exit 2; }
rc() { docker exec redis redis-cli "$@"; }
# fcall <function> [args...]: writes through the function of the schema
# (numkeys 0); a refusal or an error gives a message and a return != 0.
fcall() {
  local out st
  out=$(docker exec redis redis-cli --no-raw FCALL "$1" 0 "${@:2}" 2>&1); st=$?
  if [ "$st" -ne 0 ] || [[ "$out" == *"(error)"* ]]; then
    echo "ERRO: FCALL $1 nao gravou: $out" >&2
    return 1
  fi
}
env_of() { docker inspect -f '{{range .Config.Env}}{{println .}}{{end}}' "$1" | sed -n "s/^$2=//p" | head -1; }

# Test data: a direct write on purpose, since no service deletes a client,
# so there is no function for it (the same as scripts/test-auth.sh).
cleanup() {
  for c in "$CLIENT" "$OTHER_CLIENT"; do
    rc DEL "client:$c" >/dev/null
    rc SREM clients:authorized "$c" >/dev/null
  done
  rm -rf "$TMP"
}

# ----------------------------------------------------------- prerequisites --
for c in edgegateway tv3ws redis; do
  [ "$(docker inspect -f '{{.State.Running}}' "$c" 2>/dev/null)" = true ] \
    || die "container $c nao esta rodando (suba a stack: ./tv30 up)"
done
command -v node >/dev/null || die "node ausente"
NODE_MAJOR=$(node -p 'process.versions.node.split(".")[0]')
[ "$NODE_MAJOR" -ge "$MIN_NODE_MAJOR" ] || die "node $NODE_MAJOR; precisa do $MIN_NODE_MAJOR ou mais (WebSocket global)"

EDGE_SECRET=$(env_of edgegateway JWT_SECRET)
EDGE_ISSUER=$(env_of edgegateway JWT_ISSUER)
[ -n "$EDGE_SECRET" ] || die "JWT_SECRET ausente no edgegateway"
[ -n "$EDGE_ISSUER" ] || die "JWT_ISSUER ausente no edgegateway"

trap cleanup EXIT
trap 'exit 130' INT TERM

for c in "$CLIENT" "$OTHER_CLIENT"; do
  fcall tv30_client_authorize "$c" class standAlone refreshToken "tv30-test-rd100" \
    || die "nao consegui autorizar o cliente de teste $c pela funcao"
done

cat >"$TMP/test.mjs" <<'EOF'
// Remote devices of 2.0 and of 100.0 registered and connected at the same
// time, through the edge, and the communication sessions of 100.0.
import { createHmac } from 'node:crypto';
import { execFileSync } from 'node:child_process';
import tls from 'node:tls';

const H = process.env.H_INT;
const H_EXT = process.env.H_EXT;
const DEVICE_CLASS = process.env.DEVICE_CLASS;
const OPEN_TIMEOUT_MS = 5000;
const MESSAGE_TIMEOUT_MS = 5000;

let passed = 0;
let failed = 0;

function pass(name) {
    passed++;
    console.log(`PASS  ${name}`);
}

function fail(name, detail) {
    failed++;
    console.log(`FAIL  ${name} -> ${detail}`);
}

function check(name, ok, detail) {
    if (ok) {
        pass(name);
    } else {
        fail(name, detail);
    }
}

function base64Url(value) {
    return Buffer.from(value).toString('base64url');
}

// Access token of the test client, signed with the secret of the edge.
function accessToken(client) {
    const now = Math.floor(Date.now() / 1000);
    const header = base64Url(JSON.stringify({ alg: 'HS256', typ: 'JWT' }));
    const payload = base64Url(JSON.stringify({
        iat: now, nbf: now, exp: now + 3600,
        iss: process.env.ISSUER, sub: client, class: 'standAlone',
    }));
    const signature = createHmac('sha256', process.env.SECRET).update(`${header}.${payload}`).digest('base64url');
    return `${header}.${payload}.${signature}`;
}

const AUTH = { Authorization: `Bearer ${accessToken(process.env.CLIENT)}` };
const OTHER_AUTH = { Authorization: `Bearer ${accessToken(process.env.OTHER_CLIENT)}` };

async function call(method, path, version, body, auth = AUTH) {
    const headers = { ...auth };
    if (version) {
        headers['Accept-Version'] = version;
    }
    if (body !== undefined) {
        headers['Content-Type'] = 'application/json';
    }
    const res = await fetch(`${H}${path}`, { method, headers, body: body === undefined ? undefined : JSON.stringify(body) });
    const text = await res.text();
    let json;
    try {
        json = text ? JSON.parse(text) : undefined;
    } catch {
        json = text;
    }
    return { status: res.status, json, apiVersion: res.headers.get('API-Version') };
}

// SHA-256 fingerprint of the certificate that the server of the URL
// presents.
function fingerprint(url) {
    const { hostname, port } = new URL(url);
    return new Promise((resolve, reject) => {
        const socket = tls.connect({ host: hostname, port: Number(port), rejectUnauthorized: false }, () => {
            const certificate = socket.getPeerX509Certificate();
            socket.end();
            resolve(certificate?.fingerprint256);
        });
        socket.setTimeout(OPEN_TIMEOUT_MS, () => {
            socket.destroy();
            reject(new Error(`timeout on TLS to ${url}`));
        });
        socket.on('error', reject);
    });
}

// Opens a WebSocket and keeps the messages it receives and its close code.
function connect(url) {
    const ws = new WebSocket(url);
    ws.received = [];
    ws.addEventListener('message', (event) => {
        ws.received.push(String(event.data));
    });
    ws.closeCode = new Promise((resolve) => ws.addEventListener('close', (event) => resolve(event.code)));
    return new Promise((resolve, reject) => {
        const timer = setTimeout(() => reject(new Error(`timeout opening ${url}`)), OPEN_TIMEOUT_MS);
        ws.addEventListener('open', () => {
            clearTimeout(timer);
            resolve(ws);
        });
        ws.addEventListener('error', () => {
            clearTimeout(timer);
            reject(new Error(`error opening ${url}`));
        });
    });
}

// The JSON messages of the socket, in order; one that is not JSON is left
// out.
function jsonMessages(ws) {
    const messages = [];
    for (const text of ws.received) {
        try {
            messages.push(JSON.parse(text));
        } catch {
            continue;
        }
    }
    return messages;
}

// Waits for a JSON message of the socket that satisfies the predicate.
async function waitJson(ws, predicate) {
    const deadline = Date.now() + MESSAGE_TIMEOUT_MS;
    while (Date.now() < deadline) {
        const found = jsonMessages(ws).find(predicate);
        if (found !== undefined) {
            return found;
        }
        await new Promise((resolve) => setTimeout(resolve, 50));
    }
    return undefined;
}

// The close code of the socket, or 'timeout'.
function closed(ws) {
    const timeout = new Promise((resolve) => setTimeout(() => resolve('timeout'), MESSAGE_TIMEOUT_MS));
    return Promise.race([ws.closeCode, timeout]);
}

async function main() {
    const body = { deviceClass: DEVICE_CLASS, supportedTypes: ['application/x-tv30-test'] };
    const listPath = `/tv3/remote-device/devices/${DEVICE_CLASS}`;

    // Registration in each version.
    const reg20 = await call('POST', '/tv3/remote-device', undefined, body);
    check('registro na 2.0', reg20.status === 200 && reg20.json?.handle && reg20.json?.url, `status=${reg20.status} corpo=${JSON.stringify(reg20.json)}`);
    const reg100 = await call('POST', '/tv3/remote-device', '100.0', body);
    check('registro na 100.0, com API-Version 100.0', reg100.status === 200 && reg100.json?.handle && reg100.json?.url && reg100.apiVersion === '100.0',
        `status=${reg100.status} api-version=${reg100.apiVersion} corpo=${JSON.stringify(reg100.json)}`);
    if (!reg20.json?.url || !reg100.json?.url) {
        return;
    }
    check('o ponto de entrada da 100.0 e por caminho (/rd/<token>) e o token difere do handle',
        /\/rd\/[^/]+$/.test(reg100.json.url) && !reg100.json.url.includes(reg100.json.handle), reg100.json.url);

    // C.6.15.2, Table C.76: the wss:// entry point presents the certificate
    // of the HTTPS server of TV 3.0 WebServices, in both versions.
    const httpsPrint = await fingerprint(H_EXT);
    const print20 = await fingerprint(reg20.json.url);
    const print100 = await fingerprint(reg100.json.url);
    check('certificado: o wss:// da 100.0 tem a impressao digital do servidor HTTPS',
        reg100.json.url.startsWith('wss://') && print100 !== undefined && print100 === httpsPrint,
        `url=${reg100.json.url} wss=${print100} https=${httpsPrint}`);
    check('certificado: o wss:// da 2.0 tem a impressao digital do servidor HTTPS',
        reg20.json.url.startsWith('wss://') && print20 !== undefined && print20 === httpsPrint,
        `url=${reg20.json.url} wss=${print20} https=${httpsPrint}`);

    // Both devices connected.
    const dev20 = await connect(reg20.json.url);
    const dev100 = await connect(reg100.json.url);
    pass('dispositivos da 2.0 e da 100.0 conectados');

    // Each listing sees only the devices of its version.
    const list20 = await call('GET', listPath);
    const handles20 = (list20.json?.devices ?? []).map((d) => d.handle);
    check('listagem 2.0: so o dispositivo da 2.0, com url', list20.status === 200 && handles20.length === 1
        && handles20[0] === reg20.json.handle && typeof list20.json.devices[0].url === 'string',
        `status=${list20.status} corpo=${JSON.stringify(list20.json)}`);
    const list100 = await call('GET', listPath, '100.0');
    const devices100 = list100.json?.devices ?? [];
    check('listagem 100.0: so o dispositivo da 100.0, com sequence, deviceId e url, sem paired',
        list100.status === 200 && typeof list100.json?.sequence === 'number' && devices100.length === 1
        && typeof devices100[0].deviceId === 'string' && typeof devices100[0].url === 'string' && !('paired' in devices100[0])
        && !JSON.stringify(list100.json).includes(reg20.json.handle) && list100.apiVersion === '100.0',
        `status=${list100.status} api-version=${list100.apiVersion} corpo=${JSON.stringify(list100.json)}`);

    // A handle of the other version: 305 in 100.0, 101 in 2.0; the
    // registration stays.
    const cross100 = await call('DELETE', `/tv3/remote-device/${reg20.json.handle}`, '100.0');
    check('DELETE na 100.0 com handle da 2.0 -> 305', cross100.status === 404 && cross100.json?.error === 305, JSON.stringify(cross100.json));
    const cross20 = await call('DELETE', `/tv3/remote-device/${reg100.json.handle}`, '2.0');
    check('DELETE na 2.0 com handle da 100.0 -> 305', cross20.status === 404 && cross20.json?.error === 305, JSON.stringify(cross20.json));
    const crossUpdate20 = await call('POST', `/tv3/remote-device/${reg100.json.handle}`, '2.0', body);
    check('atualizacao na 2.0 com handle da 100.0 -> 305', crossUpdate20.status === 404 && crossUpdate20.json?.error === 305, JSON.stringify(crossUpdate20.json));
    const update20 = await call('POST', `/tv3/remote-device/${reg20.json.handle}`, '100.0', body);
    check('atualizacao na 100.0 com handle da 2.0 -> 305', update20.status === 404 && update20.json?.error === 305, JSON.stringify(update20.json));
    const again20 = await call('GET', listPath);
    const again100 = await call('GET', listPath, '100.0');
    check('os dois registros continuam depois dos pedidos com handle da outra versao',
        (again20.json?.devices ?? []).length === 1 && (again100.json?.devices ?? []).length === 1,
        `2.0=${JSON.stringify(again20.json)} 100.0=${JSON.stringify(again100.json)}`);

    // Update of the 100.0 registration.
    const update100 = await call('POST', `/tv3/remote-device/${reg100.json.handle}`, '100.0', body);
    check('atualizacao na 100.0 do proprio registro -> 200 com o handle', update100.status === 200 && update100.json?.handle === reg100.json.handle,
        `status=${update100.status} corpo=${JSON.stringify(update100.json)}`);

    // Communication sessions through the local entry points of 100.0.
    let device100 = dev100;
    if (devices100.length === 1) {
        device100 = await sessions(dev100, reg100.json.url, devices100[0].url, listPath);
    }

    // Deregistration in each version.
    const del100 = await call('DELETE', `/tv3/remote-device/${reg100.json.handle}`, '100.0');
    check('DELETE na 100.0 do proprio registro -> 200 {}', del100.status === 200 && JSON.stringify(del100.json) === '{}', `status=${del100.status} corpo=${JSON.stringify(del100.json)}`);
    const del20 = await call('DELETE', `/tv3/remote-device/${reg20.json.handle}`);
    check('DELETE na 2.0 do proprio registro -> 200 {}', del20.status === 200 && JSON.stringify(del20.json) === '{}', `status=${del20.status} corpo=${JSON.stringify(del20.json)}`);
    dev20.close();
    device100.close();

    await revocation(body, listPath);
}

// C.6.15.4 and C.6.15.5: two sessions with the device, the envelope, the
// suspension and the resumption, and closeSession with block. Returns the
// connection of the device that is open at the end.
async function sessions(device, deviceUrl, url, listPath) {
    const otherUrl = (await call('GET', listPath, '100.0', undefined, OTHER_AUTH)).json?.devices?.[0]?.url;
    const client = await connect(url);
    const opened = await waitJson(device, (m) => m.event === 'sessionOpened');
    check('sessao formada: o dispositivo recebe sessionOpened com sessionId e clientType standAlone',
        typeof opened?.sessionId === 'string' && opened.clientType === 'standAlone', `mensagens=${JSON.stringify(device.received)}`);
    if (!opened || !otherUrl) {
        return device;
    }
    const other = await connect(otherUrl);
    const otherOpened = await waitJson(device, (m) => m.event === 'sessionOpened' && m.sessionId !== opened.sessionId);
    check('duas sessoes ao mesmo tempo, cada uma com o seu sessionId', otherOpened !== undefined && otherUrl !== url,
        `mensagens=${JSON.stringify(device.received)}`);

    client.send(JSON.stringify({ from: 'client' }));
    const wrapped = await waitJson(device, (m) => m.message?.from === 'client');
    check('envelope: a mensagem do cliente chega ao dispositivo com o sessionId da sessao', wrapped?.sessionId === opened.sessionId,
        `mensagens=${JSON.stringify(device.received)}`);
    device.send(JSON.stringify({ sessionId: otherOpened?.sessionId, message: { to: 'other' } }));
    device.send(JSON.stringify({ message: { to: 'all' } }));
    const toOther = await waitJson(other, (m) => m.to === 'other');
    const allOther = await waitJson(other, (m) => m.to === 'all');
    const allClient = await waitJson(client, (m) => m.to === 'all');
    const leaked = jsonMessages(client).some((m) => m.to === 'other');
    check('envelope: com sessionId vai so aquela sessao, sem ele vai a todas, e chega sem o envelope',
        toOther !== undefined && allOther !== undefined && allClient !== undefined && !leaked,
        `cliente=${JSON.stringify(client.received)} outro=${JSON.stringify(other.received)}`);

    device.close();
    const suspended = await waitJson(client, (m) => m.event === 'sessionSuspended');
    const otherSuspended = await waitJson(other, (m) => m.event === 'sessionSuspended');
    check('queda do dispositivo: os clientes recebem sessionSuspended', suspended !== undefined && otherSuspended !== undefined,
        `cliente=${JSON.stringify(client.received)} outro=${JSON.stringify(other.received)}`);
    const back = await connect(deviceUrl);
    const resumed = await waitJson(client, (m) => m.event === 'sessionResumed');
    const otherResumed = await waitJson(other, (m) => m.event === 'sessionResumed');
    const ids = jsonMessages(back).filter((m) => m.event === 'sessionResumed').map((m) => m.sessionId).sort();
    check('volta do dispositivo: sessionResumed aos clientes e, ao dispositivo, de cada sessao com o mesmo sessionId',
        resumed !== undefined && otherResumed !== undefined
        && JSON.stringify(ids) === JSON.stringify([opened.sessionId, otherOpened?.sessionId].sort()),
        `dispositivo=${JSON.stringify(back.received)}`);

    back.send(JSON.stringify({ event: 'closeSession', sessionId: opened.sessionId, block: true }));
    const code = await closed(client);
    const ended = jsonMessages(client).find((m) => m.event === 'sessionEnded');
    const closedNotice = await waitJson(back, (m) => m.event === 'sessionClosed' && m.sessionId === opened.sessionId);
    check('closeSession com block: o cliente recebe blockedByDevice (4004) e o dispositivo, sessionClosed',
        code === 4004 && ended?.reason === 'blockedByDevice' && closedNotice !== undefined,
        `codigo=${code} cliente=${JSON.stringify(client.received)}`);
    const again = await connect(url);
    const againCode = await closed(again);
    const refused = jsonMessages(again).find((m) => m.event === 'sessionRefused');
    check('cliente bloqueado pelo dispositivo: a reconexao e recusada com refusedByDevice (4003)',
        againCode === 4003 && refused?.reason === 'refusedByDevice', `codigo=${againCode} mensagens=${JSON.stringify(again.received)}`);
    other.close();
    return back;
}

// C.4.2.2 and C.4.4: the block of the client, published in place of the
// Access Panel, removes the registrations it made in both versions and ends
// its sessions, closing its connection without a message; the device of
// another client is told the end.
async function revocation(body, listPath) {
    const reg20 = await call('POST', '/tv3/remote-device', undefined, body);
    const reg100 = await call('POST', '/tv3/remote-device', '100.0', body);
    const kept = await call('POST', '/tv3/remote-device', '100.0', body, OTHER_AUTH);
    const device = await connect(kept.json.url);
    const list100 = await call('GET', listPath, '100.0');
    const client = await connect(list100.json.devices[0].url);
    await waitJson(device, (m) => m.event === 'sessionOpened');

    execFileSync('docker', ['exec', 'mqtt-broker', 'mosquitto_pub', '-q', '1', '-t', 'aop/access-panel/client-blocked', '-m', process.env.CLIENT]);

    const code = await closed(client);
    const told = jsonMessages(client).some((m) => m.event === 'sessionEnded');
    const closedNotice = await waitJson(device, (m) => m.event === 'sessionClosed');
    check('bloqueio do cliente: a conexao dele fecha sem mensagem e o dispositivo recebe sessionClosed',
        code !== 'timeout' && !told && closedNotice !== undefined, `codigo=${code} cliente=${JSON.stringify(client.received)}`);
    const after20 = await call('GET', listPath, undefined, undefined, OTHER_AUTH);
    const after100 = await call('GET', listPath, '100.0', undefined, OTHER_AUTH);
    const handles100 = (after100.json?.devices ?? []).map((d) => d.deviceId);
    check('bloqueio do cliente: os registros que ele fez saem das duas versoes, o do outro cliente fica',
        !JSON.stringify(after20.json).includes(reg20.json.handle) && handles100.length === 1,
        `2.0=${JSON.stringify(after20.json)} 100.0=${JSON.stringify(after100.json)}`);
    const gone20 = await call('DELETE', `/tv3/remote-device/${reg20.json.handle}`, undefined, undefined, OTHER_AUTH);
    const gone100 = await call('DELETE', `/tv3/remote-device/${reg100.json.handle}`, '100.0', undefined, OTHER_AUTH);
    check('bloqueio do cliente: os handles dos registros removidos dao 305', gone20.json?.error === 305 && gone100.json?.error === 305,
        `2.0=${JSON.stringify(gone20.json)} 100.0=${JSON.stringify(gone100.json)}`);
    await call('DELETE', `/tv3/remote-device/${kept.json.handle}`, '100.0', undefined, OTHER_AUTH);
    device.close();
}

try {
    await main();
} catch (err) {
    fail('execucao', err.message);
}
console.log(`\n== ${passed} PASS, ${failed} FAIL ==`);
process.exit(failed === 0 ? 0 : 1);
EOF

echo "== remote-device 2.0 e 100.0 pela borda ($H_INT; HTTPS em $H_EXT) =="
# The device entry point uses the self-signed certificate of the receiver.
H_INT="$H_INT" H_EXT="$H_EXT" DEVICE_CLASS="$DEVICE_CLASS" CLIENT="$CLIENT" OTHER_CLIENT="$OTHER_CLIENT" SECRET="$EDGE_SECRET" ISSUER="$EDGE_ISSUER" \
  NODE_TLS_REJECT_UNAUTHORIZED=0 node --no-warnings "$TMP/test.mjs"
