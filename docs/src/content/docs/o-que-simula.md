---
title: O que o testbed simula
description: O que no testbed é implementação da norma e o que faz o papel da emissora, da TV e da casa.
---

O testbed implementa a plataforma do receptor, a TV 3.0 AoP, com o comportamento que a norma
especifica. Tudo o que fica em volta dela — a emissora, o aparelho de TV, o controle remoto e a casa —
é simulado ou trocado por algo que se tem num computador.

## Do mundo real para o testbed

| No mundo real | No testbed |
|---|---|
| Ligar o receptor | `./tv30 up`, que sobe os containers |
| O software do fabricante, que aciona a plataforma | Não existe: abrir a página da TV entrega o controle à plataforma |
| A tela da TV | Uma página no navegador, em `http://localhost:8080` |
| O controle remoto | O teclado: setas, Enter e Esc |
| A emissora, transmitindo pelo ar | O container `bcast-sim`, com quatro serviços de exemplo no canal 10: um de banda larga (1001), um de radiodifusão (1002), um com aplicação NCL (1004) e um com aplicação guardada no receptor (1003) |
| O programa ao vivo | Um vídeo pré-gravado, repetido em loop e servido como transmissão ao vivo, em HLS e em DASH, com a mesma linha de tempo |
| A sinalização dos serviços, na camada de transporte | Servida pela emissora por HTTP e buscada pelo receptor, como na norma: a SLT e a BAMT de cada canal e, por serviço, USBD, S-TSID, MPD, BALD e PRRD, conforme a declaração dele. Só a MPD tem a forma da norma; as demais vão em JSON, campo a campo com os nomes da norma |
| Os arquivos das aplicações, entregues pelo ar | Um carrossel simulado: cada arquivo só fica disponível depois de passar no ciclo declarado, e vence no prazo da S-TSID. A comporta do receptor conta as passagens pelo relógio |
| A memória não volátil do receptor | O Redis, onde ficam os perfis, as credenciais e a sessão |
| A rede da casa | A sua rede local. A TV se anuncia de verdade, por SSDP, a partir do seu computador |
| O celular com um aplicativo da emissora | O seu celular, ou os scripts de teste em `scripts/` |
| Um dispositivo remoto, como um renderizador de efeitos sensoriais ou óculos de realidade virtual | Software próprio do aparelho, que não faz parte do testbed. O testbed implementa o lado do receptor |

## O que é de verdade

As APIs dos WebServices respondem nas portas que a norma fixa, em HTTP e HTTPS, com as rotas, as
credenciais e os códigos de erro da norma. Um cliente escrito contra a norma deve funcionar contra o
testbed sem adaptação: é por isso que ele serve para testar aplicações e aparelhos.

O mesmo vale para o que o espectador vê e faz: perfis, catálogo, Bootstrap Application, aplicação da
emissora, pedido de autorização e pareamento seguem o comportamento da norma, dentro do que está
implementado. O que falta e onde o testbed difere da norma estão em
[Escopo, limites e decisões](../escopo/).

## O que o testbed não é

- **Não é um receptor de produção nem um receptor certificado.** Serve para estudar, testar e
  experimentar.
- **Não se defende de quem tenta enganá-lo.** Um cliente que mente sobre o que é consegue passar. O
  certificado HTTPS é gerado pelo próprio testbed, na primeira subida.
- **Não se recupera sozinho de cada falha.** Quando uma peça cai, o container dela para por inteiro e
  sobe de novo. Se algo ficar estranho, `./tv30 down` e `./tv30 up` resolvem.
