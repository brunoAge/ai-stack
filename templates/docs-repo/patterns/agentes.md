# Padrão de documentação para agentes

Como uma Sessão grava texto. Termos: [`CONTEXT.md`](../CONTEXT.md#termos-do-dia-a-dia).

## Sessão

1. Abra o Workspace no repo que tem o código da atividade. Este repo (`<nome do repo>`) só é Workspace quando a atividade é o próprio Vigente ou um Caso já promovido.
2. Grave saída de Sessão em `_scratch/` (gitignorado naquele repo).
3. Se a afirmação deve continuar verdadeira amanhã, edite o Documento no repo do sistema: `CONTEXT.md`, `docs/adr/` ou o README operacional que já existe. Do time inteiro (Bootstrap, Padrão, Runbook, Guia, Mapa, ADR de plataforma) → Vigente neste repo, a partir do molde da prateleira (o `modelo*.md` da pasta ou `adr/0000-modelo.md`; Caso, o esqueleto de [`cases/README.md`](../cases/README.md)). To-do e sistema do Mapa: um arquivo por item, e o índice se regera ([receitas no `AGENTS.md`](../AGENTS.md#receitas)).
4. Ao terminar, rode a Portaria em cada arquivo novo. Critério de término: cada arquivo tem um destino, e a raiz do repo operacional não ganhou `.md` novo.
5. Antes do commit, o [Caminho mínimo](../AGENTS.md#caminho-mínimo). Se o time liga a [Revisão cega](revisao-cega.md) e o [Ensaio](#ensaio), eles entram também.

## Portaria

Para cada arquivo novo, um destino. Antes de criar Documento, procure o do assunto e edite-o: a ordem das perguntas está em [Onde gravar](../AGENTS.md#onde-gravar).

- **Documento**: ainda deve ser verdade amanhã. Commit no repo do sistema (ou no Vigente, se for do time), no mesmo commit da mudança de código quando houver uma. Neste repo: [Etiqueta e Vínculo](#etiqueta-e-vínculo).
- **Caso**: narrativa datada, única, e o Documento da conclusão já existe ou nasce neste movimento. Commit em `cases/AAAA/` neste repo. Fora da Publicação. [Etiqueta e Vínculo](#etiqueta-e-vínculo).
- **Rascunho**: o resto (mensagem de chat ou de card, relatório duplicado, bloco de notas do agente). Fica em `_scratch/` e não se commita; apagar ao terminar fica a critério de quem abriu a Sessão.

Default: Rascunho. Caso exige narrativa única *e* Documento já resolvido. Não crie `cases/` no início da Sessão.

Exceção, se o time registra incidente: o Caso aberto nasce durante a crise. Regra em [`incidente.md`](incidente.md).

## Revisão cega

Antes do commit, um agente novo, que não viu a Sessão, lê o Documento com uma checklist e aponta o que corrigir. Escopo, rodadas, checklists e o prompt do revisor: [`revisao-cega.md`](revisao-cega.md).

## Ensaio

Documento com bloco de comando (Runbook, Bootstrap, Padrão ou README), no escopo da Revisão cega ([Escopo e rodadas](revisao-cega.md#escopo-e-rodadas)): antes do commit, o autor (não o revisor, que é só leitura) roda de verdade, no shell do time ([`AGENTS.md`](../AGENTS.md#caminho-mínimo)), cada bloco que só lê, no ambiente mais baixo que o Documento cobre (dev, quando houver). Bloco que escreve, ou que depende de estado que um bloco de escrita cria, passa pela checagem de sintaxe do shell (`zsh -n` ou `bash -n`) com os placeholders trocados por valores de exemplo, e entra no Registro como pulado. Sem ambiente para rodar: só a checagem de sintaxe, e o Registro diz `Ensaio: só zsh -n` (ou `bash -n`). O que falha no Ensaio se corrige no Documento, não numa nota ao lado.

## ADR

Grave um ADR só se os três forem verdade: difícil de reverter, surpreendente sem o contexto, resultado de um trade-off real. ADR de plataforma → `adr/` neste repo ([`adr/README.md`](../adr/README.md)). ADR de um sistema → `docs/adr/` naquele repo.

## Publicação

Só Guia vira Publicação. Destino: `<destino da Publicação>`. A Sessão publica um Guia por vez, e só depois que `<dono do repo>` aprova a prévia da página. O resto do Vigente, Caso e Rascunho não entram na Publicação. Outro time não é leitor deste git: a interface dele é a Publicação ou o handoff que o time cola.

## Links em Documentos vigentes

Ao escrever ou atualizar um Documento, cada ferramenta ou produto nomeado leva o link oficial (repo do projeto e/ou documentação do vendor). Cópia neste repo é Snapshot do time; a fonte que muda é o upstream. Sem link só se for artefato interno sem upstream.

Cada bloco de ferramenta no Vigente termina com `Verificado em AAAA-MM-DD.` quando houver oficial. Atualize a data só depois de conferir o upstream. Use o termo **Verificado em** (está no `CONTEXT.md`).

## Porquê de cada decisão

É premissa de todo repo da árvore: muita gente usa estes repos para aprender e estudar, e quem aprende precisa do porquê tanto quanto do quê.

Cada decisão ou convenção que um Documento afirma (uma regra, um nome, um formato, um passo que parece arbitrário) leva o porquê onde o leitor a encontra: uma frase ali, e a fonte quando houver (doc oficial, ADR, Caso). O raciocínio longo e as alternativas descartadas ficam no ADR, e o Documento aponta para ele. Sem o porquê, quem vem depois não sabe se a regra ainda vale, e a remove ou a segue às cegas.

O repo documenta a própria estrutura do mesmo jeito: por que cada pasta e cada arquivo da raiz existe está em [O que mora aqui](../README.md#o-que-mora-aqui), e os arquivos da árvore de repos (`LINEAGE.md`, arquivo de respostas do copier, `bootstrap/<ferramenta>/`, `install.sh`) em [De onde vem este repo](../README.md#de-onde-vem-este-repo). Pasta ou arquivo novo na raiz entra lá no mesmo commit.

## Etiqueta e Vínculo

Neste repo, ao gravar ou atualizar Bootstrap, Padrão, Runbook, Guia ou Caso.

**Etiqueta**: só frontmatter YAML `tags:`, e só slug da lista fechada de [`etiquetas.md`](etiquetas.md). Máximo 4. Produto (ou protocolo, quando o procedimento é o protocolo) que o Documento opera ou afirma. Serviço de um provedor de nuvem → prefixo do provedor, no formato `<provedor>-<produto>` (exemplos: `aws-s3`, `gcp-gke`). Não: prateleira, vendor solto (`aws`), CLI de passagem (`kubectl`, `git`), produto só citado na fronteira, wikilink, `#` no corpo.

```yaml
---
tags:
  - <etiqueta>
---
```

Mapa (e os arquivos de `systems/`), To-do (`todo/`), README, CONTEXT, AGENTS e ADR sem produto → sem Etiqueta. Documento de prateleira ou Caso sem produto (um Padrão de processo, por exemplo) também: apague do molde o frontmatter inteiro, do primeiro ao segundo `---`.

Slug novo: o primeiro Documento do produto o registra em [`etiquetas.md`](etiquetas.md), no mesmo commit.

### Vínculo

Markdown `[texto](path.md)` para outro Documento deste repo. Não wikilink.

- **Runbook** → Mapa (`systems.md`) nos sistemas que a atividade toca + cada Documento que a fronteira nomeia.
- **Padrão** → Mapa + cada Padrão ou Runbook que "o que não é" aponta.
- **Bootstrap** → o outro Bootstrap que cita.
- **Guia** → o Runbook ou Bootstrap do time sobre o mesmo assunto.
- **Sistema do Mapa** (`systems/`) → o Runbook e o Padrão dele, no campo `Docs`.
- **Caso** → o Documento da conclusão; Etiquetas do mesmo assunto.
- Não exigir README nem CONTEXT.

## Runbook

Passo em produto de nuvem ou SaaS que não entra por git tem console (UI) e CLI, com o mesmo efeito. Molde: [`runbooks/modelo-em-fases.md`](../runbooks/modelo-em-fases.md) (variáveis no início, Go/No-go por fase, histórico em apêndice). Procedimento de uma fase só: [`runbooks/modelo-simples.md`](../runbooks/modelo-simples.md) (Antes, Passos, Conferir, Voltar atrás, Histórico).

Mudança que entra por git (infraestrutura como código, manifest de GitOps, config versionada) fica no git: o Runbook diz o pull request, não o comando que escreve por fora.

Um caminho só quando a API não existe, ou quando o outro caminho já está proibido. O texto diz o motivo.

## Grafo no Obsidian e Ponteiro

- Grafo de Vínculos no Obsidian (opcional): [`obsidian.md`](obsidian.md).
- `AGENTS.md` curto que cada repo operacional ganha para apontar para cá: [`ponteiro.md`](ponteiro.md).

## To-do

Um arquivo por To-do em `todo/`, com o prefixo `agentes-`; índice em [`todo.md`](../todo.md). Todos os que citam este Padrão no campo Padrão: `grep -rl --include='*.md' '^- \*\*Padrão:\*\*.*/agentes\.md' todo/`.
