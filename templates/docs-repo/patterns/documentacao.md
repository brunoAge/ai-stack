# Documentação com a stack de IA

Como o time cria Documento com um agente de IA ([Claude Code](https://code.claude.com/docs/en/overview), [Cursor](https://cursor.com/docs) ou outro que leia [`AGENTS.md`](https://agents.md)). Afirma o **Alvo** da Sessão, não o catálogo de skills.

As skills citadas aqui (`/grill-with-docs`, `/grill-me`, `/setup-matt-pocock-skills` e as de engenharia) são opcionais: [`skills-matt.md`](skills-matt.md).

## Alvo

- Workspace = o repo **dono** do Documento que a Sessão vai gravar.
- Do time inteiro (Bootstrap, Padrão, Runbook, Guia, Mapa, ADR de plataforma) → este repo.
- Padrão de produto (como o time **usa** um produto): nasce preguiçoso ([Padrão](../CONTEXT.md#prateleiras-do-vigente)). Não é catálogo: produto sem how-to do time não ganha stub.
- Canônico de um sistema (README operacional, `CONTEXT.md` daquele sistema, ADR daquele sistema) → o repo do sistema, no mesmo commit da mudança de código. Copiar `.md` de sistema para cá, usar submodule ou tratar a Publicação como canônica recria dual-write.
- Decisão ainda solta → grill **antes** de gravar; qual skill e onde fica o rastro: [Grill](skills-matt.md#grill). Fato (estado da nuvem, remote, clone) o agente busca; não pergunta.
- `CONTEXT.md` só nasce se aquele repo tem linguagem própria. Vazio não. How-to do time não.
- Layout único de **arquivos** (não um único *lugar*): `AGENTS.md` + `docs/agents/` + `CONTEXT.md` / ADR preguiçoso ([Layout](#layout)).
- [`/setup-matt-pocock-skills`](https://github.com/mattpocock/skills) **uma vez por repo** ([Setup](skills-matt.md#setup)).

Verificado em `<AAAA-MM-DD>` ([Claude Code](https://code.claude.com/docs/en/memory#agents-md), [Cursor](https://cursor.com/docs), [skills do Matt Pocock](https://github.com/mattpocock/skills)).

## Workspace

| Atividade | Workspace | O que nasce |
|---|---|---|
| Padrão, Runbook, Guia, Mapa, Bootstrap, ADR de plataforma | `<nome do repo>` | Vigente neste repo |
| Glossário do time | `<nome do repo>` | `CONTEXT.md` daqui |
| Levantamento / Snapshot de sistema | `<nome do repo>` | arquivo em `systems/` (índice [`systems.md`](../systems.md)); To-do em `todo/` |
| Linguagem ou ADR **daquele** sistema | repo do sistema | `CONTEXT.md` / `docs/adr/` **lá** |
| Ponteiro + setup | repo da visita | `AGENTS.md` (Ponteiro + `## Agent skills`) e `docs/agents/` |
| Saída crua do agente | qualquer repo | `_scratch/` ([Portaria](agentes.md#portaria)) |

Abrir o repo errado e rodar `/grill-with-docs` grava glossário no lugar errado.

## Layout

Três artefatos, três jobs. `docs/agents/` **não** é o glossário: é a config que [`/setup-matt-pocock-skills`](https://github.com/mattpocock/skills) grava para `/to-spec`, `/to-tickets`, `/triage`, `/wayfinder`, `/code-review`.

**`AGENTS.md`**: Ponteiro em cima (`## Documentação` → este repo e os Padrões que aquele sistema toca). `## Agent skills` embaixo (aponta `docs/agents/`). Curto. Nasce na visita. O [Claude Code lê o `AGENTS.md`](https://code.claude.com/docs/en/memory#agents-md) quando o repo não tem `CLAUDE.md`; com `CLAUDE.md`, importe o `AGENTS.md` nele (`@AGENTS.md`).

**`CONTEXT.md`**: glossário daquele contexto. Sem how-to, sem Snapshot, sem To-do. Preguiçoso.

**`docs/agents/`**: `issue-tracker.md`, `domain.md`, `triage-labels.md`. Rode o wizard de novo só se trocar o tracker ou recomeçar do zero.

| Repo | `CONTEXT.md` / ADR | `AGENTS.md` | `docs/agents/` |
|---|---|---|---|
| `<nome do repo>` | `CONTEXT.md` + `adr/` (não `docs/adr/`) | Documentação + Agent skills | no nascimento |
| Produto (app) | raiz + `docs/adr/`, no primeiro termo | Agent skills; Ponteiro só se how-to do time importar | na visita |
| Infra (infraestrutura como código, GitOps, config) | Não. How-to e vocabulário de plataforma ficam neste repo. | Ponteiro em cima, Agent skills embaixo | na visita |

`domain.md` da infra: se não há `CONTEXT.md`, prossiga calado; **não** sugira criar; **não** copie o glossário deste repo. Termo **daquele** sistema nasce lá, preguiçoso.

Neste repo, [`todo.md`](../todo.md) é o índice de To-do, gerado dos arquivos de `todo/` ([`indices.md`](indices.md)). `issue-tracker.md` só ensina a criar e ler card em `<tracker>`. Não é segundo índice.

`CONTEXT-MAP.md` só se o repo tiver mais de um contexto de verdade.

## Receita da Sessão

1. Abra o Workspace da tabela [Workspace](#workspace). Este repo só é Workspace quando a atividade é o Vigente (ou um Caso já promovido).
2. Sem `docs/agents/` → `/setup-matt-pocock-skills` (uma vez, [Setup](skills-matt.md#setup)), ou copie os de `<nome do repo>` à mão. Depois: decisão solta → [grill](skills-matt.md#grill). Fato → o agente busca.
3. Grave Documento com os termos de [`CONTEXT.md`](../CONTEXT.md) e as regras de [`agentes.md`](agentes.md). Saída crua em `_scratch/`.
4. Portaria: Documento, Caso ou Rascunho. To-do e sistema do Mapa: um arquivo por item, depois o índice ([`indices.md`](indices.md)).
5. Se o time liga os dois ([Caminho mínimo](../AGENTS.md#caminho-mínimo)): Revisão cega e, onde houver comando, Ensaio no que ficou Documento ou Caso, no escopo de [`revisao-cega.md`](revisao-cega.md).
6. Commit quando a pessoa pedir, no caminho da seção [Git](#git) abaixo.

## Git

Dono da regra de Git deste repo (o `AGENTS.md` só aponta para cá). [Conventional Commits](https://www.conventionalcommits.org/). Havendo card, a chave fica no scope (`docs(<chave do card>): ...`).

Quem commita direto na `main` e quem abre pull request é escolha do time: `<regra de Git do time>`.

Exemplo, para time pequeno com um dono: `<dono do repo>` commita na `main` e faz o push, sem pull request e sem branch com o nome do card; outro membro abre pull request para `<dono do repo>` validar, e com card a branch é a chave. Outro time pode exigir pull request de todos.

Antes do commit: os passos do [`AGENTS.md`](../AGENTS.md).

Isto é só este repo. O fluxo de branch dos outros repos é o de cada um.

## O que não é este Padrão

- Instalar o agente, rules, skills e MCP → Bootstrap em [`bootstrap/`](../bootstrap/README.md), quando o time escrever um.
- Portaria, Etiqueta, Vínculo → [`agentes.md`](agentes.md). Ponteiro → [`ponteiro.md`](ponteiro.md).
- Setup das skills do Matt Pocock e o grill → [`skills-matt.md`](skills-matt.md).
- O que está no ar → [`systems.md`](../systems.md).
- Canônico de um sistema → o repo do sistema.
- Fluxo de *código* das skills (`/to-spec`, `/implement`, `/tdd`): não é Sessão de documentação.
