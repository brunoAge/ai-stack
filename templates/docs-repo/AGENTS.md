## Documentação

Premissa: muita gente usa estes repos para aprender e estudar. Toda decisão e convenção diz por que existe, com a fonte quando houver, e o repo explica a própria estrutura ([`patterns/agentes.md`, Porquê de cada decisão](patterns/agentes.md#porquê-de-cada-decisão)).

Antes de tudo, na raiz: `python3 bootstrap/scripts/indices.py --placeholders`. Se a lista tiver `CONTEXT.md` ou `docs/agents/`, o modelo ainda não foi preenchido: pare e peça a quem cuida do repo, `<dono do repo>`, para trocar os placeholders. Placeholder num Documento que você grava: troque antes do commit. Fato que você não tem (comando, host, produto): pergunte; não invente comando num Runbook; se não der para perguntar, deixe um placeholder (`<...>`), que o `--placeholders` barra no commit.

Use os termos de [`CONTEXT.md`](CONTEXT.md#termos-do-dia-a-dia). Regras de gravação: [`patterns/agentes.md`](patterns/agentes.md); leia só a seção que a tarefa pede. Receita da Sessão (Workspace, Layout, Git): [`patterns/documentacao.md`](patterns/documentacao.md). Skills opcionais (setup e grill): [`patterns/skills-matt.md`](patterns/skills-matt.md).

Idioma: escreva todo Documento, Caso e To-do no `Document language` do `LINEAGE.md`, mesmo que este modelo esteja em outro: quem lê o repo é quem o escolheu quando ele nasceu. Os termos de `CONTEXT.md`, os nomes de campo (`- **To-do:**`) e os marcadores dos índices ficam como estão: os scripts os leem. O chat segue a rule de cada pessoa.

### Onde estou

Leia antes de gravar, porque o mesmo texto vale num Template repo e num Docs repo, e o que fazer muda. Os nomes de campo do `LINEAGE.md` (`Kind`, `Purpose`, `Never promote`...) ficam em inglês em qualquer idioma: são identificadores que as skills e os scripts leem, como os termos da árvore. O `LINEAGE.md`, na raiz, diz o repo, o tipo (`Kind`: Template repo ou Docs repo), o Parent repo e o `Document language`; o arquivo de respostas do copier que ele aponta é a fonte da verdade. Num Template repo não há Documento: mude o modelo e lance versão com a skill `release-template`, sem preencher placeholders, que são dos Docs repos que nascem dele.

### O que é herdado e o que é do time

Arquivo no mesmo caminho do Parent repo é herdado (Inherited file; reescrito pelo time, é Override); o resto é a Team layer ([termos](CONTEXT.md#árvore-de-repos)). A lista, arquivo por arquivo: skill `update-docs-repo` no modo `status`. Importa antes de editar: a Template update só mexe no herdado, e a edição num Override volta a cada atualização como mescla, às vezes com conflito; uma mudança daqui só sobe por Promotion.

### Como validar

Na raiz: os passos 2 e 3 do [Caminho mínimo](#caminho-mínimo) e `python3 -m unittest discover -s bootstrap/scripts`. Antes de uma Promotion, no clone do Parent repo: `python3 bootstrap/scripts/nao_sobe.py --lineage <este repo>/LINEAGE.md main..HEAD` (quando o Parent repo é o ai-stack, o script fica em `templates/docs-repo/bootstrap/scripts/`). Num Template repo, antes da tag: `python3 bootstrap/scripts/sem_migracao.py` ([Scripts](bootstrap/README.md#scripts)).

### Onde gravar

Responda na ordem; o primeiro "sim" é o destino. Uma Sessão pode render mais de um: o procedimento num Documento e a narrativa do dia num Caso. O que ficou por fazer vira To-do, e sistema revisado vira arquivo do Mapa ([Receitas](#receitas)). Quem decide no fim, arquivo por arquivo, é a [Portaria](patterns/agentes.md#portaria).

| # | Pergunta | Destino |
|---|---|---|
| 0 | Já existe Documento do assunto? Procure antes pelo índice do README, pela Etiqueta e pelo nome ([Achar](patterns/indices.md#achar)) | Edite esse Documento; não crie outro |
| 1 | É procedimento que o time repete (deploy, troca, problema conhecido) e vale para o time ou para mais de um sistema? | Runbook, em `runbooks/` |
| 2 | É regra, ou Alvo, de como o time faz? | Padrão, em `patterns/` |
| 3 | Quem lê é de fora do time e vai fazer sozinho? | Guia, em `guias/` |
| 4 | É decisão difícil de reverter, surpreendente sem o contexto e com trade-off real? | ADR: `adr/` se é de plataforma; `docs/adr/` no repo do sistema se é de um sistema ([ADR](patterns/agentes.md#adr)) |
| 5 | É narrativa datada do que aconteceu, única, e o Documento da conclusão já existe ou nasce agora? | Caso, em `cases/AAAA/` |
| 6 | É procedimento ou estado de um sistema só? | O README operacional (ou o `CONTEXT.md`, o `docs/adr/`) no repo do sistema, não aqui ([Sessão](patterns/agentes.md#sessão), passo 3); no Mapa, o campo `Docs` do sistema aponta para lá |
| 7 | Nenhuma, ou na dúvida | Rascunho, em `_scratch/` ([Portaria](patterns/agentes.md#portaria)) |

### Caminho mínimo

O obrigatório para qualquer time, na raiz:

1. Documento novo só depois de procurar o que já existe, e nasce na prateleira certa ([Onde gravar](#onde-gravar)), do molde dela ([Receitas](#receitas)); depois de criar, mudar ou apagar arquivo, `python3 bootstrap/scripts/indices.py`.
2. `python3 bootstrap/scripts/indices.py --check` sai 0 e sem aviso (o aviso de Etiqueta não muda a saída, mas corrija-o).
3. `python3 bootstrap/scripts/indices.py --placeholders` diz `Nenhum placeholder.` Os dois passos têm de sair limpos: um não vê o que o outro vê ([Scripts](bootstrap/README.md#scripts)).
4. Commit no caminho da seção [Git](patterns/documentacao.md#git) de `patterns/documentacao.md` (quem commita na `main`, quem abre pull request).

Opcional, o time liga o que quiser: a [Revisão cega](patterns/revisao-cega.md) e o [Ensaio](patterns/agentes.md#ensaio) (entre o passo 3 e o 4), as [skills do Matt Pocock](patterns/skills-matt.md), o [grafo no Obsidian](patterns/obsidian.md), a [Publicação](patterns/agentes.md#publicação) e o [incidente](patterns/incidente.md). Este time liga: `<partes opcionais que o time usa>`.

Shell do time: `<shell do time: bash ou zsh>`. O Ensaio roda nele. Os blocos de comando dos moldes vêm marcados `zsh`.

## Receitas

Comandos na raiz. A regra de cada item (dono, prefixo, campos): [`patterns/indices.md`](patterns/indices.md).

**To-do novo:**

1. Ache o Documento dono (em `patterns/`, `runbooks/` ou `guias/`) e o nome `todo/<prefixo>-<assunto>.md` ([Regra](patterns/indices.md#regra)).
2. O arquivo começa com os três campos (na linha To-do, o nome do sistema como está no Mapa, para o grep achar); embaixo, o que falta e o aceite:

   ```markdown
   - **To-do:** <o que falta, numa linha>
   - **Padrão:** [`<dono>.md`](../<prateleira>/<dono>.md)
   - **Card:** —
   ```

3. `python3 bootstrap/scripts/indices.py`.

**Fechar To-do:** apague o arquivo; se o fechamento trouxe decisão ou narrativa nova, registre-a num Caso (senão, só apague); rode `python3 bootstrap/scripts/indices.py`.

**Sistema novo:**

1. Escolha a seção em `systems/<NN>-<seção>/` e leia o campo `Colunas` do `_secao.md` dela.
2. Crie `systems/<NN>-<seção>/<sistema>.md` com um campo `- **<Coluna>:** valor` por coluna, na mesma ordem.
3. Atualize o `Verificado em` de `systems.md` (a data e o que conferiu): no primeiro sistema, ele sai de "nenhum sistema ainda".
4. `python3 bootstrap/scripts/indices.py`.

**Seção nova do Mapa:**

1. A seção agrupa por área, por plataforma ou por time dono. A primeira seção real fica com a pasta do exemplo: `mv systems/01-exemplo systems/01-<seção>`, troque o título e o texto do `_secao.md` e troque `exemplo-sistema.md` pelo primeiro sistema (receita acima). Enquanto a pasta só tem `exemplo-sistema.md`, ela fica como veio; com o primeiro sistema real nela, o `--placeholders` acusa o título `Exemplo`. As outras: `mkdir systems/<NN>-<seção>`, com o próximo `NN` (`02`, `03`).
2. Na pasta nova (não na do exemplo, que já tem), crie o `_secao.md`:

   ```markdown
   # <Título da seção>

   - **Colunas:** Sistema | Status | Dono | Onde | Docs | Uma frase

   <Texto da seção.>

   <!-- tabela -->
   ```

3. Grave o primeiro sistema (receita acima) e rode `python3 bootstrap/scripts/indices.py`.

**Documento novo:** copie o molde e troque cada `<...>`:

| Prateleira | Comando |
|---|---|
| Padrão | `cp patterns/modelo.md patterns/<assunto>.md` |
| Runbook | `cp runbooks/modelo-simples.md runbooks/<atividade>.md` (uma fase), ou `modelo-em-fases.md` (várias fases, passo que não volta) |
| Guia | `cp guias/modelo.md guias/<tarefa>.md` |
| Bootstrap | `cp bootstrap/modelo.md bootstrap/<assunto>.md` |
| ADR | `cp adr/0000-modelo.md adr/<NNNN>-<slug>.md` |
| Caso | o esqueleto de [`cases/README.md`](cases/README.md#esqueleto-de-um-caso) em `cases/<AAAA>/<slug>.md` |

Depois: Etiqueta e Vínculo (slug novo: registre a Etiqueta em [`patterns/etiquetas.md`](patterns/etiquetas.md), no mesmo commit; Documento sem produto: apague do molde o frontmatter `tags:` inteiro), `python3 bootstrap/scripts/indices.py` e os passos de antes do commit. A primeira frase depois do título diz o que o Documento cobre: ela vai para o índice do README.

**Achar Documento, To-do ou sistema:** [`patterns/indices.md`](patterns/indices.md#achar).

## Agent skills

### Issue tracker

Cards em `<tracker>` (projeto `<projeto do tracker>`). Índice de To-do do time: [`todo.md`](todo.md), gerado ([Receitas](#receitas)). Ver `docs/agents/issue-tracker.md`.

### Triage labels

Roles canônicos 1:1 como labels do tracker. Ver `docs/agents/triage-labels.md`.

### Domain docs

Single-context: `CONTEXT.md` + `adr/` na raiz (não `docs/adr/`). Ver `docs/agents/domain.md`.
