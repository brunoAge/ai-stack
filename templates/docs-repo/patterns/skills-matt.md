# Skills do Matt Pocock (opcional)

Como o time usa as [skills do Matt Pocock](https://github.com/mattpocock/skills) numa Sessão de documentação: o setup uma vez por repo e o grill. São opcionais: sem elas, os `docs/agents/*.md` se escrevem à mão, a partir dos deste repo, e o grill segue [Como roda](#como-roda) com qualquer agente.

## Setup

Dispare `/setup-matt-pocock-skills` **uma vez** no repo. Melhor: no nascimento. Segundo: na primeira visita, se o repo já existia sem `docs/agents/`. O [README do Matt](https://github.com/mattpocock/skills) pede o wizard depois de instalar o pacote; o Alvo do time é o mesmo, com o overlay do [Layout](documentacao.md#layout).

Só em repo em que o time vai trabalhar com a stack. Não use o wizard para nascer `CONTEXT.md` vazio. Não rode em remote que o time não opera. Na hora em que esse clone virar Workspace de verdade, aí é a primeira visita.

No wizard deste time:

| Pergunta | Resposta |
|---|---|
| Issue tracker | `<tracker>`, projeto `<projeto do tracker>`. |
| Labels de triage | Default (`needs-triage`, …) como **labels** do tracker, não status do board. |
| Domain docs | Single-context. Este repo: `CONTEXT.md` + `adr/`. Produto: `CONTEXT.md` + `docs/adr/`. Infra: **não** criar `CONTEXT.md`; `domain.md` calado + "não copie o glossário daqui". |

Grill e Ponteiro **não** exigem setup. Quem exige `docs/agents/` é o fluxo de engenharia (`/to-spec`, `/to-tickets`, `/triage`, `/wayfinder`, `/code-review`). Sem a pasta, essas skills pedem o wizard.

## Grill

As duas skills são a mesma entrevista ([`/grilling`](https://github.com/mattpocock/skills)). A diferença é o rastro.

| | `/grill-with-docs` | `/grill-me` |
|---|---|---|
| Entrevista | Igual | Igual |
| Rastro | Atualiza `CONTEXT.md`; oferece ADR se os três testes passarem | Não grava: stateless |
| Quando | Workspace **é** o dono do Documento | Sem repo; ou você está no repo que **não** deve guardar o rastro; ou ainda não sabe onde o Documento mora |
| Depois | Sessão grava Documento (Padrão, Mapa) + Portaria | Workspace **dono** → `/grill-with-docs` ou `/domain-modeling` se o rastro é glossário/ADR **lá**; e/ou gravar Padrão/Mapa/Ponteiro com [`agentes.md`](agentes.md) + Portaria |

O default do Matt ("tem working directory → sempre `grill-with-docs`") **não** vence o [Alvo](documentacao.md#alvo) ([Workspace](documentacao.md#workspace)).

### Como roda

1. Dispare `/grill-with-docs` ou `/grill-me` (ou "grill isso"). Sem as skills, peça ao agente esta entrevista, com os passos abaixo: qualquer agente faz.
2. O agente monta a árvore de decisões. Cada rodada faz todas as perguntas que já dá para decidir sem chutar o que ainda não foi dito.
3. Cada pergunta vem com resposta recomendada. Você responde a rodada; a próxima só depois.
4. Fato (nuvem, git, remote) o agente busca. Decisão é sua.
5. A entrevista acaba quando não sobra pergunta aberta **e** você confirma o entendimento compartilhado. Sem esse "ok", o agente não grava.

`/grill-with-docs` ainda puxa [`/domain-modeling`](https://github.com/mattpocock/skills): termo resolvido → linha no `CONTEXT.md` na hora; ADR só se passar nos três testes de [`agentes.md`](agentes.md#adr).

Isso **não** substitui o Padrão nem o Mapa. Glossário e ADR não são how-to. Depois do grill, a Sessão grava o Documento da prateleira certa e passa na Portaria.

### O que não é grill

- Levantamento / Snapshot: senta neste repo, o agente lê remote, nuvem e clone, e escreve o arquivo em `systems/`. Grill só se aparecer decisão (onde mora? qual o Alvo?).
- Instalar Ponteiro + setup: visita o repo, grava `AGENTS.md` e `docs/agents/`. Sem grill.
- Skill que você esqueceu o nome → [`/ask-matt`](https://github.com/mattpocock/skills).

## O que não é este Padrão

- Alvo, Workspace, Layout e a Receita da Sessão → [`documentacao.md`](documentacao.md).
- Como o agente grava (Portaria, Etiqueta, Vínculo) → [`agentes.md`](agentes.md).

## To-do

Um arquivo por To-do em `todo/`, com o prefixo `skills-matt-`; índice em [`todo.md`](../todo.md).

Verificado em `<AAAA-MM-DD>` ([skills do Matt Pocock](https://github.com/mattpocock/skills)).
