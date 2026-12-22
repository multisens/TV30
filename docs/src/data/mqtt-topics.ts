// The MQTT topics of the testbed, for the tree of the Mensageria page.
import type { TreeEntry, NameTree } from './name-tree.ts';

const RETAINED = 'retido';
const NO_SCHEMA = 'sem esquema';
const NO_PUBLISHER = 'sem publicador';
const NONE = '—';
const SCHEMA_YES = 'sim: o broker recusa a mensagem fora dele';
const SCHEMA_NO = 'não: o broker não confere a mensagem';
const TV_PAGE = 'página da TV';
const CC = '<code>aop-cc</code>';

interface TopicFacts {
    name: string;
    publisher: string;
    subscriber: string;
    retained: string;
    schema: boolean;
    carries: string;
}

function topic(facts: TopicFacts): TreeEntry {
    const badges: string[] = [];
    if (facts.retained === 'sim') {
        badges.push(RETAINED);
    }
    if (!facts.schema) {
        badges.push(NO_SCHEMA);
    }
    if (facts.publisher.startsWith(NONE)) {
        badges.push(NO_PUBLISHER);
    }
    return {
        name: facts.name,
        badges,
        facts: [
            { label: 'Publica', value: facts.publisher },
            { label: 'Assina', value: facts.subscriber },
            { label: 'Retido', value: facts.retained },
            { label: 'Esquema', value: facts.schema ? SCHEMA_YES : SCHEMA_NO },
        ],
        detail: facts.carries,
    };
}

export const mqttTopics: NameTree = {
    separator: '/',
    entries: [
        topic({
            name: 'aop/currentUser',
            publisher: 'casca; <code>tv3ws</code>, na C.6.14.4',
            subscriber: 'casca, <code>tv3ws</code>',
            retained: 'sim',
            schema: true,
            carries: 'O id do perfil corrente. Fica vazio depois da remoção do perfil corrente, até a '
                + 'escolha no seletor.',
        }),
        topic({
            name: 'aop/removedUser',
            publisher: 'casca',
            subscriber: NONE,
            retained: 'não',
            schema: true,
            carries: 'O id do perfil que o espectador removeu no seletor, publicado depois da remoção.',
        }),
        topic({
            name: 'aop/currentService',
            publisher: 'casca',
            subscriber: 'casca, <code>tv3ws</code>',
            retained: 'sim',
            schema: true,
            carries: 'O <code>globalServiceId</code> do serviço DTV corrente.',
        }),
        topic({
            name: 'aop/services',
            publisher: CC,
            subscriber: NONE,
            retained: 'sim',
            schema: true,
            carries: 'Os serviços do Application Catalog, na ordem de apresentação, um '
                + '<code>{"serviceContextId": "&lt;globalServiceId&gt;"}</code> por serviço; '
                + '<code>[]</code>, nenhum. Os mesmos serviços de <code>services:announced</code>, '
                + 'no Redis.',
        }),
        topic({
            name: 'aop/display/layers/rxgui',
            publisher: 'casca',
            subscriber: TV_PAGE,
            retained: 'não',
            schema: true,
            carries: 'A tela da camada de interface.',
        }),
        topic({
            name: 'aop/display/layers/graphics',
            publisher: 'casca',
            subscriber: TV_PAGE,
            retained: 'não',
            schema: true,
            carries: 'A URL da aplicação na camada de gráficos, no host próprio da aplicação. Vazio '
                + 'encerra a aplicação.',
        }),
        topic({
            name: 'aop/display/layers/video/url',
            publisher: 'casca',
            subscriber: TV_PAGE,
            retained: 'não',
            schema: true,
            carries: 'A URL do vídeo.',
        }),
        topic({
            name: 'aop/display/layers/video/size',
            publisher: 'casca',
            subscriber: TV_PAGE,
            retained: 'não',
            schema: true,
            carries: 'A posição e o tamanho do vídeo.',
        }),
        topic({
            name: 'aop/display/layers/popup/yesno/message',
            publisher: '<code>tv3ws</code>',
            subscriber: TV_PAGE,
            retained: 'não',
            schema: false,
            carries: 'O pedido de autorização de um cliente ao espectador.',
        }),
        topic({
            name: 'aop/display/layers/popup/yesno/response',
            publisher: TV_PAGE,
            subscriber: '<code>tv3ws</code>',
            retained: 'não',
            schema: false,
            carries: 'A resposta do espectador: <code>true</code>, ou <code>false</code> no "Não" e '
                + 'no tempo esgotado.',
        }),
        topic({
            name: 'aop/display/layers/popup/qrcode',
            publisher: '<code>tv3ws</code>',
            subscriber: TV_PAGE,
            retained: 'não',
            schema: false,
            carries: 'O QR code do pareamento do cliente não local (C.4.3): '
                + '<code>{value, timeout}</code> abre, <code>{"close":true}</code> fecha.',
        }),
        topic({
            name: 'aop/display/layers/popup/pin',
            publisher: '<code>tv3ws</code>',
            subscriber: TV_PAGE,
            retained: 'não',
            schema: false,
            carries: 'O PIN do pareamento do cliente não local (C.4.3): '
                + '<code>{value, timeout}</code> abre, <code>{"close":true}</code> fecha.',
        }),
        topic({
            name: 'aop/display/layers/popup/info',
            publisher: '<code>tv3ws</code>',
            subscriber: TV_PAGE,
            retained: 'não',
            schema: false,
            carries: 'O aviso de que a emissora gravou atributos do perfil (C.6.14.5): '
                + '<code>{value, timeout}</code>. Não pede resposta.',
        }),
        topic({
            name: 'aop/application-lifecycle-manager/application-state',
            publisher: '<code>aop-cc</code>',
            subscriber: '<code>tv3ws</code>',
            retained: 'não',
            schema: true,
            carries: '<code>{serviceContextId, appId, origin, state}</code>, com <code>state</code> '
                + 'em <code>started</code> ou <code>ended</code>. Numa troca, o <code>ended</code> da '
                + 'aplicação que sai vem antes do <code>started</code> da que entra.',
        }),
        topic({
            name: 'aop/application-lifecycle-manager/graphics-application',
            publisher: '<code>aop-cc</code>',
            subscriber: 'casca, <code>ncl-engine</code>',
            retained: 'sim',
            schema: true,
            carries: 'A aplicação de emissora da camada de gráficos: '
                + '<code>{serviceContextId, appId, origin, url}</code>, com <code>url</code> a página '
                + 'que a camada carrega: o ponto de entrada da aplicação HTML5, ou o Player do motor '
                + 'Ginga-NCL na origem da aplicação NCL, com o <code>service_id</code> dela. Vazio: a Bootstrap '
                + 'Application do serviço sintonizado volta. O <code>ncl-engine</code> o segue e lê a '
                + 'aplicação em <code>session:current-app</code>.',
        }),
        topic({
            name: 'aop/application-lifecycle-manager/present-applications',
            publisher: '<code>aop-cc</code>',
            subscriber: NONE,
            retained: 'sim',
            schema: true,
            carries: 'As aplicações <code>PRESENT</code> e <code>STORED_PRESENT</code> do serviço '
                + 'sintonizado, que o espectador poderia iniciar pelo Access Panel, que não existe.',
        }),
        topic({
            name: 'aop/application-lifecycle-manager/end-request',
            publisher: 'casca, <code>ncl-engine</code>',
            subscriber: '<code>aop-cc</code>',
            retained: 'não',
            schema: true,
            carries: 'O pedido do espectador para encerrar a aplicação de emissora: o Back que a aplicação '
                + 'não cancelou, ou a tecla Home; na aplicação NCL, o BACK que o documento não consumiu. '
                + '<code>{serviceContextId, appId}</code>. O comando de edição <code>stopDocument</code> também o '
                + 'publica.',
        }),
        topic({
            name: 'aop/application-lifecycle-manager/start-request',
            publisher: `${CC} (gerente das bases privadas)`,
            subscriber: `${CC} (gerente de ciclo de vida)`,
            retained: 'não',
            schema: true,
            carries: 'O pedido para iniciar uma aplicação da BALD do serviço sintonizado, do comando de edição '
                + '<code>startDocument</code> (A.3.22.2). <code>{serviceContextId, appId}</code>.',
        }),
        topic({
            name: 'aop/private-base-manager/bases',
            publisher: `${CC} (gerente das bases privadas)`,
            subscriber: `${CC} (gerente de ciclo de vida)`,
            retained: 'não',
            schema: true,
            carries: 'O aviso de que as bases privadas de um serviço mudaram em '
                + '<code>private-base:pbds:{serviceContextId}</code>.',
        }),
        topic({
            name: 'aop/private-base-manager/application',
            publisher: `${CC} (gerente das bases privadas)`,
            subscriber: `${CC} (gerente de ciclo de vida e cache)`,
            retained: 'não',
            schema: true,
            carries: 'Um comando de edição acrescentou à base uma aplicação do serviço sintonizado '
                + '(<code>change</code> <code>added</code>; <code>stored</code> diz se os arquivos dela são '
                + 'guardados) ou a tirou de lá (<code>removed</code>). Vale até a próxima BALD do serviço.',
        }),
        topic({
            name: 'aop/access-panel/client-blocked',
            publisher: 'casca (histórico de autorizações)',
            subscriber: '<code>tv3ws</code>',
            retained: 'não',
            schema: true,
            carries: 'O <code>clientid</code> do cliente que perdeu a autorização no histórico de '
                + 'autorizações (C.4.2.2): bloqueado, ou com a entrada apagada. Sai depois da gravação. '
                + 'O <code>tv3ws</code> libera os recursos do cliente e o esquece.',
        }),
        topic({
            name: 'aop/<sid>/currentApp',
            publisher: '<code>ncl-engine</code>',
            subscriber: '<code>ncl-player</code>',
            retained: 'sim',
            schema: true,
            carries: 'O <code>appId</code> da aplicação NCL em execução no serviço <code>&lt;sid&gt;</code> '
                + '(o <code>serviceContextId</code>). Vazio: nenhuma aplicação NCL nesse serviço.',
        }),
        topic({
            name: 'aop/<sid>/<appId>/path',
            publisher: '<code>ncl-engine</code>',
            subscriber: '<code>ncl-player</code>',
            retained: 'sim',
            schema: true,
            carries: 'A URL da pasta do documento principal da aplicação NCL, contra a qual o Player '
                + 'resolve a mídia. Vazio: a aplicação terminou.',
        }),
        topic({
            name: 'aop/<sid>/<appId>/doc/…',
            publisher: '<code>ncl-engine</code>, <code>ncl-player</code>, ' + CC,
            subscriber: '<code>ncl-engine</code>, <code>ncl-player</code>, ' + CC,
            retained: 'misto, conforme a folha; o inventário de nós (<code>.../doc/nodes</code>) e as listas '
                + 'de dispositivos (<code>.../doc/devices/&lt;classe&gt;</code>) são retidos; as ações sobre '
                + 'os <code>&lt;effect&gt;</code> (<code>.../doc/effects</code>) não',
            schema: true,
            carries: 'O documento da aplicação NCL em execução: o inventário de nós, com o '
                + '<code>deviceId</code> de cada cópia de nó para um dispositivo remoto; o estado, as ações e '
                + 'os relatos de cada nó, com um esquema por folha; e, do Remote Device Manager do '
                + 'Ginga-NCL, a lista dos dispositivos disponíveis de cada classe, em ordem de '
                + 'disponibilidade, com os tipos e os tamanhos de tela (A.3.20.4, Tabela A.19), e os '
                + 'relatos das cópias, com o dispositivo que os fez. Em <code>.../doc/effects</code>, cada '
                + 'ação do motor sobre um <code>&lt;effect&gt;</code>, com o tipo e as propriedades, ao gestor '
                + 'de efeitos sensoriais (A.3.19, A.4.8). Em <code>.../doc/edit</code> e '
                + '<code>.../doc/edit/stored</code>, os comandos de edição para o documento no ar e para o de '
                + 'uma aplicação fora do ar, com a resposta em <code>.../doc/edit/result</code> (A.3.22.2).',
        }),
        topic({
            name: 'aop/remote-devices/cleared',
            publisher: '<code>tv3ws</code>',
            subscriber: CC,
            retained: 'não',
            schema: true,
            carries: 'O aviso de que o <code>tv3ws</code> partiu sem registro de dispositivo remoto da '
                + 'versão de API.',
        }),
        topic({
            name: 'aop/remote-devices/<classe>/registry',
            publisher: '<code>tv3ws</code>',
            subscriber: CC,
            retained: 'não',
            schema: true,
            carries: 'A mudança de um registro da classe, nas versões 2.0 e 100.0: '
                + '<code>registered</code>, <code>updated</code> ou <code>cancelled</code>, com o '
                + '<code>handle</code> e se o WebSocket do dispositivo está conectado. O registro é lido '
                + 'no Redis.',
        }),
        topic({
            name: 'aop/remote-devices/<classe>/events',
            publisher: '<code>tv3ws</code>',
            subscriber: CC + ' (Remote Device Manager do Ginga-NCL)',
            retained: 'não',
            schema: true,
            carries: 'O dispositivo que entrou (<code>available</code>) ou saiu (<code>unavailable</code>) '
                + 'dos disponíveis da classe, com a carga dos eventos <code>remote-device</code> da '
                + 'C.6.15.6 da versão 100.0, o <code>handle</code> e a versão de API. Na 2.0, o mesmo '
                + 'evento, com o <code>handle</code> como <code>deviceId</code>.',
        }),
        topic({
            name: 'aop/remote-devices/<classe>/<handle>/from-device',
            publisher: '<code>tv3ws</code>',
            subscriber: CC + ' (Remote Device Manager do Ginga-NCL)',
            retained: 'não',
            schema: true,
            carries: 'O que o dispositivo de uma classe que não é <code>sensory-effect</code> mandou: as '
                + 'transições (Tabela A.33) e as capacidades (Tabela C.79); na 100.0, sem o envelope, e os '
                + 'avisos da sessão da aplicação NCL.',
        }),
        topic({
            name: 'aop/remote-devices/<classe>/<handle>/to-device',
            publisher: CC + ' (Remote Device Manager do Ginga-NCL)',
            subscriber: '<code>tv3ws</code>',
            retained: 'não',
            schema: true,
            carries: 'O que vai ao dispositivo de uma classe que não é <code>sensory-effect</code>: os '
                + 'metadados do nó (Tabela A.31), as ações (Tabela A.32) e o pedido de capacidades '
                + '(Tabela C.78). Na 100.0, vai na sessão da aplicação NCL em execução, cliente local '
                + 'associado, que a primeira mensagem forma.',
        }),
        topic({
            name: 'aop/remote-devices/sensory-effect/<handle>/from-device',
            publisher: '<code>tv3ws</code>',
            subscriber: CC,
            retained: 'não',
            schema: true,
            carries: 'O que o dispositivo mandou pelo WebSocket, repassado como veio: as capacidades '
                + '(Tabela A.44) e as transições (Tabela A.33).',
        }),
        topic({
            name: 'aop/remote-devices/sensory-effect/<handle>/to-device',
            publisher: CC,
            subscriber: '<code>tv3ws</code>',
            retained: 'não',
            schema: true,
            carries: 'O que vai ao dispositivo pelo WebSocket: o pedido de capacidades (Tabela A.43) e os '
                + 'comandos.',
        }),
        topic({
            name: 'aop/sensory-effect-renderers/<driverId>/registration',
            publisher: 'o renderizador local (<code>sensory-effect-renderer-sim</code>)',
            subscriber: CC,
            retained: 'sim',
            schema: true,
            carries: 'O registro do renderizador local: os tipos e, de cada um, as capacidades. Vazio, '
                + 'também como última vontade do renderizador: o registro saiu.',
        }),
        topic({
            name: 'aop/sensory-effect-renderers/<driverId>/command',
            publisher: CC,
            subscriber: 'o renderizador local',
            retained: 'não',
            schema: true,
            carries: 'O comando ao renderizador local, no vocabulário da Tabela C.83, com o '
                + '<code>nodeId</code> do efeito.',
        }),
        topic({
            name: 'aop/sensory-effect-renderers/<driverId>/events',
            publisher: 'o renderizador local',
            subscriber: CC,
            retained: 'não',
            schema: true,
            carries: 'As transições do renderizador local (Tabela A.33), com o <code>nodeId</code> do '
                + 'comando.',
        }),
        topic({
            name: 'aop/sensory-effect-manager/renderers',
            publisher: CC,
            subscriber: NONE,
            retained: 'não',
            schema: true,
            carries: 'A mudança do registro de renderizadores: <code>added</code>, <code>updated</code> ou '
                + '<code>removed</code>, com o <code>rendererId</code>.',
        }),
        topic({
            name: 'aop/sensory-effect-manager/renderers/<rendererId>/command',
            publisher: '<code>tv3ws</code>',
            subscriber: CC,
            retained: 'não',
            schema: true,
            carries: 'O pedido de controle da C.6.16.3, já validado, com um <code>requestId</code>.',
        }),
        topic({
            name: 'aop/sensory-effect-manager/renderers/<rendererId>/result',
            publisher: CC,
            subscriber: '<code>tv3ws</code>',
            retained: 'não',
            schema: true,
            carries: 'A resposta ao pedido: o renderizador depois da transição (Tabela C.82), ou '
                + '<code>not-actuated</code>, que a C.6.16.3 responde com o erro 200.',
        }),
        topic({
            name: 'tlm/lls/<bsid>/slt',
            publisher: CC,
            subscriber: CC,
            retained: 'sim',
            schema: true,
            carries: 'A SLT do canal RF <code>&lt;bsid&gt;</code>, como a emissora a serve, em JSON. '
                + 'Vazio: o canal saiu.',
        }),
        topic({
            name: 'tlm/lls/<bsid>/bamt',
            publisher: CC,
            subscriber: CC,
            retained: 'sim',
            schema: true,
            carries: 'A BAMT do canal, com um BAM por serviço. O catálogo se monta dela e da SLT.',
        }),
        topic({
            name: 'tlm/scan',
            publisher: CC,
            subscriber: CC,
            retained: 'sim',
            schema: true,
            carries: '<code>{completedAt, rfChannels}</code>: o fim de uma varredura da LLS e os canais '
                + 'achados.',
        }),
        topic({
            name: 'tlm/sls/<serviceId>/usbd',
            publisher: CC,
            subscriber: '<code>aop-cc</code>',
            retained: 'sim',
            schema: true,
            carries: 'A USBD do serviço, com os <code>BasePattern</code> de radiodifusão e de banda larga.',
        }),
        topic({
            name: 'tlm/sls/<serviceId>/stsid',
            publisher: CC,
            subscriber: '<code>aop-cc</code>',
            retained: 'sim',
            schema: true,
            carries: 'A S-TSID do serviço: os fluxos e os arquivos do carrossel, com o '
                + '<code>appContextIdList</code> e o tamanho de cada arquivo.',
        }),
        topic({
            name: 'tlm/sls/<serviceId>/mpd',
            publisher: CC,
            subscriber: CC,
            retained: 'sim',
            schema: true,
            carries: 'A MPD do serviço, em XML, a única na forma da norma. Muda a cada segmento novo.',
        }),
        topic({
            name: 'tlm/sls/<serviceId>/bald',
            publisher: CC,
            subscriber: '<code>aop-cc</code>',
            retained: 'sim',
            schema: true,
            carries: 'A BALD do serviço: as aplicações de emissora, com o <code>controlCode</code> e os '
                + 'pontos de entrada de cada uma.',
        }),
        topic({
            name: 'tlm/sls/<serviceId>/prrd',
            publisher: CC,
            subscriber: NONE,
            retained: 'sim',
            schema: true,
            carries: 'A PRRD do serviço, quando declarada.',
        }),
        topic({
            name: 'tlm/emission/<serviceId>',
            publisher: CC,
            subscriber: '<code>aop-cc</code>',
            retained: 'sim',
            schema: true,
            carries: 'O descritor de emissão de um serviço com carrossel: o período e a ordem de cada '
                + 'objeto, de onde a comporta conta as passagens.',
        }),
        topic({
            name: 'tlm/tuned',
            publisher: 'casca',
            subscriber: '<code>aop-cc</code>',
            retained: 'sim',
            schema: true,
            carries: '<code>{serviceId, rfChannelId, tunedAt}</code>: o serviço sintonizado ao abrir a '
                + 'Bootstrap Application. Vazio: nenhum.',
        }),
        topic({
            name: 'tlm/media',
            publisher: CC,
            subscriber: 'casca',
            retained: 'sim',
            schema: true,
            carries: '<code>{serviceId, url}</code>: a mídia do serviço sintonizado, a MPD servida na '
                + 'comporta ou o primeiro <code>fallbackMediaURLs</code> do BAM; HLS só num serviço '
                + '<code>Broadband</code>. Vazio: nenhuma.',
        }),
        topic({
            name: 'tlm/object/<serviceId>/available',
            publisher: CC,
            subscriber: '<code>aop-cc</code>',
            retained: 'não',
            schema: true,
            carries: 'Um objeto do carrossel do serviço sintonizado ficou disponível, ou passou com '
                + '<code>lastModified</code> novo.',
        }),
        topic({
            name: 'tlm/object/<serviceId>/expired',
            publisher: CC,
            subscriber: '<code>aop-cc</code>',
            retained: 'não',
            schema: true,
            carries: 'Um objeto do carrossel do serviço sintonizado deixou de estar disponível.',
        }),
        topic({
            name: 'video/event',
            publisher: TV_PAGE,
            subscriber: `${CC} (gerente das bases privadas)`,
            retained: 'não',
            schema: true,
            carries: 'Um comando de edição NCL do fluxo DASH (A.3.22.2), com o corpo da Tabela C.36, '
                + 'assim que o tocador o recebe; <code>eventTime</code> é o instante em que ele vale.',
        }),
        topic({
            name: 'errors/<client_id>',
            publisher: 'o plugin do broker',
            subscriber: NONE,
            retained: 'não',
            schema: false,
            carries: 'A recusa de uma publicação daquele cliente '
                + '(<a href="#erro-de-validação">Erro de validação</a>).',
        }),
        topic({
            name: 'tv30/<nome>/exemplo/ping',
            publisher: 'os testes do modelo de componente',
            subscriber: 'o exemplo do modelo de componente',
            retained: 'não',
            schema: false,
            carries: 'O pedido do exemplo do '
                + '<a href="../estender-com-componente/">modelo de componente</a>.',
        }),
        topic({
            name: 'tv30/<nome>/exemplo/pong',
            publisher: 'o exemplo do modelo de componente',
            subscriber: 'os testes do modelo de componente',
            retained: 'não',
            schema: false,
            carries: 'A resposta do exemplo, com o valor da chave <code>tv30:&lt;nome&gt;:exemplo</code> '
                + 'do Redis.',
        }),
    ],
};
