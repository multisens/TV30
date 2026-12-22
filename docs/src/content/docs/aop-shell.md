---
title: aop-shell
description: O componente aop-shell, a casca da plataforma - o que implementa, como recebe as chamadas, o que troca com o resto do testbed e o que ele define onde a norma deixa em aberto.
---

O `aop-shell` é a casca da plataforma: a página da TV, com as camadas de exibição e os avisos, e as telas
que a plataforma mostra nelas, que são o seletor e o gestor de perfis, o catálogo de aplicações, a
aplicação bootstrap de cada serviço e os guias EPG e ECG, vazios enquanto não há metadados do
Service Guide. A página e as telas são uma aplicação React de página única. Ele também publica a
sintonia e carrega na camada
de gráficos a aplicação da emissora que o gerente de ciclo de vida, no [`aop-cc`](../aop-cc/), indica. As
camadas e o caminho do espectador estão em [A AoP em 5 minutos](../aop-em-5-minutos/); quais
peças da norma estão implementadas, no mapa de [Escopo, limites e decisões](../escopo/#o-escopo-no-mapa).

## Como recebe as chamadas

- **A página da TV**, em `http://localhost:8080` (`AOP_PUBLIC_PORT`). É o navegador quem a abre; a
  casca não tem API da norma, e a borda não passa por ela.
- **As telas**, na camada de interface, cada uma na URL do componente que implementa:
  `/profile-manager` e `/profile-manager/new`, `/application-catalog`, `/bootstrap-application`,
  `/epg`, `/ecg` e `/access-panel`. A casca troca de tela publicando a URL em `aop/display/layers/rxgui`.
- **`/api/<componente>/...`.** O que as telas leem, em JSON, e as ações delas. Quem troca de tela é
  sempre a casca, depois da ação.
- **`/mqtt`.** A página da TV fala MQTT por aqui, e a casca repassa ao WebSocket do broker.

A aplicação de emissora não passa pela casca: ela vem da comporta do `aop-cc`, na origem dela.

## O que troca com o resto do testbed

| Canal | Assina ou lê | Publica ou grava |
|---|---|---|
| mensageria | o usuário e o serviço correntes; a mídia do serviço sintonizado; a aplicação da camada de gráficos | a tela de cada camada, o vídeo e o tamanho dele; o usuário e o serviço correntes; o perfil removido; a sintonia; o pedido de encerramento da aplicação de emissora |
| armazenamento | os perfis; o Application Catalog, que o `aop-cc` calcula; o serviço corrente, na criação de perfil | os perfis (criação, remoção e último acesso) |

A página da TV assina as camadas e os pop-ups e responde ao pop-up de sim ou não. Os tópicos estão em
[Mensageria (MQTT)](../mensageria/), e as famílias de chave, em
[Modelo de dados Redis](../modelo-redis/).

## O que a casca define

Valores e escolhas onde a norma deixa a decisão ao receptor ou não trata o caso.

### Perfis

| Caso | O que a casca faz |
|---|---|
| Nenhum perfil | Cria o perfil padrão `Viewer 1`, com os valores padrão da Tabela 7, sem avatar e sem visibilidade para nenhum serviço |
| Partida | Sem perfil corrente, o primeiro perfil passa a ser o corrente |
| Criação | O formulário confere os campos da Tabela 7. O novo perfil fica visível ao serviço corrente, se houver um, além dos que o formulário marca |
| Sexto perfil | Recusado, com a mensagem do limite; nenhum perfil é despejado (10.3.3) |
| Remoção | Pelo seletor, com confirmação. O perfil único não pode ser removido. A remoção apaga o perfil, a visibilidade e os atributos de emissora, publica o id em `aop/removedUser` e volta ao seletor |
| Remoção do perfil corrente | `aop/currentUser` fica vazio até a escolha no seletor |
| Último acesso | Gravado a cada troca de usuário corrente, também quando outro componente publica `aop/currentUser` (C.6.14.4) |

O formulário escreve o apelido com as letras do teclado e escolhe cada opção com as setas para os
lados. Ele escolhe o avatar num conjunto fixo de imagens, gravado no Redis
([Modelo de dados Redis](../modelo-redis/)), e o campo `avatar` guarda o nome da imagem. Criar ou
remover perfil não cria nem apaga imagem.

### Pop-ups

Quem pede o pop-up e o prazo dele é quem o publica, o [tv3ws](../tv3ws/#o-que-o-tv3ws-define). A
casca define como eles se revezam na tela:

- Há um pop-up por vez. O novo substitui o que está na tela.
- O aviso de atributos da emissora (C.6.14.5) não substitui outro pop-up: espera numa fila de até
  três, e o quarto é descartado. Sem prazo na mensagem, fica 5 s.
- Só o pop-up de sim ou não toma as teclas. O tempo esgotado conta como "Não".
- O QR code e o PIN fecham com `{"close":true}` no mesmo tópico, ou no fim do prazo.
- Mensagem que não é um objeto JSON com `value` é ignorada, com um aviso no console da página.

### Aplicação bootstrap

- Mostra o ícone, o nome e a descrição do BAM, nas cores do BAM, em volta do vídeo, que fica
  numa área transparente da tela.
- A área do programa corrente (título, horário, descrição, gênero e classificação, BpAFR-06) diz
  que não há informação do Service Guide: o testbed não adquire o Service Guide.
- A mídia começa a tocar na escolha do serviço, antes de a tela abrir, porque uma aplicação de
  emissora pode substituir a aplicação bootstrap antes disso.
- O menu leva ao catálogo, que fecha a aplicação bootstrap, e aos guias, que a mantêm com o serviço
  corrente (BpAFR-12); o Back de um guia volta à tela anterior.

### Guias

- O EPG tem uma linha por serviço do catálogo, com o programa anterior, o corrente e o próximo, e o
  ECG, os conteúdos por emissora e por gênero. Sem Service Guide, os quadros dizem que não há
  informação. Enter num serviço do EPG o sintoniza, como no catálogo.

### Histórico de autorizações

Em **Autorizações**, no menu das telas da plataforma (`/access-panel`), cada cliente que pediu
autorização aparece com o `display-name` que mandou e o estado (C.4.2.2):

| Estado | O que o espectador pode fazer |
|---|---|
| Autorizado | Bloquear: o token para de valer. Apagar a entrada: o cliente terá de pedir autorização de novo |
| Bloqueado depois de autorizado | Desbloquear: o mesmo `clientid` e o mesmo refreshToken voltam a valer. Apagar a entrada |
| Recusado no primeiro pedido | Só apagar a entrada |

Quem perde a autorização, bloqueado ou apagado, é avisado em `aop/access-panel/client-blocked`
depois da gravação, e o `tv3ws` libera os recursos dele (C.4.4).

### Aplicações de emissora

- **Lançamento:** quem decide é o gerente de ciclo de vida, no `aop-cc`, pelo `controlCode` da BALD
  do serviço sintonizado, sem esperar a tela cheia. A casca assina
  `aop/application-lifecycle-manager/graphics-application`: com uma aplicação, fecha a aplicação
  bootstrap, põe o vídeo em tela cheia e carrega a aplicação na camada de gráficos; vazio, a
  aplicação bootstrap volta em modo de informação. A tela cheia da aplicação bootstrap só esconde
  as informações.
- **Origem própria:** a aplicação por radiodifusão abre em `ctx-<hash>.<APPS_DOMAIN>`, e a de
  banda larga em `bb-<hash>.<APPS_DOMAIN>`, as duas servidas pela comporta do `aop-cc`; `<hash>`
  são os 16 primeiros dígitos hexadecimais do SHA-256 do `appContextId`. Na de banda larga, a
  comporta repassa cada pedido ao servidor do `bbandEntryPointUrl`, com o mesmo caminho. O gerente
  grava a origem em `origins:associated` e a aplicação em `session:current-app` ao lançar, e as
  apaga ao encerrar. Na partida do `aop-cc`, limpa as duas.
- **Troca:** o fim da aplicação que sai é publicado antes do início da que entra.
- **Teclas:** a origem é outra, e a casca entrega a tecla e os eventos de mídia por `postMessage`. A
  comporta põe em todo documento HTML da aplicação, antes de `</head>`, a ponte `/.tv30/bridge.js`,
  que dispara o `keydown` no elemento em foco do documento (B.5.1). A aplicação não inclui nada. A
  aplicação NCL recebe as teclas no Player do motor Ginga-NCL, que a comporta serve na origem dela
  com a mesma ponte.
- **Eventos de mídia:** a ponte dispara no documento da aplicação dois `CustomEvent`, `media-player` e
  `dash-stream` ([Eventos de mídia na aplicação](#eventos-de-mídia-na-aplicação)).
- **Som:** o quadro da camada permite reprodução automática (`allow="autoplay"`), e a mídia da
  aplicação toca com som sem um gesto do espectador na página dela.
- **Esc e Menu**, com uma aplicação de emissora, vão para ela como `BrowserBack` e `ContextMenu`
  (10.6.3, Tabela 11). O `BrowserBack` que a aplicação não cancela (`preventDefault`) volta à casca,
  que pede ao gerente que a encerre (`aop/application-lifecycle-manager/end-request`); a aplicação
  bootstrap volta em modo de informação. Na aplicação NCL, o Player entrega todo BACK ao motor, e é
  o motor que pede o fim, pelo mesmo tópico, quando o documento não o consome: nenhum elo dispara e
  nenhuma mídia ou script tem o controle das teclas (A.3.9).
- **Home** é a função fixa de início: encerra a aplicação mesmo quando ela cancela o Back. PageUp
  e PageDown, a troca de canal, só vão para o log.

### Eventos de mídia na aplicação

A aplicação de emissora na tela ouve os eventos no próprio documento, sem incluir nada:

```js
document.addEventListener('media-player', (event) => {
    console.log(event.detail.eventType);
});
document.addEventListener('dash-stream', (event) => {
    console.log(event.detail.schemeIdUri, event.detail.data);
});
```

**`media-player`** traz a reprodução da mídia do serviço, com o corpo da ABNT NBR 25608, C.6.6.4
(Tabela C.29), no `detail`:

| `eventType` | Quando | Outros campos |
|---|---|---|
| `started`, `paused`, `resumed`, `stopped` | a reprodução começa, pausa, continua ou é encerrada | |
| `waiting`, `canPlay` | falta mídia no buffer; há o bastante para tocar | |
| `playbackRateChange` | a velocidade muda | `playbackRate` |
| `adaptationChange` | o tocador passa a outra representação do vídeo | `width`, `height`, `bitrate` |
| `timeupdate` | o tempo avança, algumas vezes por segundo | `currTime`, em milissegundos |
| `error` | o tocador falha ou o fluxo é recusado | `code` e `message`, os do tocador |

**`dash-stream`** traz cada evento do fluxo DASH, da MPD ou *inband*, no instante em que ele começa, com
o corpo da C.6.6.9 (Tabela C.36): `schemeIdUri`, `eventTime` e, quando houver, `value`, `currentTime`,
`duration`, `id` e `data`; os tempos são em segundos. O `data` que não é UTF-8 vem em Base64, com
`base64Encoded`. Um fluxo HLS não tem esses eventos.

Os comandos de edição NCL (`urn:sbtvd:event:editing:2025`; A.3.22.2) não vão para a aplicação: a casca os
publica em `video/event` assim que chegam ([Mensageria (MQTT)](../mensageria/#os-tópicos)), e o `aop-cc`
os executa ([As bases privadas](../camada-de-transporte/#as-bases-privadas)).

A aplicação só recebe o que acontece com ela na tela; o `started` de uma mídia que começou antes não se
repete.

### Teclas na camada de interface

Sem aplicação de emissora, Esc e Menu vão para a tela da camada de interface como `BrowserBack` e
`ContextMenu`, e as demais teclas também, menos Home, PageUp e PageDown. A tela da própria casca
recebe a tecla no documento dela; a tela de um componente, de outra origem, pela ponte
`/js/interface-bridge.js`, que ela inclui ([Estender o testbed com um
componente](../estender-com-componente/#mostrar-uma-tela)). O `BrowserBack` que a tela não cancela
volta à casca: na tela de um componente, a casca mostra a tela que estava antes dela; numa tela da
casca, nada muda. Com a camada de interface vazia, Esc abre a aplicação bootstrap em modo de
informação.
- **De outra máquina:** `*.apps.localhost` só resolve na máquina de quem abre a página. Para abrir a
  TV de outra máquina, use `APPS_DOMAIN` ([Instalação](../instalacao/#variáveis-do-env)).

## Desenvolver e testar

- Rodar a casca fora do Docker, com `npm run dev`:
  [Desenvolvimento com serviço no host](../dev-local/#casca-aop-shell-no-host).
- Os testes de unidade (`npm test`, em `aop-shell/`): [Como testar](../como-testar/).
