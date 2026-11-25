# Testbed de Codificação de Aplicações da TV 3.0

Um receptor de TV 3.0 que roda no seu computador, para estudar e experimentar com a camada de
Codificação de Aplicações da TV digital brasileira, definida pela ABNT NBR 25608.

O testbed é um receptor simulado, inteiro em containers Docker, ao lado de uma emissora também
simulada. Ele foi feito para a pesquisa e o ensino: serve para aprender a norma, testar aplicações,
experimentar serviços de TV e propor funcionalidades para versões futuras da TV 3.0. Não é um
receptor de produção nem um receptor certificado.

**Documentação:** <https://multisens.com.br/TV30/>

---

## Em poucos comandos

Num Linux com Docker, Docker Compose v2 e Git (no Windows, dentro do WSL2):

```bash
git clone --recurse-submodules https://github.com/multisens/TV30.git
cd TV30
cp .env.example .env
./tv30 up
```

Abra `http://localhost:8080` no navegador: é a tela da TV. Para descer, `./tv30 down`.

No macOS com Apple Silicon, rode `docker compose build` antes de subir. O macOS e o Windows têm
passos próprios, descritos em [Instalação](https://multisens.com.br/TV30/instalacao/).

---

## Por onde seguir

- [A TV 3.0 AoP em 5 minutos](https://multisens.com.br/TV30/aop-em-5-minutos/): as peças da
  plataforma, as camadas da tela e o caminho do espectador.
- [Subir e passear pela TV](https://multisens.com.br/TV30/subir-e-passear/): o que experimentar em
  cada tela e como conferir por dentro o que a plataforma fez.
- [Escopo, limites e decisões](https://multisens.com.br/TV30/escopo/): o que está implementado.
- [Arquitetura](https://multisens.com.br/TV30/arquitetura/): módulos, containers, APIs, mensagens e
  estado.
- [Solução de problemas](https://multisens.com.br/TV30/troubleshooting/): sintomas comuns, causa e
  o que fazer.

---

## Repositório

O `TV30` é um monorepo com um submódulo Git por componente, orquestrado pelo `docker-compose.yml` da
raiz:

| Submódulo | O que é |
|---|---|
| [`aop-shell`](https://github.com/multisens/aop-shell) | A casca da plataforma: as camadas da tela e as interfaces de usuário |
| [`aop-cc`](https://github.com/multisens/aop-cc) | O núcleo da plataforma: sinalização, comporta, Application Context Cache e ciclo de vida das aplicações |
| [`tv3ws`](https://github.com/multisens/TV3WS) | Os TV 3.0 WebServices |
| [`bcast-sim`](https://github.com/multisens/bcast-sim) | A emissora simulada |
| [`infra`](https://github.com/multisens/Infra) | A borda, o broker MQTT e o Redis |

- [CHANGELOG.md](./CHANGELOG.md): as versões do testbed.
- [CONTRIBUTING.md](./CONTRIBUTING.md): como contribuir.
- [LICENSE](./LICENSE): Apache-2.0.
