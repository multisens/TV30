---
title: aop-cc
description: O componente aop-cc, o núcleo comum da plataforma - a aquisição da sinalização, a comporta de objetos, o cache de aplicações, o gerente das bases privadas, o gerente de ciclo de vida, as capacidades da plataforma, o gestor de efeitos sensoriais e o Remote Device Manager do Ginga-NCL; como recebe as chamadas, o que troca com o resto do testbed e o que ele define onde a norma deixa em aberto.
---

O `aop-cc` é o lado do receptor da camada de transporte e reúne outros componentes do núcleo comum
da plataforma:

- **Aquisição.** Busca no `bcast-sim` a LLS e a SLS de cada serviço e as distribui na mensageria.
  Da SLT e da BAMT, a cada varredura, calcula o Application Catalog (8.2) e o grava no Redis, com a
  ordem e o agrupamento dos cartões, que a casca só mostra. Do serviço sintonizado, publica a mídia
  que o reprodutor toca e serve a MPD.
  Da BALD e da S-TSID de cada serviço, grava no Redis o que o `tv3ws` consulta no acesso aos arquivos
  da aplicação (C.6.4.7): o `appContextId` de cada `appId` e os arquivos de cada contexto.
- **Comporta.** Entrega os objetos de radiodifusão do serviço sintonizado só quando o carrossel os
  teria entregado, e serve cada aplicação de emissora na origem dela.
- **Cache de aplicações.** Guarda no Redis os arquivos das aplicações `STORED_*`.
- **Gerente das bases privadas.** Mantém no Redis as bases privadas de cada serviço (7.11) e executa os
  comandos de edição que chegam no fluxo DASH (A.3.22.2).
- **Gerente de ciclo de vida.** Decide, pela BALD e pelas bases privadas, que aplicação fica na camada de gráficos.
- **Capacidades da plataforma.** Grava no Redis os atributos da 7.7 que a configuração dá e a
  memória não volátil disponível no contexto de serviço corrente, calculada da quota e do uso do
  cache; o `/manifest` da borda tira dali os cabeçalhos `Device-*`.
- **Gestor de efeitos sensoriais.** Mantém no Redis o registro dos renderizadores de efeitos
  sensoriais, locais e remotos, que as APIs de efeitos sensoriais do `tv3ws` (C.6.16) leem, e leva a
  cada renderizador o controle pedido por elas e os `<effect>` das aplicações NCL.
- **Remote Device Manager do Ginga-NCL.** Dá ao motor Ginga-NCL os dispositivos remotos disponíveis
  de cada classe e faz a ponte entre as cópias de nó do documento e o dispositivo de cada uma
  (A.3.20).

A mesma imagem traz o `sensory-effect-renderer-sim`, um renderizador local simulado, que sobe sob
demanda em container próprio ([Renderizador simulado](#renderizador-simulado)).

Como a aquisição, a comporta, o cache e o ciclo de vida se encadeiam, para experimentar, está em
[Camada de transporte simulada](../camada-de-transporte/). Quais peças da norma estão
implementadas está no mapa de [Escopo, limites e decisões](../escopo/#o-escopo-no-mapa).

## Como recebe as chamadas

A comporta, na porta 8081 (`OBJECT_PROXY_PUBLIC_PORT`), é a única porta do `aop-cc` fora do
container. Ela não tem API da norma, e a borda não passa por ela. As famílias de serviço e de
aplicação atendem `GET` e `HEAD`, e a de aplicação também `OPTIONS`; outro método recebe 405. A de
banda larga repassa qualquer método. O corpo de um erro diz o motivo, em texto.

**Família de serviço**, `/svc/<serviceId>/<caminho>`, em qualquer host que não seja uma origem de
aplicação:

| Pedido | Resposta |
|---|---|
| `sls`, depois da primeira passagem do canal de sinalização | 200, o pacote SLS, com `Last-Modified` no fim da última passagem |
| `sls` antes dela, ou um serviço sem descritor de emissão | 404 |
| um serviço que não é o sintonizado | 404 |
| antes da S-TSID do serviço | 503 |
| um arquivo da S-TSID | 200 enquanto disponível; 404 antes da passagem e depois do vencimento |
| um caminho do `fileTemplate` de um fluxo | o `bcast-sim` decide: 200 ou o 404 dele |
| um caminho que só o `BasePattern` de unicast da USBD casa | repassado ao `bcast-sim`, com os cabeçalhos dele |
| qualquer outro | 404, sem pedido ao `bcast-sim` |

**MPD**, `/dash/<serviceId>/mpd`, em qualquer host que não seja uma origem de aplicação: a MPD do
serviço sintonizado, como a SLS a trouxe, com cada `BaseURL` terminado em `/` e o `BaseURL` relativo
da MPD posto depois de `/svc/<serviceId>` da comporta; em `application/dash+xml`, sem cache e a
qualquer origem. Outro serviço, ou um serviço sem MPD, recebe 404.

**Família de aplicação**, qualquer caminho em `ctx-<h>.<APPS_DOMAIN>:8081`: um arquivo da S-TSID do
serviço sintonizado, ou uma parte de um pacote de entrada dele, cujo `appContextIdList` tem o
`appContextId` de hash `<h>`. Uma parte segue a disponibilidade do pacote. Quando o carrossel não
oferece o arquivo, a comporta o serve do cache, se ele estiver lá. O ponto de entrada de uma aplicação
NCL que o serviço editou é o documento guardado na base privada dela, também na família de banda larga.

**Família de banda larga**, qualquer caminho em `bb-<h>.<APPS_DOMAIN>:8081`: repassado ao esquema e
ao host do `bbandEntryPointUrl` do mesmo `appContextId`, na BALD do serviço sintonizado, com o
método, o caminho, a consulta, o corpo e os cabeçalhos do pedido, menos os de conexão e o
`Accept-Encoding`. A resposta leva o status e os cabeçalhos do servidor; um redirecionamento vai ao
navegador, sem ser seguido. O `HEAD` é buscado como `GET`, para o `Content-Length` contar a ponte.
Sem essa entrada, 404.

**Ponte**, `/.tv30/bridge.js`, nas famílias de aplicação e de banda larga. Todo documento HTML que
elas servem com 200 leva a ponte antes de `</head>`; sem `</head>`, antes de `<body`; sem os dois, no
fim. Quando o corpo muda, o `ETag` do servidor de banda larga é retirado.

**Player NCL**, `/.tv30/ncl-player/`, nas famílias de aplicação e de banda larga, por `GET` e `HEAD`:
o Player do motor Ginga-NCL, repassado do `NCL_PLAYER_URL` com o resto do caminho e a consulta, e
com a ponte na sua página. É a página que a camada de gráficos carrega para uma aplicação NCL.

As respostas de radiodifusão levam o `Content-Type` da S-TSID (ou da parte), `Last-Modified` do
descritor de emissão, `Expires` pelo `maxExpiresDelta` e `Access-Control-Allow-Origin: *`. Um
`If-Modified-Since` igual ou posterior ao `Last-Modified` recebe 304. Falha do `bcast-sim` num objeto
declarado: 502, no log. Um `OPTIONS` na família de aplicação é a pré-verificação CORS: 204, com
`Access-Control-Allow-Origin: *`, `Access-Control-Allow-Methods: GET, HEAD` e
`Access-Control-Allow-Headers` igual ao `Access-Control-Request-Headers` do pedido.

O cache tem rotas próprias, numa porta que só o próprio container alcança: `GET /app/<appContextId>`
diz se a aplicação está completa, com os arquivos que tem e os que faltam, e `GET /app/<appContextId>/<caminho>` devolve o arquivo.

## O que troca com o resto do testbed

| Canal | Assina, lê ou busca | Publica, grava ou serve |
|---|---|---|
| HTTP | a sinalização e os arquivos do `bcast-sim`; o servidor de cada aplicação de banda larga | a comporta, ao navegador e ao reprodutor de vídeo |
| mensageria | a sintonia; a LLS, a SLS e o descritor de emissão de cada serviço; os eventos de objeto; os comandos de edição do fluxo; os pedidos de início e de encerramento da aplicação; os avisos de registro, os eventos `remote-device` e as mensagens dos dispositivos, repassados pelo `tv3ws`; o resultado de cada comando de edição, o inventário de nós, as ações sobre as cópias e os valores das propriedades delas, do motor Ginga-NCL; as ações sobre os `<effect>`, do motor Ginga-NCL; o registro e as transições de cada renderizador local; os pedidos de controle da C.6.16.3 | a LLS, a SLS, o descritor de emissão e a marca de varredura; os serviços do catálogo; a mídia do serviço sintonizado; os eventos de objeto; o estado da aplicação, a aplicação da camada de gráficos e as aplicações `PRESENT`; a mudança das bases privadas; os comandos de edição, ao motor Ginga-NCL; os pedidos aos renderizadores e a resposta a cada pedido de controle; a mudança do registro de renderizadores; as mensagens aos dispositivos das outras classes; a lista de dispositivos de cada classe e os relatos das cópias, ao motor Ginga-NCL |
| armazenamento | os arquivos do cache; os registros de dispositivo remoto; a aplicação em execução, para o `appId` das mensagens ao renderizador remoto | o Application Catalog, em `services:announced`; a origem da aplicação no ar em `origins:associated` e a aplicação em `session:current-app`; os arquivos do cache, em `cache:meta:*` e `cache:body:*`; as bases privadas e os documentos editados, em `private-base:*`; o total da memória, em `memory:total`; o `appContextId` de cada `appId` e os arquivos de cada contexto de cada serviço, em `app:contexts:*` e `app:files:*`; as capacidades da plataforma, em `platform:capabilities`; os renderizadores, em `sensory-effect-renderer:*` |

Toda escrita no Redis passa pelas funções da biblioteca `tv30`, que conferem o esquema. Os tópicos
estão em [Mensageria (MQTT)](../mensageria/#os-tópicos), e as famílias de chave, em
[Modelo de dados Redis](../modelo-redis/#as-famílias-de-chave).

## O que o aop-cc define

Valores e escolhas onde a norma deixa a decisão ao receptor ou não trata o caso.

### Aquisição

| Caso | O que o `aop-cc` faz |
|---|---|
| Intervalo da varredura | O menor `llsCyclePeriod` entre os canais RF; 5 s antes da primeira varredura e depois de uma que falhou |
| Falha do `bcast-sim` | Nada é publicado nem limpo: a plataforma fica com o que já tinha |
| Fragmento que não é JSON, ou MPD que não é XML bem formado | Não é publicado |
| Mensagem recusada pelo esquema do broker | Vai para o log e só é publicada de novo quando a versão mudar |
| Reinício | Tudo é publicado de novo; um tópico retido que a sinalização não declara mais é limpo na varredura seguinte |

### Comporta

| Caso | O que a comporta faz |
|---|---|
| Sintonia no meio de uma passagem | A passagem não conta: o objeto espera a seguinte |
| Troca de sintonia | Não gera `expired` para os objetos do serviço deixado |
| Origem de cada aplicação | `ctx-<h>` para radiodifusão e `bb-<h>` para banda larga, `<h>` os 16 primeiros dígitos hexadecimais do SHA-256 do `appContextId` |
| Aplicação de banda larga | Repassada pela comporta, na origem `bb-<h>`, e não aberta no endereço do servidor |

### Cache

| Caso | O que o cache faz |
|---|---|
| Quota por contexto de serviço DTV | `CACHE_QUOTA_BYTES`, 112 MB por padrão; o objeto que a passaria não é guardado |
| Total | `CACHE_TOTAL_BYTES`, 500 MB por padrão, do cache, das aplicações persistidas e dos dados privados; passado o total, saem nesta ordem, pelo último acesso mais antigo, o cache de um contexto de serviço, uma aplicação persistida e os dados privados de um perfil num serviço, exceto o contexto que está sendo gravado |
| Último acesso | Toda leitura conta como acesso |

Os valores padrão são os do perfil de receptor 4K@60.

### Bases privadas

| Caso | O que o gerente faz |
|---|---|
| Bases de um serviço | A padrão, com o `globalServiceId`, e uma por `appContextId`; um `baseId` que não seja um desses é recusado |
| Alcance da base padrão | Um comando com o `baseId` dela alcança as aplicações das bases abertas aninhadas nela |
| Instante do comando | O `eventTime`, contado a partir do `currentTime` do tocador; a troca de serviço descarta os que esperam |
| Base ativa | As aplicações da base ativa, e das abertas sob a base padrão ativa, podem ser lançadas |
| `documentId` | O `appId` (Tabela A.39) ou o `id` do `<ncl>`, lido do documento; um que não esteja nas bases do comando é recusado |
| `startDocument` com `interfaceId` | A aplicação abre, e o documento recomeça pela interface |
| `addDocument` de documento fora da BALD | Entra nos arquivos da aplicação NCL no ar, ou da próxima a ir ao ar, até a base fechar ou a aplicação sair dela; não inicia sozinho |
| `startTime` já passado | A aplicação abre, e o documento recomeça no ponto em que estaria agora |
| `location` | Só a memória interna; `extMem` é recusado |
| Partida | Fecha as bases que ficaram abertas |

### Ciclo de vida

| Caso | O que o gerente faz |
|---|---|
| Várias entradas `AUTOSTART` ao mesmo tempo | Lança a última da BALD |
| Aplicação encerrada pelo espectador | Não volta enquanto o `controlCode` da entrada for o mesmo |
| Troca de serviço | Encerra a aplicação no ar |
| Troca de aplicação | O fim da que sai é publicado antes do início da que entra |
| Partida | Limpa `origins:associated` e `session:current-app` |
| Tipo de aplicação | `TV30-Ginga-HTML5` abre o ponto de entrada na camada de gráficos; `TV30-Ginga-NCL` abre o Player do motor Ginga-NCL na origem da aplicação, com o serviço dela, e o motor executa o documento |

### Efeitos sensoriais

| Caso | O que o gestor faz |
|---|---|
| Renderizador remoto | É o dispositivo da classe `sensory-effect` registrado pela C.6.15, na versão 2.0 ou na 100.0. Ao conectar, o gestor pede as capacidades de cada tipo (Tabela A.43). Na 100.0, o gestor fala com ele numa sessão de comunicação própria: a sessão suspensa, encerrada ou recusada dá erro 200 aos comandos em espera, e o renderizador que o dispositivo bloqueia sai da lista até o registro ser removido ou trocar de classe |
| Renderizador local | É o que se registra em `aop/sensory-effect-renderers/<driverId>/registration`. Sai com o registro vazio, que é também a última vontade dele no broker |
| Nomes de tipo | No registro, `SprayingType` e `FogType` (Tabela A.41) viram `SprayingEffect` e `FogEffect` (Tabela C.81). Nas mensagens ao renderizador remoto (Tabelas A.42 e A.43), os tipos têm os nomes da A.3.19, seja qual for o nome com que o dispositivo se registrou |
| `preparationTime` | Chega em segundos do renderizador remoto (Tabela A.45) e é guardado em ms (Tabela C.81); o local já o informa em ms |
| Estado | Começa em `stopped` e muda com as transições da Tabela A.33: na preparação, `starts` dá `preparing` e `stops` dá `prepared`; na apresentação, `starts` e `resumes` dão `playing`, `stops` e `aborts` dão `stopped`, e `pauses` dá `prepared`, porque a Tabela C.81 não tem estado de pausa. A ação `set` não muda o estado |
| Comando ao renderizador local | Vai no vocabulário da Tabela C.83, com um `nodeId` do efeito, mantido até o efeito parar. A primeira transição com esse `nodeId` responde o pedido |
| Comando ao renderizador remoto | Vai nas mensagens da A.4.8.2, com um `nodeId` do efeito, mantido até o efeito parar, e o `appId` da aplicação em execução, omitido quando nenhuma está em execução. No primeiro comando do efeito, a Tabela A.42 vai antes, com as propriedades do comando. Cada propriedade de `set`, ou de um comando posterior, vai numa atribuição da Tabela A.32 (`eventType` `attribution`, `label` com o nome da propriedade, `value` com o valor), antes da ação. A ação vai na Tabela A.32: `prepare` como `start` do evento `preparation`; `start`, `pause`, `resume` e `stop` como a ação de mesmo nome do evento `presentation`; `set` não tem ação. A transição que responde à última dessas mensagens responde o pedido |
| Erro 200 | O pedido não recebe todas as transições em 5 s, o renderizador remoto está desconectado, outro pedido do mesmo efeito espera resposta, um `<effect>` de aplicação NCL está em curso no mesmo tipo do renderizador ou o `set` ao renderizador remoto vem sem propriedades |
| `<effect>` do NCL | O motor publica cada ação sobre o elemento em `aop/<sid>/<appId>/doc/effects`. O gestor a leva a todos os renderizadores conectados que apresentam o tipo e estão na posição do efeito, menos os ocupados nesse tipo por um pedido da C.6.16.3, com o `id` do elemento como `nodeId`. Ao renderizador remoto, a Tabela A.42 vai quando ele entra no efeito, seguida do início da preparação; a ação `abort` do motor vai como `abort` da Tabela A.32, e ao renderizador local como `stop`. Cada propriedade alterada por `set` vai numa atribuição da Tabela A.32, ou num `set` ao renderizador local |
| Estado do `<effect>` | É o do documento: o motor não espera as transições dos renderizadores (Tabela A.33), que só mudam o estado de cada um no registro. O renderizador que aborta sai do efeito até ele parar; o que passa a poder apresentá-lo durante o efeito (conecta, registra-se ou fica livre de um pedido da C.6.16.3) entra nele no estado em que o efeito está: a Tabela A.42, o início da preparação, o início da apresentação e, se o efeito estiver pausado, a pausa |
| Posição do `<effect>` | O `location` do efeito casa com a capacidade `location` do renderizador (Tabela A.45) termo a termo no formato `x:y:z` da A.3.19, com `*` casando qualquer valor; as coordenadas cardinais e intercardinais viram `x:y:z`, com o espectador voltado para a tela e o norte à frente (N `*:*:front`, NE `right:*:front`, E `right:*:*` e assim por diante). Efeito sem `location` vai a todos os renderizadores do tipo, e renderizador sem `location` informada recebe todo efeito do tipo |
| Partida | Limpa o registro e recria os renderizadores remotos dos registros que o `tv3ws` guardou |
| Outras capacidades | Só `location`, `preparationTime` e `state` são guardadas, as que a Tabela C.81 mostra |

O que fica de fora nos `<effect>` do NCL:

- A preparação do efeito termina no documento sem esperar o renderizador, seja qual for o
  `preparationTime` dele, e o renderizador que perde o atuador não termina o efeito no documento.
- O renderizador recebe a Tabela A.42 quando entra no efeito, e não no início da aplicação.
- O motor ainda não passa ao efeito a posição do `<region>` (`location`, `direction`, `azimuthal` e
  `polar`) nem a `location` posta no `<effect>` ou no descritor dele
  ([motadv/Ginga-NCL4#3](https://github.com/motadv/Ginga-NCL4/issues/3)): hoje todo efeito vai a
  todos os renderizadores do tipo.

### Dispositivos remotos do Ginga-NCL

| Caso | O que o Remote Device Manager faz |
|---|---|
| Classes | Todas, menos `sensory-effect`, que é do gestor de efeitos sensoriais |
| Lista ao motor | Ao início de cada aplicação NCL, antes de o documento começar, e a cada mudança, publica em `aop/<sid>/<appId>/doc/devices/<classe>` os dispositivos disponíveis da classe, na ordem em que ficaram disponíveis, com os tipos e os tamanhos de tela informados; no fim da aplicação, limpa as listas. O motor associa o nó só aos dispositivos que apresentam o tipo dele (A.3.20.4) e monta, no nó de settings, `<classe>.devNumber`, `<classe>.screenSize(i)` e `<classe>.screenGraphicSize(i)` (Tabela A.19) |
| Capacidades | Pede `screenSize` e `screenGraphicSize` (Tabela C.78), sem tipo de nó; aceita na resposta (Tabela C.79) a lista NCL `largura,altura` ou um par de números. Na 2.0, pede quando o dispositivo fica disponível; na 100.0, na sessão da aplicação NCL, no início dela ou quando o dispositivo fica disponível durante ela |
| Cópia de nó | O início da preparação manda os metadados do nó (Tabela A.31); as demais ações e as mudanças de propriedade de uma cópia já preparada vão na Tabela A.32. A transição do dispositivo (Tabela A.33) vai ao motor como relato da cópia, com o `deviceId` do dispositivo; a de outro dispositivo é descartada |
| Stand-by | A pausa da apresentação relatada pelo dispositivo guarda as ações seguintes, que vão na retomada (Tabela A.34) |
| Sessão (100.0) | Fala na sessão da aplicação NCL em execução, cliente local associado, que termina no fim dela. A sessão encerrada ou recusada tira o dispositivo das listas da aplicação, e o motor aborta a cópia dele |
| Propriedades na Tabela A.31 | Vão os valores que o motor publica para o Player: todas as propriedades de apresentação, com os padrões, algumas no formato do motor (por exemplo, `{"fraction":0.5,"px":0}` em vez de `50%`) |
| Partida | Toma como disponíveis os registros conectados da 100.0 e todos os da 2.0, na ordem em que os lê; a ordem de disponibilidade anterior só volta com o reinício do ambiente |

### Renderizador simulado

O `sensory-effect-renderer-sim` simula um renderizador local, sem aparelho. Ele se registra no
gestor, responde a cada comando com a transição que o comando dá e escreve no log o comando e as
propriedades. O `prepare` dá `starts` da preparação e, passado o `preparationTime` do tipo, `stops`.

Ele não sobe com o resto do testbed: fica no perfil `sensory-effects` do compose. Para experimentar
os efeitos sensoriais, ou como ponto de partida de um renderizador próprio, que fala os mesmos
tópicos:

```bash
docker compose up -d sensory-effect-renderer-sim
docker compose logs -f sensory-effect-renderer-sim
```

O `./tv30 down` o derruba junto com os outros containers.

| Variável | O que é |
|---|---|
| `MQTT_HOST` | O broker, `host` ou `host:porta` (porta padrão 1883) |
| `DRIVER_ID` | O nome do renderizador nos tópicos, em minúsculas, dígitos e `-`; o compose dá `simulated-1` |
| `RENDERER_TYPES` | Os tipos simulados, separados por vírgulas, cada um `<tipo da Tabela C.81>:<location>:<preparationTime em ms>`, com a `location` em `x:y:z` (A.3.19) ou numa coordenada (inter)cardinal (`N`, `NE`, `E`, `SE`, `S`, `SW`, `W`, `NW`); o compose dá `LightType:center:*:front:500,WindType:N:1000`, e o `.env` da raiz pode trocá-los |
| `LOG_LEVEL` | `ERROR`, `INFO` (padrão) ou `DEBUG` |

## Desenvolver e testar

- O `aop-cc` roda só em container, porque o compose fixa o endereço por que os outros containers o
  alcançam: [Desenvolvimento com serviço no host](../dev-local/).
- Os testes (`go vet ./...` e `go test ./...`, em `aop-cc/`): [Como testar](../como-testar/). O
  contrato de `internal/storage` com as funções do Redis roda com `TV30_REDIS_TEST=<host>:<porta>`;
  `bash infra/redis/test/run.sh contract` sobe o Redis e o roda.

As variáveis de ambiente, conferidas na partida:

| Variável | O que é |
|---|---|
| `MQTT_HOST` | O broker, `host` ou `host:porta` (porta padrão 1883) |
| `REDIS_HOST` | O Redis com a biblioteca `tv30`, `host` ou `host:porta` (porta padrão 6379) |
| `SIGNALING_BASE_URL` | A base da sinalização do `bcast-sim`, absoluta e terminada em `/` |
| `OBJECT_PROXY_PORT` | A porta da comporta; a aquisição a alcança em `127.0.0.1` |
| `OBJECT_PROXY_PUBLIC_PORT` | A mesma porta, como o navegador a alcança, nas origens das aplicações e nas URLs dos eventos |
| `APPS_DOMAIN` | O domínio das origens das aplicações, como `apps.localhost` |
| `NCL_PLAYER_URL` | O servidor do Player do motor Ginga-NCL, que a comporta serve em `/.tv30/ncl-player/` de toda origem de aplicação; absoluta e terminada em `/` |
| `CACHE_PORT` | A porta das rotas do cache, alcançada em `127.0.0.1` |
| `CACHE_QUOTA_BYTES` | A quota do cache por contexto de serviço DTV (padrão 112000000) |
| `CACHE_TOTAL_BYTES` | O total do cache, das aplicações persistidas e dos dados privados (padrão 500000000) |
| `LOG_LEVEL` | `ERROR`, `INFO` (padrão) ou `DEBUG` |
| `BRAND_NAME`, `MODEL`, `FRIENDLY_NAME` | Os atributos `manufacturer`, `model` e `friendlyName` (Tabelas 2 e 3), obrigatórios; o compose dá `GenericBrand`, `GenericModel` e `TV 3.0 Receiver` |
| `OPERATING_SYSTEM`, `OPERATING_SYSTEM_VERSION`, `VERSION_PRP`, `VERSION_TV30_AOP` | Os atributos de mesmo nome da Tabela 2, em texto |
| `RECEIVER_UUID` | `receiverUUID`, UUID da IETF RFC 9562 em minúsculas |
| `PHYSICAL_SCREEN_SIZE`, `SCREEN_GRAPHIC_SIZE`, `SCREEN_SIZE` | Os tamanhos da Tabela 2, como `<largura>x<altura>`: o físico em mm, os outros em px |
| `VIDEO_REFRESH_RATE` | `videoRefreshRate`, inteiro em Hz |
| `INPUT_DEVICES` | `inputDevices`, lista separada por vírgulas |
| `RECEIVER_PROFILE` | `receiverProfile`, um dos valores da Tabela 2 |
| `HAS_INTERNET_CONNECTIVITY`, `HAS_NETWORK_CONNECTIVITY`, `INTERFACE_NETWORK_CONNECTIVITY`, `INTERFACE_INTERNET_CONNECTIVITY` | A rede da Tabela 3, `true` ou `false` |
| `INTERFACE_TYPE` | `interfaceType`, `wired` ou `wireless` |

Um atributo sem valor fica fora de `platform:capabilities`; um valor fora do formato impede a
partida. As linhas da Tabela 2 sem nome de atributo na norma (codecs, DRM, HDR, formatos de legenda,
de língua de sinais e de streaming) não são gravadas.

Os pacotes do código:

| Pacote | O que faz |
|---|---|
| `internal/lls` | A varredura de `<sinalização>/lls`: um tópico por tabela da LLS e a marca de varredura |
| `internal/sls` | O pacote SLS (`multipart/related`): o envelope primeiro, um tópico por fragmento |
| `internal/acquisition` | O ciclo: a varredura, depois o descritor de emissão e a SLS de cada serviço |
| `internal/catalog` | O Application Catalog: a cada marca de varredura, o cálculo da 8.2 sobre a SLT e a BAMT dos canais achados, gravado em `services:announced` e listado em `aop/services` |
| `internal/dashstreams` | A mídia do serviço sintonizado em `tlm/media` e a rota da MPD na comporta |
| `internal/capabilities` | As capacidades da plataforma: os atributos configurados e a memória do contexto de serviço corrente, regravados na partida e a cada mudança do cache ou da sintonia |
| `internal/appsignaling` | Da SLT, da BALD e da S-TSID de cada serviço, `app:contexts` e `app:files` por `globalServiceId`, limpos na partida |
| `internal/proxy` | A comporta: a família de serviço, a de aplicação e os eventos de objeto |
| `internal/carousel` | A S-TSID e o descritor juntos: passagens, vencimento, templates, USBD, pacote de entrada |
| `internal/cache` | O cache de aplicações: admissão, remoção e rotas de leitura |
| `internal/privatebase` | O gerente das bases privadas: a PBDS, os comandos de edição e os documentos editados e salvos |
| `internal/lifecycle` | O gerente de ciclo de vida: BALD, lançamento, encerramento, origem associada |
| `internal/sensoryeffect` | O gestor de efeitos sensoriais: o registro de renderizadores, os caminhos remoto e local e o controle |
| `internal/nclrdm` | O Remote Device Manager do Ginga-NCL: os dispositivos disponíveis de cada classe, as listas ao motor e a ponte entre as cópias de nó e os dispositivos |
| `internal/renderersim` | O renderizador local simulado, do comando `sensory-effect-renderer-sim` |
| `internal/storage` | As escritas no Redis, só pelas funções da biblioteca `tv30` |
| `internal/emission` | O descritor de emissão e a contagem das passagens do canal de sinalização |
| `internal/retained` | A última versão publicada em cada tópico, em memória |
| `internal/broker` | Publicação MQTT 5, QoS 1, retida, e assinatura |
| `internal/topics` | Os nomes dos tópicos |
| `internal/origin` | A busca HTTP no `bcast-sim` |
| `internal/config` | O ambiente, conferido na partida |
