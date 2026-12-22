---
title: Emissora simulada
description: O bcast-sim, a emissora simulada do testbed - o que ele serve, como se declara um serviço, os serviços de exemplo e o vídeo ao vivo.
---

O `bcast-sim` faz o papel da emissora, fora do receptor. Ele serve, por HTTP, a sinalização da camada
de transporte, os arquivos dos serviços e o vídeo ao vivo. Quem vai buscar e distribui dentro da
plataforma é o `aop-cc`. O que isso representa no mundo real está em
[O que o testbed simula](../o-que-simula/), e o caminho do lado do receptor, em
[Camada de transporte simulada](../camada-de-transporte/).

O `bcast-sim` é só o motor. Os serviços são declarações e arquivos numa pasta de emissão; a que sobe
com o testbed é `bcast-sim/example/`, ou a que `EMISSION_HOST_DIR` indicar no `.env`, montada somente
leitura em `/emission`. Mudar um arquivo dela
recarrega as declarações, sem reiniciar o container; no Docker Desktop, o recarregamento pode parar de
acontecer ([Solução de problemas](../troubleshooting/#emissora-simulada)).

## O que ele serve

Na porta 8082 (`LIVE_PUBLIC_PORT`):

| Rota | O que devolve |
|---|---|
| `/signaling/lls` | a SLT e a BAMT de cada canal RF, em JSON; `?rf=<bsid>`, as de um canal |
| `/signaling/sls/<serviceId>` | o pacote SLS (`multipart/related`): o envelope de metadados e, conforme a declaração, USBD, S-TSID, MPD, BALD e PRRD |
| `/signaling/emission/<serviceId>` | o descritor de emissão de um serviço com carrossel: os fluxos, a ordem e o período de cada objeto |
| `/services/<serviceId>/<caminho>` | um arquivo de `servicos/<serviceId>/arquivos/`; uma pasta declarada como pacote de entrada sai em `multipart/related`, uma parte por arquivo |
| `/live/<streamId>/…` | o fluxo ao vivo: `master.m3u8`, `playlist.m3u8`, `mpd`, `init.mp4` e `seg/<n>.m4s` |

Os fragmentos são JSON, campo a campo com os nomes da norma; só a MPD é XML. A versão de um fragmento
só muda quando o conteúdo muda.

O `aop-cc` busca a LLS a cada `llsCyclePeriod` e, para cada serviço da SLT, o pacote SLS. Num serviço
com carrossel, a SLS e os arquivos chegam pela comporta, que só os entrega depois de passarem no
carrossel ([aop-shell](../aop-shell/#aplicações-de-emissora)). Os tópicos onde a sinalização chega
estão em [Mensageria (MQTT)](../mensageria/#os-tópicos).

## Declarar um serviço

Cada tabela da LLS e cada fragmento da SLS é um arquivo JSON, com a estrutura e os nomes da norma e só
com os campos que são fonte. O que não existe na norma, como o período do carrossel, fica no
`simulacao.json`.

```
canais/<bsid>/
    slt.json                        a SLT: a entrada de cada serviço do canal
    bamt.json                       o agrupamento da BAMT (opcional)
    simulacao.json                  largura de banda e período da LLS (opcional)
servicos/<serviceId>/
    bam.json                        o BAM; obrigatório no serviço de categoria 30, e só nele
    bald.json                       a BALD (opcional)
    stsid.json                      a S-TSID, o carrossel de radiodifusão; obrigatória com Broadcast
    usbd.json                       a USBD (opcional)
    prrd.json                       a PRRD (opcional)
    sg.json                         o Service Guide (opcional)
    mpd.json                        os eventos da MPD (opcional)
    emsg.json                       os eventos inband dos segmentos (opcional)
    simulacao.json                  recepção, ciclos do carrossel e repetição da grade (opcional)
    fluxos/<streamId>.json          declaração de cada fluxo
    segmentos/<streamId>/           segmento de inicialização e segmentos de mídia
    arquivos/                       arquivos das aplicações e ícones
```

- Todo arquivo tem esquema. O que não o satisfaz, ou que quebra uma regra entre arquivos, não é
  servido, e o motivo vai para o log (`docker logs bcast-sim`). Um erro no `slt.json` tira do ar o
  canal inteiro; um erro na pasta de um serviço, só o serviço.
- Um serviço está na SLT de um só canal e tem pelo menos um fluxo; uma MPD junta os fluxos do serviço.
- Os arquivos podem citar as bases `${LIVE_BASE_URL}`, `${SERVICES_BASE_URL}` e
  `${SIGNALING_BASE_URL}`, que o compose define.
- Um arquivo do carrossel com `Content-Type` `multipart/related` é um pacote de entrada: a pasta de
  mesmo nome em `arquivos/` vira o pacote, uma parte por arquivo, com `Content-Location` relativo à
  pasta e `Content-Transfer-Encoding: binary`. A pasta só pode ter arquivos de tipo de mídia
  conhecido.
- Quando o carrossel tem um fluxo com `fileTemplate` em `live/`, a MPD leva o `MPD.BaseURL`
  relativo `/live/`, resolvido contra a comporta; sem ele, o `LIVE_BASE_URL` absoluto.

Um serviço novo é uma pasta nova em `servicos/` e uma entrada no `slt.json` de um canal. O passo a
passo, numa pasta de emissão própria, está em
[Pôr uma app de emissora no ar](../por-app-de-emissora-no-ar/).

### Os campos que o bcast-sim preenche

Um campo derivado escrito num arquivo faz o arquivo ser recusado, mesmo com o valor certo.

| Campo | De onde vem |
|---|---|
| `sltSvcSeqNum`, `LLS_table_version` e a versão de cada fragmento | da mudança de conteúdo |
| `SvcInetUrl` de `urlType` 1, na SLT | da `SIGNALING_BASE_URL`, na configuração `Broadband` |
| `BAM`, na BAMT; `globalServiceId`, no BAM | do `bam.json` de cada serviço; da SLT |
| `serviceId`, na USBD; o `BasePattern` igual ao `MPD.BaseURL` | da SLT; da `LIVE_BASE_URL`, na configuração `Broadband` |
| `Content-Length` e `Transfer-Length`, na S-TSID | do próprio arquivo |
| o `id` de cada evento; `InbandEventStream`, na MPD | da volta do loop e da ordem do evento; do `emsg.json` |
| o contexto de cada aplicação no `appContextIdList` da S-TSID | do `lctTSIRef` da BALD |

No `appContextIdList` se escreve só o contexto que nenhum `lctTSIRef` dá ao fluxo, como o do 1001.

### A simulação

O `simulacao.json` se liga às tabelas pelas chaves delas, e a chave que não existe na tabela é
recusada. Tudo o que não é chave pode ser omitido.

| Onde | Campo | O que é | Padrão |
|---|---|---|---|
| canal, por `bsid` | `bandwidth` | a largura de banda, em MHz | 6 |
| | `llsCyclePeriod` | o período da LLS, em ms | 5000 |
| serviço, por `serviceId` | `mainAvOverTheAir` | se o vídeo principal vem pelo ar | `true` |
| | `receptionQuality` | a qualidade de recepção, de 0 a 100 | 100 |
| | `signalingCyclePeriod` | o período da SLS no carrossel, em ms | 3000 |
| | `cycleEpoch` | o instante de onde se contam as passagens | `2026-01-01T00:00:00Z` |
| | `serviceGuide` | a repetição da grade ([O Service Guide](#o-service-guide)) | todo dia |
| `flows[]`, por `tsi` | `cyclePeriod` | a duração de um loop do fluxo, em ms | 10000; 1000 com `fileTemplate` |
| `flows[].files[]`, por `contentLocation` | `order` | a posição do arquivo no loop | a do `stsid.json` |
| | `lastModified` | a data de modificação do arquivo | `cycleEpoch` |

### O Service Guide

O `sg.json` traz os programas do serviço (`Content`) e quando cada um passa (`Schedule`), com os nomes da
ATSC A/332, 5.2.2, e a extensão da ABNT NBR 25602, Anexo D. O 1002 é o exemplo:

```json
{
    "Content": [
        {
            "key": "jornal",
            "Name": [{ "text": "Jornal", "xml:lang": "pt-BR" }],
            "Description": [{ "text": "As notícias do dia", "xml:lang": "pt-BR" }]
        }
    ],
    "Schedule": [
        {
            "content": "jornal",
            "PresentationWindow": [
                { "startTime": "2026-12-22T19:00:00-03:00", "endTime": "2026-12-22T20:00:00-03:00" }
            ]
        }
    ]
}
```

- A `key` é local: liga o `Schedule` ao `Content` e entra no `id` dos dois fragmentos.
- O fragmento `Service` é montado da SLT; `Service.Name` e `Service.Description` podem ser escritos no
  `sg.json`. Os `id`, as referências, a `version`, o `validFrom` e o `validTo` são derivados.
- As janelas têm data, hora e fuso, e não se sobrepõem no serviço.
- `initialMediaURL` e `broadcasterApplicationDeepLinkURL`, em `PrivateExt.tv30ContentExtension`, não vão
  no mesmo programa.

A grade se repete todo dia, qualquer que seja a data escrita, e o guia mostra o dia corrente e o
seguinte. No `serviceGuide` do `simulacao.json`:

| Campo | O que é | Padrão |
|---|---|---|
| `repeat` | se a grade se repete; com `false`, valem só as datas escritas | `true` |
| `periodDays` | de quantos em quantos dias; 7 para uma grade semanal | 1 |
| `horizonDays` | quantos dias o guia mostra, a partir do corrente | 2 |

O guia ainda não chega ao receptor: hoje só sai na [exportação](#exportar-o-que-o-receptor-recebe).

### Os eventos do fluxo

O serviço pode levar eventos no fluxo DASH (ISO/IEC 23009-1, 5.10), que chegam à aplicação no instante
declarado ([Eventos de mídia na aplicação](../aop-shell/#eventos-de-mídia-na-aplicação)). Há dois
caminhos, e o resultado na aplicação é o mesmo:

| Arquivo | Por onde o evento vai | Quando o receptor o conhece |
|---|---|---|
| `mpd.json` | escrito na MPD, no `EventStream` | ao buscar a MPD |
| `emsg.json` | *inband*: dentro do segmento de áudio, na caixa `emsg` | ao baixar o segmento |

Cada evento é declarado num só dos dois; nos dois, a aplicação o recebe duas vezes. Um serviço pode
usar os dois arquivos, para eventos diferentes, como o 1001:

```json title="mpd.json"
{
    "Period": [
        {
            "EventStream": [
                {
                    "schemeIdUri": "urn:example:message",
                    "value": "mpd",
                    "timescale": 1000,
                    "Event": [
                        { "presentationTime": 4000, "duration": 6000, "text": "Evento da MPD, aos 4 s do loop" }
                    ]
                }
            ]
        }
    ]
}
```

```json title="emsg.json"
{
    "emsg": [
        {
            "scheme_id_uri": "urn:example:message",
            "value": "inband",
            "timescale": 1000,
            "presentation_time": 20000,
            "event_duration": 6000,
            "message_data": "Evento inband, aos 20 s do loop"
        }
    ]
}
```

- O tempo se conta do início do loop, em unidades do `timescale`, e o evento se repete a cada volta. Um
  tempo além do fim do loop é recusado.
- Os eventos não vão todos de uma vez. O da MPD entra nela quando o segmento de vídeo em que ele começa
  fica disponível, e sai quando esse segmento deixa a janela ao vivo; o *inband* vai no segmento de áudio
  em que começa. Eventos do mesmo segmento vão juntos.
- Com eventos, todos os fluxos do serviço têm loop da mesma duração.
- O esquema `urn:sbtvd:event:editing:2025` é o dos comandos de edição NCL (ABNT NBR 25608, A.3.22.2), que
  vão para a plataforma, e não para a aplicação. O 1004 traz dois, que mudam a cor da legenda.

## Conferir uma pasta de emissão

O `bcast-sim` confere uma pasta de emissão sem subir o testbed, com as mesmas regras que aplica ao
carregá-la, as de cada arquivo e as entre arquivos. Precisa do Node:

```sh
cd bcast-sim
npm install
npm run validate -- <pasta de emissão>
```

Cada recusa sai com o arquivo e o motivo, seguida dos canais, serviços e fluxos aceitos. Com alguma
recusa, o comando termina com código 1.

O esquema de cada arquivo também está em JSON Schema, em `bcast-sim/schemas/`, com a descrição de
cada campo. Num editor que o aceite, ele completa os nomes dos campos, marca o campo desconhecido ou
derivado e mostra a descrição. No VS Code, nas configurações do projeto que tem a pasta de emissão
(`.vscode/settings.json`):

```json
{
    "json.schemas": [
        { "fileMatch": ["**/canais/*/slt.json"], "url": "https://raw.githubusercontent.com/multisens/bcast-sim/main/schemas/slt.schema.json" },
        { "fileMatch": ["**/canais/*/bamt.json"], "url": "https://raw.githubusercontent.com/multisens/bcast-sim/main/schemas/bamt.schema.json" },
        { "fileMatch": ["**/canais/*/simulacao.json"], "url": "https://raw.githubusercontent.com/multisens/bcast-sim/main/schemas/simulacao-canal.schema.json" },
        { "fileMatch": ["**/servicos/*/bam.json"], "url": "https://raw.githubusercontent.com/multisens/bcast-sim/main/schemas/bam.schema.json" },
        { "fileMatch": ["**/servicos/*/bald.json"], "url": "https://raw.githubusercontent.com/multisens/bcast-sim/main/schemas/bald.schema.json" },
        { "fileMatch": ["**/servicos/*/stsid.json"], "url": "https://raw.githubusercontent.com/multisens/bcast-sim/main/schemas/stsid.schema.json" },
        { "fileMatch": ["**/servicos/*/usbd.json"], "url": "https://raw.githubusercontent.com/multisens/bcast-sim/main/schemas/usbd.schema.json" },
        { "fileMatch": ["**/servicos/*/prrd.json"], "url": "https://raw.githubusercontent.com/multisens/bcast-sim/main/schemas/prrd.schema.json" },
        { "fileMatch": ["**/servicos/*/sg.json"], "url": "https://raw.githubusercontent.com/multisens/bcast-sim/main/schemas/sg.schema.json" },
        { "fileMatch": ["**/servicos/*/mpd.json"], "url": "https://raw.githubusercontent.com/multisens/bcast-sim/main/schemas/mpd.schema.json" },
        { "fileMatch": ["**/servicos/*/emsg.json"], "url": "https://raw.githubusercontent.com/multisens/bcast-sim/main/schemas/emsg.schema.json" },
        { "fileMatch": ["**/servicos/*/simulacao.json"], "url": "https://raw.githubusercontent.com/multisens/bcast-sim/main/schemas/simulacao-servico.schema.json" },
        { "fileMatch": ["**/servicos/*/fluxos/*.json"], "url": "https://raw.githubusercontent.com/multisens/bcast-sim/main/schemas/fluxo.schema.json" }
    ]
}
```

A associação é pelo caminho do arquivo, e não por um campo `$schema` na declaração: o `bcast-sim`
recusa campo desconhecido. O esquema não traz as regras entre arquivos, que só o `npm run validate`
confere. Todo arquivo `.json` em `fluxos/` é lido como declaração de fluxo; outros dados do serviço
ficam fora dessa pasta.

## Exportar o que o receptor recebe

Um comando grava, numa pasta nova, as tabelas e os fragmentos completos, com os campos derivados, o
descritor de emissão e o Service Guide, todos do instante em que ele roda:

```sh
npm run export-emission -- <pasta de emissão> <pasta nova>
```

As bases das URLs são as do compose, ou as das variáveis `LIVE_BASE_URL`, `SERVICES_BASE_URL` e
`SIGNALING_BASE_URL`.

## Converter uma pasta do formato anterior

Uma pasta com `canais/<bsid>.json` e `servico.json` é do formato anterior e é recusada inteira. O comando
grava uma pasta nova no formato atual e não toca na antiga:

```sh
npm run migrate -- <pasta antiga> <pasta nova>
```

O que não tem lugar no formato novo sai numa linha `check:`. Depois, confira a pasta nova com o
`npm run validate` e aponte o `EMISSION_HOST_DIR` para ela.

## Os serviços de exemplo

Todos no canal 10:

| Serviço | Entrega | Aplicação |
|---|---|---|
| 1001 | `Broadband`: o fluxo vem direto do `bcast-sim` | `AUTOSTART` por `bbandEntryPointUrl`, servida pela comporta na origem `bb-<h>`; mostra os eventos de mídia que recebe |
| 1002 | `Broadcast`: o fluxo e a aplicação passam pelo carrossel | `AUTOSTART` num pacote de entrada (`app.pkg`), na origem `ctx-<h>`; `aviso.txt` vence antes da passagem seguinte |
| 1003 | `Broadcast` | `STORED_AUTOSTART`: lançada quando o Application Context Cache a tem completa, e servida dele quando o carrossel não a oferece |
| 1004 | `Broadcast`, com o vídeo do 1002 | Aplicação NCL (`TV30-Ginga-NCL`) `AUTOSTART` num pacote de entrada (`app.pkg`), com o documento `main.ncl`, na origem `ctx-<h>` |

A aplicação NCL do 1004 responde às teclas coloridas, que no teclado são F1 a F4:

| Tecla | O que faz |
|---|---|
| Vermelha (F1) | Esconde a legenda |
| Verde (F2) | Mostra a legenda e sobe para 8 a intensidade do vento |
| Amarela (F3) | Para o painel no dispositivo remoto e o vento |
| Azul (F4) | Inicia o painel `remote` num dispositivo remoto da classe `ncl-360-vr` e o efeito de vento (`<effect>` `WindType`, intensidade 5) nos renderizadores de efeitos sensoriais |

O painel remoto só é apresentado se houver um dispositivo `ncl-360-vr` registrado, e o vento, se
houver um renderizador do tipo `WindType`, local ou remoto.

## O vídeo

Cada fluxo é um vídeo pré-gravado, repetido em loop como se fosse ao vivo. Toda resposta é função da
declaração do fluxo e do relógio: a janela ao vivo avança sozinha, sem estado guardado. O mesmo fluxo
sai em HLS (fMP4) e em DASH, com a mesma linha de tempo.

- Antes do primeiro segmento, as rotas da janela respondem 503 com `Retry-After`, e o pacote SLS
  também responde 503. Um segmento fora da janela recebe 404.
- A MPD lista os segmentos disponíveis de cada fluxo e por isso muda a cada segmento novo.
- **Trocar os segmentos de um fluxo exige um `availabilityStartTime` novo.** Sem ele, a declaração
  anterior continua valendo, e o motivo vai para o log.

Os segmentos dos exemplos estão no repositório. Para gerar outros, a ferramenta de preparação recorta
um arquivo de vídeo em segmentos fMP4 de duração exata, um fluxo por componente, e escreve as
declarações; precisa do `ffmpeg` e do `ffprobe`:

```sh
cd bcast-sim
npm run prepare-content -- --source <arquivo> --services-dir example/servicos --service-id <id> \
    --video-stream-id <id>-video --audio-stream-id <id>-audio
```

As opções, com o valor padrão:

| Opção | O que é |
|---|---|
| `--source` | O arquivo de origem, com vídeo e áudio |
| `--services-dir` | A pasta `servicos/` de uma pasta de emissão |
| `--service-id`, `--video-stream-id`, `--audio-stream-id` | O serviço e os ids dos dois fluxos |
| `--segment-duration` | A duração desejada do segmento, em segundos (4) |
| `--max-lap-duration` | O teto da duração do loop, em segundos |
| `--availability-start` | O início da linha de tempo, em ISO 8601 (o instante corrente) |
| `--window-size` | Os segmentos da janela ao vivo (5) |
| `--video-encoder`, `--video-bitrate` | O codificador e a taxa do vídeo (`libx264`, `2M`) |
| `--audio-encoder`, `--audio-bitrate`, `--audio-frame-size` | O codificador, a taxa e o tamanho de quadro do áudio (`aac`, `128k`, 1024) |

O loop é o maior múltiplo da unidade comum às durações de quadro do vídeo e do áudio que cabe na
origem. Cada componente recebe a duração de segmento mais próxima de `--segment-duration` que divide
o loop. A ferramenta confere o resultado com as mesmas checagens do simulador ao vivo e não escreve
declaração nenhuma se alguma falhar.

`scripts/make-example.sh [1001|1002]` refaz os fluxos sintéticos dos exemplos: barras de cor com o
número do serviço e um contador de quadros, e um bipe a cada segundo.

## Desenvolver e testar

- Os testes (`npm test` e `npx tsc --noEmit`, em `bcast-sim/`): [Como testar](../como-testar/).
- Mudou um esquema da pasta de emissão: `npm run export-schemas` regrava `schemas/`; um teste falha se os
  arquivos ficarem desatualizados.

As variáveis de ambiente, conferidas na partida:

| Variável | O que é |
|---|---|
| `PORT` | A porta HTTP |
| `EMISSION_DIR` | A pasta de emissão, com `canais/` e `servicos/` |
| `LIVE_BASE_URL` | A base do vídeo ao vivo, como os reprodutores a alcançam; é o `MPD.BaseURL` |
| `SERVICES_BASE_URL` | A base dos arquivos dos serviços, como a plataforma a alcança; é a base do descritor de emissão |
| `SIGNALING_BASE_URL` | A base da sinalização, como a plataforma a alcança |
| `LOG_LEVEL` | `ERROR`, `INFO` (padrão) ou `DEBUG` |

As três bases são absolutas e terminam em `/`. O caminho de cada uma é onde as rotas dela são
montadas, e os três caminhos são distintos. Uma declaração que cite outra variável além das três é
recusada.

As partes do código:

| Parte | Onde | Roda |
|---|---|---|
| Rotas da sinalização | `src/api/signaling`, `src/modules/emission` | no serviço |
| Arquivos dos serviços | `src/api/services` | no serviço |
| Simulador ao vivo | `src/api/live`, `src/modules/streams` | no serviço |
| Ferramenta de preparação | `src/prepare` | na linha de comando, uma vez por arquivo de origem |
| Conferência da pasta e JSON Schema | `src/validate` | na linha de comando |
| Exportação e conversão da pasta | `src/export`, `src/migrate` | na linha de comando |
| Leitura de ISO BMFF e checagens do fluxo | `src/media` | no simulador e na ferramenta |
