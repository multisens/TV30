---
title: Solução de problemas
description: Sintoma, causa e o que fazer, para os problemas conhecidos do testbed.
---

Procure pela mensagem de erro ou pelo sintoma. Cada caso diz a causa e o que fazer. Os erros que já
se evitam antes estão em [Armadilhas](../armadilhas/).

:::tip[Não achou o problema?]
Procure também nas [issues do testbed](https://github.com/multisens/TV30/issues?q=is%3Aissue), abertas e
fechadas. Se não estiver lá, abra uma, com a mensagem de erro, o sistema operacional e os passos que
levam ao problema.
:::

## Subir

### Porta presa: `failed to bind host port ... address already in use`

Só as portas fixas do host colidem com outro processo: 44642, 44643, 8080, 1883, 6379 e a faixa
45000–45199, e a UDP 1900 do anunciante, fora do Docker
([Portas e endereços](../instalacao/#portas-e-endereços)). O Docker recusa a subida do serviço cuja
porta está ocupada, com o erro acima.

Triagem, nesta ordem:

```bash
# 1. quem esta com a porta?
sudo ss -ltnp | grep 44642

# 2. e um container deste daemon? remova-o ou derrube o projeto dono
sudo docker ps -a --format '{{.Names}}\t{{.Ports}}' | grep 44642

# 3. o ss mostra docker-proxy e o docker ps -a vem vazio? ha outro daemon
ps -ef | grep dockerd | grep -v grep
#    snap:    sudo snap stop docker --disable
#    Desktop: docker context ls, ou encerre o Docker Desktop

# 4. um daemon so e a porta continua presa: docker-proxy orfao
#    sudo kill -9 <pid do docker-proxy, do ss> e suba de novo
```

**Não use `kill` no `dockerd` do sistema:** o systemd o religa, e o socket pode ficar
dessincronizado (`/var/run/docker.sock: no such file or directory`). Reinicie assim:

```bash
sudo systemctl reset-failed docker.socket docker.service
sudo systemctl restart docker.socket docker.service
```

| Sintoma | Causa | O que fazer |
|---|---|---|
| A porta é recusada de vez em quando e está livre logo depois | No Linux e no WSL2, a 44642, a 44643 e a faixa 45000–45199 ficam dentro da faixa de portas que o sistema sorteia para as conexões de saída | Suba de novo. Para tirá-las do sorteio, há `net.ipv4.ip_local_reserved_ports=44642-44643,44652-44655,45000-45199`, uma configuração do kernel da máquina, e não só do testbed |
| `docker ps` mostra o container `tv3ws-ssdp` | Sobra de uma versão antiga: é um segundo anunciante SSDP | `docker rm -f tv3ws-ssdp` |
| `The container name "/mqtt-broker" is already in use`, ou a 8080 ocupada pelo container `aop` | Sobra de uma versão anterior à renomeação dos serviços `mosquitto` para `mqtt-broker` e `aop` para `aop-shell`: os containers antigos ficam de pé, fora do projeto | `docker rm -f mqtt-broker aop` e suba de novo |
| Depois de `git pull`, a pasta `aop/` continua na raiz, e `aop-shell/` está vazia | O submódulo mudou de pasta | `git submodule sync && git submodule update --init aop-shell`; confira que `aop/` não tem trabalho seu e apague a pasta |

### O Redis não fica saudável, e o tv3ws ou a borda não sobem

O tv3ws e a borda esperam o Redis ficar saudável, o que acontece depois que a biblioteca de funções
carrega e a carga inicial é aplicada. `docker logs redis` mostra em que ponto está.

| No log | O que fazer |
|---|---|
| `[redis] ERROR: the tv30 function library did NOT load` | A imagem foi montada fora do repositório, com o esquema ou as funções quebrados. `docker compose build redis` |
| `[redis] ERROR: the avatar set was refused by the schema` | O conjunto de avatares de `infra/redis/emit_seed.py` está fora do esquema, e o log diz qual campo. Corrija e reconstrua a imagem: `docker compose build redis` |
| `[redis] ERROR: the initial load was refused by the schema` | Um perfil da carga inicial está fora do esquema, e o log diz qual campo. Corrija `infra/redis/user-data.json` e reconstrua a imagem |
| `[redis] load already applied (seed:done present) — kept` | Normal: a carga só roda num volume novo. Mudança em `infra/redis/user-data.json` só entra com `docker compose down -v`, que apaga os perfis criados e os retidos do broker |

### MQTT ou Redis intermitentes entre os containers (Linux)

O testbed não altera o kernel do host. Num Linux em que o tráfego entre containers da mesma bridge
passa pelo firewall do host (`net.bridge.bridge-nf-call-iptables=1`, com o módulo `br_netfilter`), uma
regra que descarte o encaminhamento, como a política `FORWARD` em `DROP` do `ufw`, corta a conexão dos
serviços ao broker e ao Redis.

| Sintoma | O que fazer |
|---|---|
| Os logs do `tv3ws`, da casca ou do `aop-cc` mostram queda de conexão com `mqtt-broker` ou `redis`, e os dois estão de pé | Libere no firewall do host o encaminhamento na bridge do Docker. Para confirmar a causa, `sudo sysctl -w net.bridge.bridge-nf-call-iptables=0` desliga a passagem pelo firewall até o próximo boot, para todos os containers e bridges do host, inclusive as de outras ferramentas |

### Mac com Apple Silicon

As imagens publicadas são só `amd64`. Construa antes de subir: `docker compose build` e depois
`./tv30 up`.

### `exec /entrypoint.sh: no such file or directory`

O script foi commitado com CRLF, e o `#!/bin/sh\r` não vale. Converta com `dos2unix <arquivo>` e
reconstrua a imagem. A raiz e o `infra/` já têm `*.sh text eol=lf` no `.gitattributes`; o `aop-shell`, o
`tv3ws`, o `aop-cc` e o `bcast-sim` não têm, e um script novo de container num deles precisa da mesma
linha. Arquivo
commitado antes da regra só muda com `git add --renormalize .` e um commit.

### WSL2

| Sintoma | Causa | O que fazer |
|---|---|---|
| `localhost:8080` dá timeout no Windows | `networkingMode=mirrored` no `~/.wslconfig` | `networkingMode=NAT` e `localhostForwarding=true`, `wsl --shutdown` e reabra ([Instalação](../instalacao/#windows-com-wsl2)) |
| Os containers caem depois de um tempo sem uso | O WSL2 desliga a VM ociosa | `vmIdleTimeout=86400000` no `~/.wslconfig`, e um terminal aberto no WSL |
| `localhost:<porta>` responde "connection reset" depois do `docker compose down` | O repasse de portas do WSL2 ficou preso | `wsl --shutdown` e suba de novo |

## Descoberta na rede

`./tv30 status` diz se o anunciante está de pé, e `./tv30 logs` mostra o log. Sem o anúncio, o
aparelho ainda chega ao receptor pelo IP: `http://<IP>:44642/manifest`.

| Sintoma | Causa | O que fazer |
|---|---|---|
| `o anunciante SSDP saiu logo depois de subir`, e o log mostra `FALHA em ...` | Configuração inválida: `EDGE_HTTP_PORT` ou `EDGE_HTTPS_PORT`, `SSDP_INTERFACE` inexistente ou de loopback, `SSDP_ADVERTISE_HOST` vazio, ou a UDP 1900 presa | Corrija o `.env` e rode `./tv30 up` de novo |
| macOS: o log mostra `no route to host` | O terminal não tem a permissão de Rede Local | Ajustes > Privacidade e Segurança > Rede Local, e `./tv30 up` de novo |
| Windows: outro aparelho não recebe o anúncio | O Windows Defender não liberou o anunciante, ou a rede está como Pública | Libere em "redes privadas", com a rede como Privada |
| `/manifest` responde `{"error":200}` com `platform:capabilities sem manufacturer` (ou `model`, `friendlyName`) | O `aop-cc` ainda não gravou as capacidades da plataforma, não está de pé, ou o Redis foi limpo depois da partida dele | `docker compose ps aop-cc`; se ele não sobe, o log diz qual variável de capacidade está fora do formato. Com ele de pé, `docker compose restart aop-cc` regrava a chave |
| `aop-cc` não sobe, com `BRAND_NAME is required` ou `<VARIÁVEL> must be ...` no log | Uma variável de capacidade da plataforma vazia ou fora do formato no `.env` | Corrija a variável (os formatos estão no `.env.example`) e suba de novo |
| `AVISO sem rede para o anuncio` | Sem rede na interface da rota padrão | Nada: o anunciante volta a anunciar quando a rede volta |
| `SSDP_ENABLED=false: anunciante nao sobe` | `SSDP_ENABLED=false` no `.env` ou no shell | Tire a variável |
| A descoberta parou com a stack de pé | O anunciante saiu, e nada o reinicia ([defeito conhecido](#defeitos-conhecidos)) | `./tv30 status`; `./tv30 up` o sobe de novo |

## Redis e esquema

### Erro `TV30SCHEMA`

```
TV30SCHEMA tv30_profile_write: user:0b6e3c1a-... field parentalControl: must be "true" or "false" (got "False")
```

Uma função do Redis recusou uma escrita fora do esquema, e nada foi gravado. A mensagem diz a
função, a chave, o campo e o motivo. O serviço responde 404 `{"error":200}`, com a mensagem no
`description` e no log.

- **Veio do código:** quem grava montou um dado fora do esquema. Corrija quem grava, e não o esquema.
- **Veio de um `FCALL` à mão:** os argumentos estão fora do formato da função
  ([As funções](../modelo-redis/#as-funções)).
- **`ERR Function not found`:** o Redis está sem a biblioteca. `docker compose build redis` e
  `docker compose up -d redis`.
- **Na criação de perfil, `must be a UUID` ou `inline SVG is not accepted`:** a imagem da casca está
  desatualizada. `docker compose build aop-shell redis`.

### Auditoria com achados

```bash
docker exec redis redis-cli FCALL_RO tv30_audit 0
```

Cada achado é `[chave, família, motivo]`, e o esperado é a lista vazia.

| Motivo | Causa | O que fazer |
|---|---|---|
| booleano como `"False"`, ou hash só com `lastAccess` | Escrita direta, pelo `redis-cli` ou pelo Redis Commander, por fora das funções | Grave pela função ([Gravar à mão](../modelo-redis/#gravar-à-mão)) ou apague a chave |
| `{id} of the key: must be a UUID ...`, `field avatar: inline SVG is not accepted` ou `field avatar: ... names no image of the avatar set` | Um volume gravado por uma versão antiga; no último caso, um perfil criado antes do conjunto de avatares, que as telas mostram com o ícone genérico | `docker compose down -v`, que apaga os perfis criados e os retidos do broker |
| `key without family in the schema` | Uma chave com prefixo do esquema que não é de nenhuma família | Se ninguém a usa, apague |

### `O limite de 5 perfis foi atingido`

O sexto perfil é recusado (10.3.3). Remova um perfil no seletor ([aop-shell](../aop-shell/#perfis)), ou volte à
carga inicial com `docker compose down -v`.

## Casca e aplicações de emissora

### A aplicação não abre, ou abre e não responde

Para ver a aplicação em execução: `docker exec redis redis-cli HGETALL session:current-app`; para
ver o que o gerente de ciclo de vida decidiu: `docker logs aop-cc`.

| Sintoma | Causa | O que fazer |
|---|---|---|
| Não carrega com a TV aberta de outra máquina | `*.apps.localhost` só resolve na máquina de quem abre a página | `APPS_DOMAIN` com um domínio resolvível na rede, com `*.<domínio>` apontando para a máquina da casca, e `docker compose up -d aop-shell` |
| Não carrega com a comporta publicada em outra porta | A origem da aplicação usa `OBJECT_PROXY_PUBLIC_PORT`, que o `aop-cc` e a casca leem | Mude a porta só pelo `OBJECT_PROXY_PUBLIC_PORT`, e `docker compose up -d aop-cc aop-shell` |
| `unknown application origin` (404) | A origem não é de uma aplicação do serviço sintonizado: a aplicação foi encerrada ou trocada, ou outro serviço foi sintonizado, e a página antiga ficou aberta | Abra o serviço de novo pelo catálogo |
| Um arquivo da aplicação dá `not in the carousel nor in the cache` (404) | O arquivo não está no carrossel do contexto da aplicação, nem no Application Context Cache | Confira o `stsid.json` e o `lctTSIRef` da aplicação no `bald.json` ([Emissora simulada](../emissora-simulada/#declarar-um-serviço)) |
| Um arquivo da aplicação dá `not passed since the tuning, or expired` (404) | O arquivo ainda não passou no carrossel desde a sintonia, ou venceu (`maxExpiresDelta`) | Tente de novo depois da passagem seguinte; o tempo depende do `cyclePeriod` do fluxo |
| `origin of the object failed` ou `origin of the entry package failed` (502) | A comporta não alcança o `bcast-sim` | `docker logs aop-cc`; confira se o `bcast-sim` está de pé |
| A casca não sobe: `APPS_DOMAIN invalido` ou `AOP_PUBLIC_PORT invalida` | Valor fora do formato | Corrija o `.env` |
| Aplicação de banda larga: `origin failed` (502) | A comporta não alcança o servidor do `bbandEntryPointUrl`; ela roda no container `aop-cc`, onde `localhost` é o próprio container | Use no `bbandEntryPointUrl` um endereço que o container alcance: `http://host.docker.internal:<porta>/` para um servidor no host |
| O Esc encerra a aplicação, que trata o Back | A aplicação não cancela o `keydown` do `BrowserBack` | `event.preventDefault()` no tratador ([aop-shell](../aop-shell/#aplicações-de-emissora)) |
| As chamadas da aplicação às APIs recebem 107, ou 106 nas rotas só do cliente local associado | A origem dela saiu de `origins:associated`: a aplicação foi encerrada ou trocada, e a página ficou aberta | Abra o serviço pelo catálogo |

### A página da TV não conecta no MQTT (`/mqtt`)

| Sintoma | Causa | O que fazer |
|---|---|---|
| `broker MQTT fora do alcance` (502) | A casca não alcança o broker: ele está parado, ou, com a casca no host, `MQTT_WS_PORT` não é a porta publicada da 9001 | `docker logs aop-shell` mostra `[mqtt-ws] falha no repasse`. Com a casca no host: `MQTT_WS_PORT=$(docker compose port mqtt-broker 9001 \| sed 's/.*://')` |
| `MQTT por WebSocket so no host do AoP` (404) | A página foi aberta no host de uma aplicação | Abra a TV em `http://localhost:8080` |
| `upgrade WebSocket so em /mqtt` (404) | WebSocket em outro caminho | Use `/mqtt` |
| A casca não sobe: `MQTT_WS_PORT invalida` ou `MQTT_HOST invalido para o MQTT por WebSocket` | Porta fora de 1 a 65535, ou `MQTT_HOST` com porta ou caminho | `MQTT_HOST` é só o nome ou o IP do broker |

Com a casca no Windows, fora do Docker, a porta da 9001 muda quando o broker é recriado; fixe-a
como em [Limites](../dev-local/#limites).

## APIs

### Os códigos de erro

| Código | Quando | O que fazer |
|---|---|---|
| 100 em `POST /tv3/<scid>/users` | A rota não existe na norma: só `POST /tv3/current-service/users` (C.6.14.1) | Use `current-service`, com bind-token |
| 103 no `/tv3/authorize` | A TV já mostra o sim ou não de outro pedido, ou o QR code ou o PIN de um pareamento (C.4.2.3) | Tente de novo depois. Um pareamento pela metade libera a tela em até 120 s |
| 106 na 44643 | A rota é só do cliente local (`bind-context`, C.6.15.5 e as notificações da 100.0), ou é o `/tv3/authorize`, que só vale por HTTP | Use a 44642 |
| 106 na 44642 | Cliente não local por HTTP fora do `/tv3/authorize` e do `/tv3/token` (C.4.1.6) | Depois de obter o token, use a 44643 |
| 107 com access token válido | O cliente não está em `clients:authorized`: o token não veio do fluxo de autorização, o cliente foi bloqueado ou apagado no histórico de autorizações, ou o volume do Redis foi recriado | Obtenha o token pelo fluxo, ou desbloqueie o cliente em **Autorizações**, no menu das telas da plataforma |
| 300 | Nenhum serviço selecionado, nas rotas que o exigem | Selecione um serviço no catálogo |
| 304 em `/tv3/<scid>/users/<userid>` | O serviço do caminho não foi anunciado | Use o `globalServiceId` de um serviço de `services:announced`. A lista vazia indica o `bcast-sim` ou o `aop-cc` parado |
| 104 | Sem o cabeçalho `bind-token` | Mande o bind-token assinado pela emissora |
| 108 | O bind-token não foi assinado por uma chave registrada para o contexto de serviço da rota | A emissora registra a chave pela C.6.8.2, no serviço corrente |
| 200, `Platform resource unavailable` | O tv3ws não respondeu em 2 s, ou está fora do ar ([Repasse ao serviço](../borda-credenciais/#repasse-ao-serviço)) | `docker logs tv3ws`. Uma rota que precise de mais tempo declara `timeout` próprio no `routes.json` |

O cliente local associado dispensa o bind-token só no contexto do serviço que o lançou. Em `warn`, o
107, o 104 e o 108 viram o aviso `X-TV30-Auth-Warn`, e a requisição passa.

### O QR code ou o PIN some antes da hora, ou fica na tela

| Sintoma | Causa | O que fazer |
|---|---|---|
| Some antes do fim do pareamento | Passaram os 120 s da trava, e a tentativa acabou com ela: o `/tv3/token` recebe 102 | Repita o `/tv3/authorize`, com o mesmo `clientid` |
| Fica na tela depois do `/tv3/token` | O `/tv3/token` não concluiu o pareamento (102, com o desafio errado), ou o tv3ws reiniciou no meio, ou o pop-up é de outro cliente | A trava fecha em 120 s. No fim do pareamento, o log do tv3ws mostra `Closing QRCode popup` ou `Closing PIN popup` |

Dentro dos 120 s, o desafio errado não encerra a tentativa: o mesmo desafio pode ser respondido de
novo. A tentativa pendente fica só na memória do tv3ws, e `docker compose restart tv3ws` a descarta.

### A 44643 recusa o certificado, ou o dispositivo remoto não abre o `wss://`

O certificado do receptor é autoassinado e vale só para `localhost` e `127.0.0.1`.

- **`curl`:** `curl -k`, ou `--cacert .tv30/tls/cert.pem`. Por outro endereço, o nome não confere, e
  só o `-k` resolve.
- **Dispositivo remoto:** confie no certificado nele, ou `TV3WS_WS_TLS=false` no `.env` e
  `docker compose up -d tv3ws`.
- **Outro certificado:** `cert.pem` e `key.pem` em `.tv30/tls`, e recrie a stack.

### A superfície externa fora da 44643

O `/manifest` anuncia a porta de `EDGE_HTTPS_PORT`, que é 44643 por padrão. Com outra porta fixa em
`EDGE_EXT_PUBLISH`, defina o mesmo número em `EDGE_HTTPS_PORT` e recrie a borda. Só o
número, sem porta de host, põe a externa numa porta escolhida pelo Docker, que o `/manifest` não
anuncia.

## Broker

### `errors/<client_id>`

| Sintoma | Causa | O que fazer |
|---|---|---|
| `NO_SCHEMA`, e a mensagem não chega a quem assina | O tópico não tem esquema em `infra/mqtt-broker/plugin/config/schemas.json` | Declare o esquema e reconstrua o broker ([Mensageria (MQTT)](../mensageria/#acrescentar-ou-mudar-um-esquema)). Em desenvolvimento, `SCHEMA_ENFORCE=warn` no `.env` e `docker compose --profile mqtt up -d mqtt-broker` |
| `INVALID_JSON` num payload que parece JSON | O plugin aceita exatamente um texto JSON: sobra depois do valor, NUL, comentário, aspas simples e vírgula sobrando são recusados | Mande só o JSON |
| Texto recusado num tópico de texto (`aop/currentUser`, as camadas) | Um payload que é JSON (`42`, `true`, `{"id":"x"}`) vale como esse valor, e não como texto | Mande o texto sem formar JSON |
| `"truncated":true` | A mensagem tem no máximo 2047 bytes, e um campo foi cortado | O `topic` e o `details` dizem a recusa |
| `�` no payload | Um byte que não formava UTF-8 | Confira a codificação de quem publica |
| A mensagem não chega em `errors/<meu client_id>` | `+`, `#`, `/` e controles do `client_id` viram `_` no tópico | Assine `errors/#` |

## Emissora simulada

| Sintoma | Causa | O que fazer |
|---|---|---|
| Um serviço declarado não aparece no catálogo | A declaração foi recusada pelo esquema, ou quebra uma regra entre arquivos | `docker logs bcast-sim` diz o arquivo e o motivo |
| Nenhum serviço de uma pasta de emissão própria aparece, e o log diz `emission folder in the old format` | A pasta é do formato anterior ao dos arquivos por tabela | Converta-a com `npm run migrate` ([Converter uma pasta do formato anterior](../emissora-simulada/#converter-uma-pasta-do-formato-anterior)) |
| O canal inteiro some do catálogo | Nenhum serviço do canal tem `mainAvOverTheAir` | Ponha `mainAvOverTheAir: true` num serviço do canal |
| No Docker Desktop, uma mudança na pasta de emissão não muda o que o `bcast-sim` serve | O vigia de arquivos deixa de ver as mudanças do bind mount depois de algumas ([bcast-sim#1](https://github.com/multisens/bcast-sim/issues/1)) | `docker restart bcast-sim` |

## Testes

### `test-auth.sh` falha em massa com `{"error":103,...}` logo depois de outra rodada

A última seção da suíte termina com um pareamento sem `/tv3/token`, e o pop-up dele segura a trava de
120 s da camada gráfica. Uma rodada que começa dentro desse prazo recebe 103 ("another authorization
or pairing pop-up is on screen") em todo pedido de autorização, e os casos seguintes falham em
cadeia.

Espere 2 minutos entre as rodadas, ou descarte a trava, que fica só na memória do tv3ws:

```bash
docker compose restart tv3ws
```

## Defeitos conhecidos

Defeitos a corrigir, com o contorno até lá.

| Defeito | Contorno |
|---|---|
| O OpenAPI da superfície externa, na documentação Swagger, diz 44643 em qualquer configuração, e o "Try it out" não chega à borda com outra porta ([Infra#3](https://github.com/multisens/Infra/issues/3)) | Mantenha o padrão, `EDGE_EXT_PUBLISH=44643:44643` |
| O anunciante caído não é percebido: a descoberta para, e a stack continua de pé sem aviso ([TV30#3](https://github.com/multisens/TV30/issues/3)) | `./tv30 status`, e `./tv30 up` o sobe de novo |
| No documento NCL iniciado com um `startTime` já passado, o que depende do fim de um áudio ou vídeo sem duração declarada começa atrasado, e o script NCLua começa do início ([Ginga-NCL4#8](https://github.com/motadv/Ginga-NCL4/issues/8)) | Declare `explicitDur` no descritor do áudio ou do vídeo; para o script, não há contorno |
| A `<media>` com o endereço `http:` ou `https:` completo de um documento NCL fica sem nada na tela, e nenhum erro aparece ([Ginga-NCL4#9](https://github.com/motadv/Ginga-NCL4/issues/9)) | Leve o documento com a aplicação e use o endereço relativo no `src` |
| O certificado do receptor vale só para `localhost` e `127.0.0.1` ([Infra#4](https://github.com/multisens/Infra/issues/4)) | `curl -k`, ou um certificado próprio ([A 44643 recusa o certificado](#a-44643-recusa-o-certificado-ou-o-dispositivo-remoto-não-abre-o-wss)) |

## Inspecionar o estado

```bash
# Redis
docker exec redis redis-cli SMEMBERS users:index
docker exec redis redis-cli HGETALL user:<id>
docker exec redis redis-cli GET session:current-service-id   # vazio = nenhum
docker exec redis redis-cli HGETALL origins:associated
docker exec redis redis-cli HGETALL session:current-app
docker exec redis redis-cli HKEYS services:announced
docker exec redis redis-cli SMEMBERS clients:authorized
docker exec redis redis-cli FCALL_RO tv30_audit 0            # vazio = ok

# MQTT
docker exec mqtt-broker mosquitto_sub -t '#' -v

# Logs
docker logs aop-shell --tail 50
docker logs aop-cc --tail 50
docker logs bcast-sim --tail 50
docker logs tv3ws --tail 50
docker logs mqtt-broker --tail 50
```

O Redis Commander está em `docker port redis 18081`, com usuário `admin` e senha
`tv30-redis-admin`, salvo o `.env`.

| Sintoma | Causa | O que fazer |
|---|---|---|
| O container `redis` reiniciou, e o log diz `commander (pid <n>) died` | O Redis Commander caiu e derrubou o container, que volta sozinho | Nada. Se a linha disser `redis-server`, foi o banco que caiu |
| O login padrão é recusado | O `.env` define outro usuário ou outra senha | `docker exec redis printenv REDIS_COMMANDER_USER REDIS_COMMANDER_PASSWORD`. Depois de mudar o `.env`, `docker compose up -d redis` |
