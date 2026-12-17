---
title: Como testar
description: Que teste rodar para cada parte que você mudou, os testes de unidade e as suítes contra a stack.
---

O testbed tem dois tipos de teste:

- **Testes de unidade**, na pasta de cada parte, sem a stack. Levam segundos.
- **Suítes de `scripts/`**, contra a stack de pé, em Linux, no WSL2 ou no macOS. Conferem as partes
  juntas, e algumas mudam a stack enquanto rodam.

## Mexeu em quê, rode o quê

| Mudou | Rode |
|---|---|
| tv3ws | `npm test` e `npx tsc --noEmit` no `tv3ws`; nas APIs ou nas credenciais, também `test-auth.sh`; nos dispositivos remotos, `test-remote-device-v100.sh` |
| Casca (aop-shell) | `npm test` no `aop-shell` |
| `aop-cc` | `go vet ./...` e `go test ./...` no `aop-cc` |
| `bcast-sim` | `npm test` e `npx tsc --noEmit` no `bcast-sim` |
| Rotas da borda (`routes.json`) | `node --test generate.test.js` e `test-auth.sh` |
| Plugin de credenciais da borda | os testes Go do `plugin/` e `test-auth.sh` |
| Anunciante da descoberta | os testes Go do `ssdp/` |
| Esquema ou funções do Redis | `bash infra/redis/test/run.sh all` e `test-edge-redis.sh` |
| Plugin do broker ou esquema de tópico | `docker compose build mqtt-broker`, os dois testes do plugin e `test-broker-smoke.sh` |
| Modelo de componente | `test-template.sh` |
| Compose, subida, ou a conversa entre módulos | `test-dev-host.sh` e `test-virgin-up.sh` |

Para testar o código do clone, e não as imagens publicadas, suba a stack com
`docker compose up -d --build`.

## Resumo

| Teste | Stack | Tempo |
|---|---|---|
| tv3ws: `npm test`, `npx tsc --noEmit` | não | de 25 a 38 s, 7 s |
| aop-shell: `npm test` | não | de 7 a 11 s |
| `aop-cc`: `go vet ./...`, `go test ./...` | não | 4 s |
| `bcast-sim`: `npm test`, `npx tsc --noEmit` | não | 3 s, 1 s |
| borda: `node --test generate.test.js` | não | 1 s |
| borda e anunciante: testes Go | não (Docker) | 15 s e 7 s |
| Redis: `run.sh all` | não (Docker, containers descartáveis) | — |
| broker: testes do plugin | não (Docker, broker descartável) | cerca de 30 s |
| `test-auth.sh` | de pé; recria a borda | 1,5 min |
| `test-remote-device-v100.sh` | de pé | — |
| `test-dev-host.sh` | sobe e desce o que precisa | 3 min |
| `test-template.sh` | de pé | 30 s |
| `test-edge-redis.sh` | derruba e sobe | 1 min |
| `test-broker-smoke.sh` | sobe | 20 s |
| `test-virgin-up.sh` | derruba e sobe do zero | — |

## Testes de unidade

Na pasta de cada módulo, depois do `npm ci` (no `aop-cc`, com o Go 1.25). Dublês fazem o papel do
Redis, do broker e da emissora.

```bash
cd tv3ws && npm test && npx tsc --noEmit   # os 17 arquivos de test/
cd aop-shell && npm test
cd aop-cc && go vet ./... && go test ./...
cd bcast-sim && npm test && npx tsc --noEmit
```

### Borda e anunciante

O gerador das rotas tem testes em JavaScript, sem dependências:

```bash
cd infra/edgegateway && node --test generate.test.js
```

O plugin de credenciais e o anunciante são Go. Rode os testes no compilador da imagem da borda, na
raiz do clone:

```bash
GO_IMG=krakend/builder:2.7.2      # Apple Silicon: golang:1.22.7-alpine3.19
docker run --rm -v "$PWD/infra/edgegateway/plugin:/src" -w /src $GO_IMG \
  sh -c 'go vet ./... && go test -count=1 ./...'
docker run --rm -v "$PWD/infra/edgegateway/ssdp:/src" -w /src $GO_IMG \
  sh -c 'go vet ./... && go test -count=1 ./...'
```

Os testes do plugin e do gerador também rodam no build da imagem da borda:
`docker compose build edgegateway` falha se um deles falhar.

### Redis

Os testes sobem containers descartáveis e não tocam o Redis da stack.

```bash
bash infra/redis/test/run.sh all   # ou um modo: static, functions, contract, image
```

| Modo | O que confere |
|---|---|
| `static` | Nenhum serviço grava no Redis por fora das funções do esquema |
| `functions` (o padrão, sem argumento) | Cada função aceita o que o esquema permite e recusa, sem gravar nada, cada violação |
| `contract` | O tv3ws, a casca, a borda e o `aop-cc` de verdade contra as funções |
| `image` | O build da imagem do Redis, a carga inicial e o healthcheck |

### Broker

Os testes de unidade do plugin rodam no build da imagem: `docker compose build mqtt-broker` falha se
um deles falhar. Os de integração sobem um broker descartável:

```bash
bash infra/mqtt-broker/plugin/tests/test_errors_json.sh       # a mensagem de errors/<client_id>
bash infra/mqtt-broker/plugin/tests/test_all_validations.sh   # uma publicação válida e 19 violações
```

`IMG=<imagem> NOBUILD=1` usa uma imagem já construída. Para medir o tempo de resposta do broker com
vários clientes, há `infra/mqtt-broker/brokertimetest/`
([Mensageria (MQTT)](../mensageria/#teste-de-latência)).

## Suítes de `scripts/`

Rode da raiz do clone, com a stack de pé e o `.env` copiado do `.env.example`. No WSL, com o Docker
dentro dele: `wsl.exe -u root bash /mnt/<caminho do clone>/scripts/<script>.sh`.

As que imprimem PASS/FAIL saem com código diferente de zero se algo falhar. As outras só mostram o
que observaram, e a saída tem de ser lida.

### `test-auth.sh`: credenciais na borda

```bash
bash scripts/test-auth.sh
```

- **Confere:** a decisão de credencial nas duas superfícies, em `warn` e em `enforce`. Isso cobre os
  códigos de erro, o 106 por superfície e classe de cliente, o CORS, a versão, o bind-token (C.6.8),
  o pareamento real do cliente não local, o cliente associado de verdade (a aplicação do serviço 1002,
  lançada pelo `aop-cc` na origem dela) e o Redis ou o tv3ws parado. Na listagem de dispositivos
  remotos, confere o 106 ao cliente não local nas versões 2.0 e 100.0, também com o token expirado,
  e, na 100.0, o 107 ao cliente local autônomo sem token, com token adulterado e com token expirado.
- **Mexe:** recria a borda, congela e para por alguns segundos o tv3ws e o Redis, grava chaves de
  teste e publica retidos. No fim, também com Ctrl+C, desfaz tudo e exige a auditoria do Redis vazia.
- **Precisa:** `edgegateway`, `tv3ws`, `redis`, `mqtt-broker`, `aop-cc` e `bcast-sim` de pé: os
  serviços anunciados que ela usa são o 1001 e o 1002 do exemplo. Recusa rodar se já houver chave de
  bind-token registrada para eles. Sem a casca em `localhost:8080`, pula os casos do cliente
  associado.
- **Passa:** `== resultado: N PASS, 0 FAIL ==`.

### `test-remote-device-v100.sh`: dispositivos remotos na 100.0

```bash
bash scripts/test-remote-device-v100.sh
```

- **Confere:** dispositivos da 2.0 e da 100.0 registrados e conectados ao mesmo tempo, pela borda:
  - o ponto de entrada `wss://` de cada versão apresenta o certificado da superfície HTTPS (44643),
    pela impressão digital;
  - cada versão lista só os seus registros, e o *handle* de uma dá 305 na outra;
  - a atualização e a remoção do próprio registro;
  - na 100.0, duas sessões de comunicação com o mesmo dispositivo, cada uma com o seu `sessionId`,
    e a mensagem nos dois sentidos, no envelope `{sessionId, message}` do lado do dispositivo;
  - a queda e a volta do dispositivo: os clientes recebem `sessionSuspended` e `sessionResumed`, e
    o dispositivo recebe `sessionResumed` de cada sessão;
  - o `closeSession` com `block`: o cliente recebe `blockedByDevice` (4004), e a reconexão dele é
    recusada com `refusedByDevice` (4003);
  - o bloqueio do cliente, que fecha a conexão dele sem mensagem, avisa o fim da sessão ao
    dispositivo e remove os registros dele nas duas versões.
- **Mexe:** autoriza dois clientes de teste em `clients:authorized` e, no fim, os remove com os
  dispositivos que registraram.
- **Precisa:** `edgegateway`, `tv3ws` e `redis` de pé, e Node 22 ou mais novo no computador.
- **Passa:** PASS em todos os casos.

### `test-dev-host.sh`: módulos rodando no host

```bash
./scripts/test-dev-host.sh               # cenários 1 a 4
./scripts/test-dev-host.sh --scenario 2  # um só
```

- **Confere:** as combinações de
  [Desenvolvimento com serviço no host](../dev-local/#o-teste-automatizado), com o módulo real fora
  do Docker. Em cada uma, a conversa com o Redis e o broker, o caminho próprio do cenário e uma prova
  negativa: o módulo é morto, e o caminho para de responder.
- **Mexe:** para os containers dos módulos que vão para o host e recria a borda na variante certa.
  No fim, restaura a stack padrão, ou a derruba se nada estava de pé.
- **Precisa:** bash 4 (no macOS, `brew install bash`).
- **Passa:** `RESUMO (N PASS, 0 FAIL)`. Nos cenários 1 e 3, a linha `X-TV30-Auth-Warn com token
  valido` mostra `107`, e isso é esperado.

### `test-template.sh`: o modelo de componente

```bash
bash scripts/test-template.sh
```

- **Confere:** copia e renomeia o modelo, sobe o exemplo e confere a rede, a conversa com o Redis e
  o broker, o `/health` e que o container cai inteiro e volta quando o processo morre.
- **Mexe:** nada na stack. No fim, remove o que criou.
- **Passa:** PASS em todas as verificações.

### `test-edge-redis.sh`: borda e Redis

```bash
bash scripts/test-edge-redis.sh
```

- **Confere:** depois de subir do zero, mostra o healthcheck do Redis, a versão das funções, a
  auditoria, o login do Redis Commander, as duas superfícies, uma rota declarada contra um caminho
  não declarado e que a borda e o Redis caem inteiros e voltam.
- **Mexe:** **derruba a stack e a sobe de novo.**
- **Passa:** a saída tem de ser lida.

### `test-broker-smoke.sh`: broker e casca

```bash
bash scripts/test-broker-smoke.sh
```

- **Confere:** o plugin do broker carregado, uma mensagem inválida recusada e uma válida aceita, e
  duas páginas da casca respondendo 200.
- **Mexe:** sobe a stack, se não estiver de pé.
- **Passa:** a saída tem de ser lida.

### `test-virgin-up.sh`: máquina nova

```bash
bash scripts/test-virgin-up.sh
```

- **Confere:** a stack sobe com um só comando numa máquina sem `tv3ws/.env`.
  Mostra os logs da subida.
- **Mexe:** **derruba a stack e a sobe do zero.** No fim, também com erro, devolve o `tv3ws/.env` e
  recria o tv3ws.
- **Passa:** a saída tem de ser lida.
