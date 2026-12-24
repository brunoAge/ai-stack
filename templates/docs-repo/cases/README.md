# Casos

Narrativas datadas de uma atividade, só depois da Portaria. Não são o estado vigente. Não entram na Publicação.

Um Caso é um arquivo `cases/AAAA/<slug>.md`, ou uma pasta `cases/AAAA/<slug>/` quando tem mais de um arquivo, com a narrativa em `caso.md` (é ele que o índice do README acha). Só existe se a narrativa for única e o Documento da conclusão já existir (ou nascer no mesmo movimento). Quando vira Caso: [Portaria](../patterns/agentes.md#portaria). Etiqueta e Vínculo: [`patterns/agentes.md`](../patterns/agentes.md#etiqueta-e-vínculo).

## Esqueleto de um Caso

```markdown
---
tags:
  - <etiqueta>
---

# <O que aconteceu> (<AAAA-MM-DD>)

<O que aconteceu e o resultado, numa frase: ela vai para o índice do README.>

Conclusão: [<Documento da conclusão>](../../<prateleira>/<arquivo>.md).

## O que aconteceu
<Linha do tempo curta, com data e hora e o fuso.>

## O que se mediu
<Cada afirmação com a evidência: log, consulta, arquivo; com o antes e o depois quando é uma mudança.>

## O que ficou
<O que virou Documento, To-do ou decisão, com Vínculo.>
```

## Caso aberto (incidente)

Só se o time registra incidente: o Caso aberto, durante a crise, numa pasta `cases/AAAA/<incidente>/` com `caso.md` e `passagem.md`. Regra e esqueleto da Passagem: [`patterns/incidente.md`](../patterns/incidente.md).
