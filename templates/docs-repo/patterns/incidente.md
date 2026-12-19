# Incidente (opcional)

Como o time registra um incidente enquanto ele acontece: o Caso aberto, a Passagem e as Pendências. Os termos estão na seção Incidente de [`CONTEXT.md`](../CONTEXT.md); o Caso comum, em [`cases/README.md`](../cases/README.md).

Time que não registra incidente: apague este arquivo e tire o incidente destes pontos.

- `CONTEXT.md`: a seção `### Incidente` inteira (até o `### Descoberta`) e, no _Avoid_ do To-do, o `Pendência`.
- `cases/README.md`: a seção `## Caso aberto (incidente)` inteira.
- `patterns/agentes.md`, seção Portaria: a frase "Exceção, se o time registra incidente…".
- `patterns/revisao-cega.md`, Escopo: o parêntese "(Caso aberto e Passagem, durante a crise, ficam fora: …)".
- `AGENTS.md`, Caminho mínimo: o `e o [incidente](…)` da lista de opcionais (a vírgula antes da Publicação vira "e").
- `README.md`: o "e incidente (…)" da lista de opcionais e, se a seção Como usar este modelo ainda existir, a frase "Sem incidente, …" da tabela de placeholders.

Depois rode `python3 bootstrap/scripts/indices.py` (tira este arquivo do índice do README) e `python3 bootstrap/scripts/indices.py --check`, que acusa o link que sobrar.

## Caso aberto

A Portaria só aceita Caso com o Documento da conclusão já resolvido ([`agentes.md`](agentes.md#portaria)). A exceção é o incidente: o Caso aberto nasce durante a crise, numa pasta `cases/AAAA/<incidente>/` com dois arquivos:

- `caso.md`: a narrativa, no [esqueleto do Caso](../cases/README.md#esqueleto-de-um-caso), que cresce durante o incidente.
- `passagem.md`: o estado do trabalho para a próxima Sessão continuar. Fontes (onde estão os logs, os cards, as conversas), Pendências por prioridade e pessoas (quem faz o quê). Enxuta: o que fechou vai ao `caso.md`; o que se adia para fora do incidente vira To-do em `todo/`.

As Pendências ficam só na Passagem, não no Caso nem em `todo/`. Evidência e dado sensível ficam fora do git, num lugar de acesso restrito; a pasta só tem `.md` e aponta para ele.

No fechamento, a Passagem sai, o Documento da conclusão nasce, e a pasta fica com o Caso. A exigência do Documento da conclusão vale a partir daí.

Esqueleto da Passagem:

```markdown
# Passagem: <incidente>

## Fontes
- <onde está cada coisa>

## Pendências
### Primeiro
- <a próxima ação, com quem e onde>
### Depois
- <o resto, em ordem>

## Pessoas
- <quem>: <papel no incidente>
```

## Revisão cega

Caso aberto e Passagem, durante a crise, ficam fora da [Revisão cega](revisao-cega.md#escopo-e-rodadas). O Caso entra nela no fechamento, como qualquer Caso.

## O que não é este Padrão

- O Caso comum, depois da Portaria → [`cases/README.md`](../cases/README.md).
- Trabalho adiado para fora do incidente → To-do ([`indices.md`](indices.md)).

## To-do

Um arquivo por To-do em `todo/`, com o prefixo `incidente-`; índice em [`todo.md`](../todo.md).
