// The Redis key families of the testbed, for the tree of the Redis page.
import type { TreeEntry, NameTree } from './name-tree.ts';

const OUT_OF_SCHEMA = 'fora do esquema';
const DIRECT_WRITE = 'nenhuma: escrita direta, fora do esquema';
const NONE = '—';

interface KeyFacts {
    name: string;
    type: string;
    writer: string;
    reader: string;
    // Empty for a key outside the schema.
    functions: string[];
    holds: string;
}

function family(facts: KeyFacts): TreeEntry {
    const badges = [facts.type];
    const inSchema = facts.functions.length > 0;
    let functions = facts.functions.map((name) => `<code>${name}</code>`).join(', ');
    if (!inSchema) {
        badges.push(OUT_OF_SCHEMA);
        functions = DIRECT_WRITE;
    }
    return {
        name: facts.name,
        badges,
        facts: [
            { label: 'Tipo', value: facts.type },
            { label: 'Escreve', value: facts.writer },
            { label: 'Lê', value: facts.reader },
            { label: 'Funções', value: functions },
        ],
        detail: facts.holds,
    };
}

export const redisKeys: NameTree = {
    separator: ':',
    entries: [
        family({
            name: 'session:current-user',
            type: 'STRING',
            writer: 'casca, na escolha e na remoção do perfil; <code>tv3ws</code>, na C.6.14.4',
            reader: '<code>tv3ws</code>',
            functions: ['tv30_session_user'],
            holds: 'O id do perfil corrente, gravado antes de o tópico <code>aop/currentUser</code> '
                + 'sair; vazio, nenhum. Até 64 caracteres.',
        }),
        family({
            name: 'session:current-service-id',
            type: 'STRING',
            writer: 'casca, junto com <code>session:current-service</code>',
            reader: '<code>tv3ws</code>; borda, no bind-token e na C.6.8; casca, na criação de perfil',
            functions: ['tv30_session_service'],
            holds: 'O id do serviço corrente, gravado antes de o tópico <code>aop/currentService</code> '
                + 'sair; vazio, nenhum. Até 256 caracteres.',
        }),
        family({
            name: 'session:current-service',
            type: 'HASH',
            writer: 'casca, na escolha do serviço',
            reader: '<code>tv3ws</code>, na C.6.3.1 e na C.6.14.5; borda, na C.6.8.3',
            functions: ['tv30_session_service'],
            holds: 'Os três campos do serviço corrente (Tabela C.8): <code>serviceContextId</code>, '
                + '<code>serviceName</code> (o <code>appName</code> do BAM) e <code>serviceId</code> '
                + '(o da SLT), regravados a cada troca de serviço; sem serviço corrente, não existe.',
        }),
        family({
            name: 'session:current-app',
            type: 'HASH',
            writer: '<code>aop-cc</code> (gerente de ciclo de vida)',
            reader: '<code>tv3ws</code>, na identidade do cliente local associado; <code>ncl-engine</code>, '
                + 'a cada <code>graphics-application</code>',
            functions: ['tv30_current_app'],
            holds: 'A aplicação de emissora em execução na camada de gráficos: '
                + '<code>serviceContextId</code>, <code>appId</code>, <code>origin</code>, '
                + '<code>appType</code> (<code>TV30-Ginga-HTML5</code> ou <code>TV30-Ginga-NCL</code>) e '
                + '<code>entryPointUrl</code>, o ponto de entrada na origem da aplicação. Regravada a '
                + 'cada lançamento e apagada no fim; ausente, a Bootstrap Application ou nenhum serviço.',
        }),
        family({
            name: 'platform:capabilities',
            type: 'HASH',
            writer: '<code>aop-cc</code>, na partida e a cada mudança da memória',
            reader: 'borda, nos cabeçalhos <code>Device-*</code> do <code>/manifest</code>',
            functions: ['tv30_platform_capabilities'],
            holds: 'As capacidades e atributos da plataforma (7.7): as linhas com nome da Tabela 2 e, da '
                + 'Tabela 3, a rede e o nome amigável, da configuração do <code>aop-cc</code>, e a memória '
                + 'não volátil disponível no contexto de serviço corrente, em MB. Atributo sem valor fica '
                + 'de fora.',
        }),
        family({
            name: 'app:contexts:{serviceContextId}',
            type: 'HASH',
            writer: '<code>aop-cc</code>, da BALD de cada serviço',
            reader: '<code>tv3ws</code>, no acesso aos arquivos da aplicação (C.6.4.7)',
            functions: ['tv30_app_contexts', 'tv30_app_signaling_clear'],
            holds: 'O <code>appContextId</code> de cada <code>appId</code> da BALD do serviço, '
                + 'regravado a cada versão nova da BALD e limpo na partida do <code>aop-cc</code>.',
        }),
        family({
            name: 'app:files:{serviceContextId}',
            type: 'HASH',
            writer: '<code>aop-cc</code>, da S-TSID de cada serviço',
            reader: '<code>tv3ws</code>, no acesso aos arquivos da aplicação (C.6.4.7)',
            functions: ['tv30_app_files', 'tv30_app_signaling_clear'],
            holds: 'Os arquivos de cada <code>appContextId</code> na S-TSID do serviço: uma lista JSON '
                + 'de <code>{location, contentType, transferLength}</code>, regravada a cada versão nova da '
                + 'S-TSID e limpa na partida do <code>aop-cc</code>.',
        }),
        family({
            name: 'app:doc-nodes:{serviceContextId}',
            type: 'HASH',
            writer: '<code>ncl-engine</code>, a cada inventário de nós que publica',
            reader: NONE + ' nenhum componente do testbed, por ora',
            functions: ['tv30_doc_nodes_write', 'tv30_doc_nodes_remove', 'tv30_doc_nodes_clear'],
            holds: 'Os nós do documento de cada aplicação NCL em execução, por <code>appId</code>: uma '
                + 'lista JSON de <code>{id, type, mimeType, src, device, deviceId}</code>, a mesma do '
                + 'inventário em <code>.../doc/nodes</code>; <code>deviceId</code>, numa cópia de nó para '
                + 'um dispositivo remoto, identifica o dispositivo. Sai no fim da aplicação e é limpa na '
                + 'partida do <code>ncl-engine</code>.',
        }),
        family({
            name: 'avatar:{name}',
            type: 'HASH',
            writer: 'carga do conjunto de avatares, a cada partida do Redis',
            reader: 'casca, <code>tv3ws</code>',
            functions: ['tv30_avatar_write'],
            holds: 'O conjunto fixo de imagens de avatar: o rótulo do formulário de perfil, o tipo de '
                + 'mídia e o SVG. O <code>avatar</code> de um perfil é o nome de uma delas.',
        }),
        family({
            name: 'users:index',
            type: 'SET',
            writer: 'casca',
            reader: 'casca, <code>tv3ws</code>',
            functions: ['tv30_profile_write', 'tv30_profile_remove'],
            holds: 'Os ids dos perfis, em UUID, no máximo cinco (10.3.3): o sexto é recusado, sem '
                + 'despejar nenhum.',
        }),
        family({
            name: 'user:{id}',
            type: 'HASH',
            writer: 'casca',
            reader: 'casca, <code>tv3ws</code>',
            functions: ['tv30_profile_write', 'tv30_profile_last_access', 'tv30_profile_remove'],
            holds: 'Os atributos básicos do perfil (Tabela 7) e o <code>lastAccess</code>, em ms. O '
                + '<code>avatar</code> é o nome de uma imagem de <code>avatar:{name}</code>, e não o '
                + 'desenho.',
        }),
        family({
            name: 'user:{id}:consent',
            type: 'SET',
            writer: 'casca',
            reader: '<code>tv3ws</code>',
            functions: ['tv30_profile_write', 'tv30_profile_remove'],
            holds: 'Os serviços para os quais o perfil é visível. É a visibilidade do perfil por '
                + 'serviço, e não o consentimento do Privacy Manager (8.8), que o testbed não '
                + 'implementa.',
        }),
        family({
            name: 'user:{id}:broadcaster-attrs:{scid}',
            type: 'HASH',
            writer: '<code>tv3ws</code> grava, na C.6.14.5; a casca remove, junto com o perfil',
            reader: '<code>tv3ws</code>',
            functions: ['tv30_broadcaster_attributes', 'tv30_profile_remove', 'tv30_cache_put',
                'tv30_private_base_document_write'],
            holds: 'Os atributos de emissora do perfil no serviço <code>{scid}</code>, até 20 MB, sem '
                + 'os básicos que a C.6.14.5 não deixa redefinir. Contam no total da memória e são os '
                + 'últimos a sair no despejo (10.3.3).',
        }),
        family({
            name: 'user:{id}:private-data-access',
            type: 'HASH',
            writer: '<code>tv3ws</code>',
            reader: 'as funções do despejo',
            functions: ['tv30_broadcaster_attributes', 'tv30_private_data_touch', 'tv30_profile_remove',
                'tv30_cache_put', 'tv30_private_base_document_write'],
            holds: 'Por serviço, o instante, em ms, da última gravação ou leitura dos atributos de emissora '
                + 'do perfil.',
        }),
        family({
            name: 'client:{id}',
            type: 'HASH',
            writer: '<code>tv3ws</code>; casca, ao apagar a entrada no histórico de autorizações',
            reader: '<code>tv3ws</code>, casca',
            functions: ['tv30_client_write', 'tv30_client_authorize', 'tv30_client_remove'],
            holds: 'A classe do cliente (<code>associated</code>, <code>standAlone</code> ou '
                + '<code>nonLocal</code>) e os tokens dele. Fica depois de um bloqueio, e é por ele que o '
                + 'desbloqueio devolve o mesmo <code>clientid</code> e refreshToken.',
        }),
        family({
            name: 'clients:authorized',
            type: 'SET',
            writer: '<code>tv3ws</code>, no pedido de autorização; casca, no histórico de autorizações',
            reader: '<code>tv3ws</code>, borda, casca',
            functions: ['tv30_client_authorize', 'tv30_client_block', 'tv30_client_add_authorized',
                'tv30_client_unblock', 'tv30_client_remove'],
            holds: 'Os clientes autorizados pelo espectador. A borda responde 107 ao access token de '
                + 'quem não está aqui.',
        }),
        family({
            name: 'clients:blocked',
            type: 'SET',
            writer: '<code>tv3ws</code>, no pedido de autorização; casca, no histórico de autorizações',
            reader: '<code>tv3ws</code>, borda, casca',
            functions: ['tv30_client_block', 'tv30_client_authorize', 'tv30_client_unblock', 'tv30_client_remove'],
            holds: 'Os clientes bloqueados pelo espectador (C.4.2.2). Nenhum id fica nos dois '
                + 'conjuntos.',
        }),
        family({
            name: 'clients:display-name',
            type: 'HASH',
            writer: '<code>tv3ws</code>; casca, ao apagar a entrada',
            reader: 'casca',
            functions: ['tv30_client_display_name', 'tv30_client_remove'],
            holds: 'O <code>display-name</code> de cada pedido de autorização (C.6.1.2), concedido ou '
                + 'negado, que o histórico de autorizações mostra.',
        }),
        family({
            name: 'cache:services',
            type: 'HASH',
            writer: '<code>aop-cc</code> (Application Context Cache)',
            reader: '<code>aop-cc</code>',
            functions: ['tv30_cache_put', 'tv30_cache_remove', 'tv30_cache_clear_before'],
            holds: 'O contexto de serviço DTV de cada <code>appContextId</code> com arquivos no cache, '
                + 'por onde se contam a quota e o despejo (10.3.3).',
        }),
        family({
            name: 'cache:last-access',
            type: 'HASH',
            writer: '<code>aop-cc</code> (Application Context Cache)',
            reader: '<code>aop-cc</code>',
            functions: ['tv30_cache_put', 'tv30_cache_touch', 'tv30_cache_remove', 'tv30_cache_clear_before'],
            holds: 'O instante, em ms, da última gravação ou leitura de cada <code>appContextId</code>; o '
                + 'contexto de serviço de último acesso mais antigo é o despejado.',
        }),
        family({
            name: 'memory:total',
            type: 'STRING',
            writer: '<code>aop-cc</code>, na partida',
            reader: 'as funções do despejo',
            functions: ['tv30_memory_total'],
            holds: 'O total, em bytes, do cache, das aplicações persistidas e dos dados privados '
                + '(<code>CACHE_TOTAL_BYTES</code>).',
        }),
        family({
            name: 'private-base:pbds:{scid}',
            type: 'HASH',
            writer: '<code>aop-cc</code> (gerente das bases privadas)',
            reader: '<code>aop-cc</code>',
            functions: ['tv30_private_base_write'],
            holds: 'Por <code>baseId</code>, cada base privada do serviço, com as aplicações e os arquivos '
                + 'dela, nos atributos da Tabela 5 (7.11).',
        }),
        family({
            name: 'private-base:persisted',
            type: 'SET',
            writer: '<code>aop-cc</code> (gerente das bases privadas); o cache remove',
            reader: '<code>aop-cc</code>, as funções do despejo',
            functions: ['tv30_private_base_persist', 'tv30_cache_put', 'tv30_cache_remove',
                'tv30_cache_clear_before', 'tv30_private_base_document_write', 'tv30_broadcaster_attributes'],
            holds: 'Os <code>appContextId</code> das aplicações persistidas, que saem no despejo depois do '
                + 'resto do cache.',
        }),
        family({
            name: 'private-base:documents:{appContextId}',
            type: 'HASH',
            writer: '<code>aop-cc</code> (gerente das bases privadas)',
            reader: '<code>aop-cc</code>, na comporta',
            functions: ['tv30_private_base_document_write', 'tv30_private_base_document_remove',
                'tv30_private_base_documents_remove', 'tv30_cache_put', 'tv30_cache_remove'],
            holds: 'Os documentos NCL que os comandos de edição do serviço mudaram ou salvaram (A.3.22.2): o de '
                + 'entrada de cada aplicação, por <code>appId</code>, e os acrescentados como conteúdo, pelo '
                + 'endereço, com o <code>Last-Modified</code> do original. Só o salvo continua quando a base fecha.',
        }),
        family({
            name: 'cache:meta:{appContextId}',
            type: 'HASH',
            writer: '<code>aop-cc</code> (Application Context Cache)',
            reader: '<code>aop-cc</code>, na comporta',
            functions: ['tv30_cache_put', 'tv30_cache_remove', 'tv30_cache_clear_before'],
            holds: 'Por caminho, o <code>Content-Type</code>, o <code>Last-Modified</code> e o tamanho de '
                + 'cada arquivo guardado do contexto.',
        }),
        family({
            name: 'cache:body:{appContextId}',
            type: 'HASH',
            writer: '<code>aop-cc</code> (Application Context Cache)',
            reader: '<code>aop-cc</code>, na comporta',
            functions: ['tv30_cache_put', 'tv30_cache_remove', 'tv30_cache_clear_before'],
            holds: 'Por caminho, o corpo de cada arquivo guardado do contexto, como a comporta o serviu.',
        }),
        family({
            name: 'origins:associated',
            type: 'HASH',
            writer: '<code>aop-cc</code> (gerente de ciclo de vida)',
            reader: 'borda, <code>tv3ws</code>',
            functions: ['tv30_origin_register', 'tv30_origin_remove', 'tv30_origins_clear'],
            holds: 'A origem de cada aplicação de emissora em execução (<code>ctx-&lt;h&gt;</code> ou '
                + '<code>bb-&lt;h&gt;</code>, na comporta) → o serviço que a lançou. É por ela que a '
                + 'borda reconhece o cliente local associado. O <code>aop-cc</code> a limpa na partida.',
        }),
        family({
            name: 'services:announced',
            type: 'HASH',
            writer: '<code>aop-cc</code>',
            reader: 'casca, borda',
            functions: ['tv30_announced_services'],
            holds: 'O Application Catalog: cada serviço listado → o registro dele, com a entrada da SLT, '
                + 'o BAM, a posição na ordem de apresentação e, no membro de um agrupamento mostrado '
                + 'como um cartão, o serviço que o representa. Regravado a cada varredura; os mesmos '
                + 'serviços vão ao tópico <code>aop/services</code>. A borda responde 304 ao serviço '
                + 'que não está aqui.',
        }),
        family({
            name: 'bind-context:{serviceId}',
            type: 'LIST',
            writer: 'borda, na C.6.8.2 e na C.6.8.4',
            reader: 'borda',
            functions: ['tv30_bind_register', 'tv30_bind_remove'],
            holds: 'As chaves de bind-token registradas pela emissora, cada uma '
                + '<code>{alg, key, registeredAt}</code>. Qualquer uma valida o bind-token do serviço.',
        }),
        family({
            name: 'remote-device:{handle}',
            type: 'HASH',
            writer: '<code>tv3ws</code>',
            reader: '<code>aop-cc</code>: o gestor de efeitos sensoriais, na classe '
                + '<code>sensory-effect</code>; o Remote Device Manager do Ginga-NCL, nas demais',
            functions: [
                'tv30_remote_device_write',
                'tv30_remote_device_remove',
                'tv30_remote_devices_clear',
            ],
            holds: 'Os registros de dispositivo remoto da versão 2.0, com a classe, os tipos, a '
                + '<code>url</code> e quem registrou, regravados a cada mudança e limpos na partida do '
                + '<code>tv3ws</code>.',
        }),
        family({
            name: 'sensory-effect-renderer:{rendererId}',
            type: 'HASH',
            writer: '<code>aop-cc</code>',
            reader: '<code>tv3ws</code>, nas APIs de efeitos sensoriais (C.6.16)',
            functions: [
                'tv30_sensory_effect_renderer_write',
                'tv30_sensory_effect_renderer_remove',
                'tv30_sensory_effect_renderers_clear',
            ],
            holds: 'Os renderizadores de efeitos sensoriais, um por chave: o local, pelo '
                + '<code>driverId</code>, ou o remoto, pelo <code>handle</code> e pela versão do registro; '
                + 'os tipos e as capacidades da Tabela C.81, com o estado. Regravados a cada mudança e '
                + 'limpos na partida do <code>aop-cc</code>.',
        }),
        family({
            name: 'v100.0:remote-device:{handle}',
            type: 'HASH',
            writer: '<code>tv3ws</code>',
            reader: '<code>aop-cc</code>: o gestor de efeitos sensoriais, na classe '
                + '<code>sensory-effect</code>; o Remote Device Manager do Ginga-NCL, nas demais',
            functions: [
                'tv30_v100_remote_device_write',
                'tv30_v100_remote_device_remove',
                'tv30_v100_remote_devices_clear',
            ],
            holds: 'Os registros de dispositivo remoto da versão 100.0, regravados a cada mudança e '
                + 'limpos na partida do <code>tv3ws</code>.',
        }),
        family({
            name: 'seed:done',
            type: 'STRING',
            writer: 'a partida do container <code>redis</code>',
            reader: 'a partida e o healthcheck do container',
            functions: [],
            holds: 'A marca de que a carga inicial já foi aplicada. Sem ela, a próxima partida aplica '
                + 'a carga.',
        }),
        family({
            name: 'tv30:<nome>:exemplo',
            type: 'STRING',
            writer: 'os testes do modelo de componente',
            reader: 'o exemplo do modelo de componente',
            functions: [],
            holds: 'O valor que o exemplo do '
                + '<a href="../estender-com-componente/">modelo de componente</a> devolve no '
                + '<code>pong</code>.',
        }),
    ],
};
