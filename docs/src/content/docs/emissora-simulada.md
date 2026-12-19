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

```
canais/<bsid>.json                  canal RF: largura de banda, agrupamento da BAMT e serviços
servicos/<serviceId>/
    servico.json                    entrada da SLT, BAM e entrega
    aplicacao.json                  as aplicações da BALD (opcional)
    carrossel.json                  o carrossel de radiodifusão (opcional)
    privacidade.json                a PRRD (opcional)
    fluxos/<streamId>.json          declaração de cada fluxo
    segmentos/<streamId>/           segmento de inicialização e segmentos de mídia
    arquivos/                       arquivos das aplicações e ícones
```

- Toda declaração tem esquema. A que não o satisfaz, ou que quebra uma regra entre arquivos, não é
  servida, e o motivo vai para o log (`docker logs bcast-sim`).
- Um serviço pertence a um só canal e tem pelo menos um fluxo; uma MPD junta os fluxos do serviço.
- As declarações podem citar as bases `${LIVE_BASE_URL}`, `${SERVICES_BASE_URL}` e
  `${SIGNALING_BASE_URL}`, que o compose define.
- Um arquivo do carrossel com `contentType` `multipart/related` é um pacote de entrada: a pasta de
  mesmo nome em `arquivos/` vira o pacote, uma parte por arquivo, com `Content-Location` relativo à
  pasta e `Content-Transfer-Encoding: binary`. A pasta só pode ter arquivos de tipo de mídia
  conhecido.
- Na S-TSID, o `appContextIdList` de um fluxo leva também o `appContextId` de cada pacote de entrada
  cujo `lctTSIRef` lista esse fluxo.
- Quando o carrossel tem um fluxo com `fileTemplate` em `live/`, a MPD leva o `MPD.BaseURL`
  relativo `/live/`, resolvido contra a comporta; sem ele, o `LIVE_BASE_URL` absoluto.

Um serviço novo é uma pasta nova em `servicos/` e o `serviceId` na lista `services` de um canal. O
passo a passo, numa pasta de emissão própria, está em
[Pôr uma app de emissora no ar](../por-app-de-emissora-no-ar/).

## Conferir uma pasta de emissão

O `bcast-sim` confere uma pasta de emissão sem subir o testbed, com as mesmas regras que aplica ao
carregá-la, as de cada declaração e as entre arquivos. Precisa do Node:

```sh
cd bcast-sim
npm install
npm run validate -- <pasta de emissão>
```

Cada recusa sai com o arquivo e o motivo, seguida dos canais, serviços e fluxos aceitos. Com alguma
recusa, o comando termina com código 1.

O esquema de cada declaração também está em JSON Schema, em `bcast-sim/schemas/`, com a descrição de
cada campo. Num editor que o aceite, ele completa os nomes dos campos, marca o campo desconhecido e
mostra a descrição. No VS Code, nas configurações do projeto que tem a pasta de emissão
(`.vscode/settings.json`):

```json
{
    "json.schemas": [
        { "fileMatch": ["**/canais/*.json"], "url": "https://raw.githubusercontent.com/multisens/bcast-sim/main/schemas/canal.schema.json" },
        { "fileMatch": ["**/servicos/*/servico.json"], "url": "https://raw.githubusercontent.com/multisens/bcast-sim/main/schemas/servico.schema.json" },
        { "fileMatch": ["**/servicos/*/aplicacao.json"], "url": "https://raw.githubusercontent.com/multisens/bcast-sim/main/schemas/aplicacao.schema.json" },
        { "fileMatch": ["**/servicos/*/carrossel.json"], "url": "https://raw.githubusercontent.com/multisens/bcast-sim/main/schemas/carrossel.schema.json" },
        { "fileMatch": ["**/servicos/*/privacidade.json"], "url": "https://raw.githubusercontent.com/multisens/bcast-sim/main/schemas/privacidade.schema.json" },
        { "fileMatch": ["**/servicos/*/fluxos/*.json"], "url": "https://raw.githubusercontent.com/multisens/bcast-sim/main/schemas/fluxo.schema.json" }
    ]
}
```

A associação é pelo caminho do arquivo, e não por um campo `$schema` na declaração: o `bcast-sim`
recusa campo desconhecido. O esquema não traz as regras entre arquivos, que só o `npm run validate`
confere. Todo arquivo `.json` em `fluxos/` é lido como declaração de fluxo; outros dados do serviço
ficam fora dessa pasta.

## Os serviços de exemplo

Todos no canal 10:

| Serviço | Entrega | Aplicação |
|---|---|---|
| 1001 | `Broadband`: o fluxo vem direto do `bcast-sim` | `AUTOSTART` por `bbandEntryPointUrl`, servida pela comporta na origem `bb-<h>` |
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

Os eventos de fluxo (`video/event`, repassados à aplicação como `stream_event`) não têm publicador: o
`bcast-sim` ainda não os gera.

## Desenvolver e testar

- Os testes (`npm test` e `npx tsc --noEmit`, em `bcast-sim/`): [Como testar](../como-testar/).
- Mudou um esquema de declaração: `npm run export-schemas` regrava `schemas/`; um teste falha se os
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
| Leitura de ISO BMFF e checagens do fluxo | `src/media` | no simulador e na ferramenta |
