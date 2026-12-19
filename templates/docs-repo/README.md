# Documentação do time `<time>`

Repo `<nome do repo>`. Fonte em git. Destino da Publicação (recorte do Vigente, não o original): `<destino da Publicação>`.

O agente começa pelo [`AGENTS.md`](AGENTS.md) ([quem o lê sozinho](patterns/documentacao.md#layout)). Glossário: [`CONTEXT.md`](CONTEXT.md).

O obrigatório é o [Caminho mínimo](AGENTS.md#caminho-mínimo): prateleira e molde, os índices, `--check`, `--placeholders` e o commit. Opcionais, que o time liga ou deixa de lado: Revisão cega e Ensaio, skills do Matt Pocock, grafo no Obsidian, Publicação e incidente ([`patterns/incidente.md`](patterns/incidente.md)).

## Comece aqui

- O que está pendente: [`todo.md`](todo.md). Os sistemas, com dono e Documentos de cada um: [`systems.md`](systems.md). Todos os Documentos, com uma frase cada: o [Índice](#índice). Os termos: [`CONTEXT.md`](CONTEXT.md#termos-do-dia-a-dia).
- Quando escrever o quê (o primeiro que servir; a tabela completa é [Onde gravar](AGENTS.md#onde-gravar)):
  - Já existe Documento do assunto: edite-o, não crie outro.
  - Procedimento que o time repete: Runbook. Regra de como o time faz: Padrão. Passo a passo para quem é de fora do time: Guia.
  - Decisão difícil de reverter: ADR. O que aconteceu, com data: Caso. O que falta fazer: To-do.
  - Só de um sistema: no repo dele. Na dúvida: não commite (é Rascunho).

<!-- MODELO_INI: apague daqui até MODELO_FIM depois do primeiro commit -->

## Como usar este modelo

Apague esta seção (de `MODELO_INI` a `MODELO_FIM`) depois do primeiro commit.

1. Este modelo vem da pasta `templates/docs-repo` do repo [ai-stack](https://github.com/brunoAge/ai-stack), a origem dele; depois da cópia, o repo novo não depende do ai-stack. Clone o ai-stack, ou baixe o ZIP (**Code** → **Download ZIP**, [como](https://docs.github.com/en/repositories/working-with-files/using-files/downloading-source-code-archives)) e descompacte. Depois copie a pasta para o repo novo com `cp -a`, que leva os arquivos ocultos (`.gitignore`, `.gitattributes`, `.gitkeep`):

   ```zsh
   git clone https://github.com/brunoAge/ai-stack.git ~/git/ai-stack   # ou use a pasta do ZIP
   mkdir -p ~/git/<nome do repo>
   cp -a ~/git/ai-stack/templates/docs-repo/. ~/git/<nome do repo>/
   cd ~/git/<nome do repo> && git init
   ```

2. Troque os placeholders. Cada um aparece entre `<` e `>`. Em prosa, as crases saem junto com o placeholder (`` time `<time>` `` vira `time Infra`); em nome de repo, comando ou caminho, ficam, como código (`` Repo `<nome do repo>` `` vira ``Repo `docs-infra` ``):

   | Placeholder | O que vai no lugar |
   |---|---|
   | `<nome do repo>` | Nome deste repo de docs |
   | `<time>` | O time dono deste repo (o Leitor primário) |
   | `<dono do repo>` | Quem responde pelo repo: aprova a prévia da Publicação e recebe os pontos abertos da Revisão cega; no exemplo da seção Git, commita na `main` e revisa os pull requests |
   | `<regra de Git do time>` | Quem commita direto na `main` e quem abre pull request, em [`patterns/documentacao.md`](patterns/documentacao.md#git). O exemplo ao lado serve como está |
   | `<partes opcionais que o time usa>` | As partes opcionais que o time liga (Revisão cega e Ensaio, skills, Obsidian, Publicação, incidente), ou "nenhuma", no [Caminho mínimo](AGENTS.md#caminho-mínimo). Sem incidente, apague também o que [`patterns/incidente.md`](patterns/incidente.md) diz |
   | `<shell do time: bash ou zsh>` | O shell em que o time roda os comandos e o Ensaio, no [Caminho mínimo](AGENTS.md#caminho-mínimo). Os blocos dos moldes vêm marcados `zsh` |
   | `<tracker>` | O issue tracker do time ([GitHub Issues](https://docs.github.com/en/issues), [Jira](https://www.atlassian.com/software/jira), [Linear](https://linear.app/docs) etc.) |
   | `<projeto do tracker>` | O projeto (ou repo) padrão dos cards, com o formato da chave (`ABC-123`, `#123`) |
   | `<destino da Publicação>` | Onde a Publicação sai ([Confluence](https://www.atlassian.com/software/confluence), wiki, site). Sem Publicação: "nenhum", e deixe a Publicação fora de `<partes opcionais que o time usa>`; o Guia fica só neste repo |
   | `<tipo padrão>` | O tipo de card padrão no tracker (Task, Tarefa, Issue), em `docs/agents/issue-tracker.md` |
   | `Verificado em` com `<AAAA-MM-DD>` e o texto ao lado | Abra os links oficiais daquela linha, confira e ponha a data de hoje e o que conferiu. Em `systems.md`, sem sistema ainda: a data e "nenhum sistema ainda"; no primeiro sistema, troque (receita Sistema novo do [`AGENTS.md`](AGENTS.md#receitas)) |

   Para achar os que faltam, rode na raiz até sair `Nenhum placeholder.`:

   ```zsh
   python3 bootstrap/scripts/indices.py --placeholders
   ```

   Ele não olha esta seção nem os moldes: os `<...>` deles se trocam a cada cópia. O que mais ele acusa: [Scripts](bootstrap/README.md#scripts).

3. A lista de [`patterns/etiquetas.md`](patterns/etiquetas.md) começa com `(nenhuma)`: o primeiro Documento de cada produto cria o slug e o registra lá, no mesmo commit, no lugar de `(nenhuma)`.
4. Mantenha os exemplos (`todo/agentes-exemplo-primeiro-todo.md` e a pasta `systems/01-exemplo/`) até o primeiro item real: o primeiro commit pode levá-los como vieram, e o `--placeholders` não os acusa. Depois, o To-do de exemplo se fecha como qualquer To-do, e a pasta do exemplo vira a primeira seção real: receitas Fechar To-do e Seção nova do Mapa, em [`AGENTS.md`](AGENTS.md#receitas). Os `.gitkeep` seguram as pastas vazias, que o script precisa.
5. Opcional: as [skills do Matt Pocock](https://github.com/mattpocock/skills). Com elas, rode uma vez `/setup-matt-pocock-skills` com as respostas de [`patterns/skills-matt.md`](patterns/skills-matt.md#setup), e confira o resultado contra os arquivos deste modelo (o wizard pode reescrever `docs/agents/`). Sem elas, os `docs/agents/*.md` deste modelo já servem, e o grill segue [Como roda](patterns/skills-matt.md#como-roda).
6. `docs/agents/` está em inglês, como o wizard das skills grava. O agente lê em qualquer língua: traduzir é opcional, mas o wizard, se rodar de novo, regrava em inglês.
7. Confira, na raiz, sem regerar nada: `python3 bootstrap/scripts/indices.py --check`, `python3 bootstrap/scripts/indices.py --placeholders` e `python3 -m unittest discover -s bootstrap/scripts`. Se o `--check` acusar índice velho, rode `python3 bootstrap/scripts/indices.py`; link quebrado, corrija o link.

<!-- MODELO_FIM -->

## O que mora aqui

As pastas têm nome em inglês: o **Mapa** é [`systems.md`](systems.md) (um arquivo por sistema em `systems/`), os **Casos** ficam em [`cases/`](cases/README.md), os **Padrões** em `patterns/`.

- **Mapa**: [`systems.md`](systems.md), índice gerado de `systems/` (um arquivo por sistema já revisado, por seção). Snapshot, com `Verificado em`.
- **To-do**: [`todo.md`](todo.md), índice gerado de `todo/` (um arquivo por item, com o prefixo do Documento dono).
- **Bootstrap**: uma vez por máquina, em [`bootstrap/`](bootstrap/README.md).
- **Padrão**: como o time trabalha, em `patterns/`.
- **Runbook**: abre quando a atividade acontece, em [`runbooks/`](runbooks/README.md).
- **Guia**: para quem não é do time fazer sozinho, em [`guias/`](guias/README.md).
- **ADR**: decisões de plataforma, em [`adr/`](adr/README.md).
- **Casos**: narrativas datadas depois da Portaria, em [`cases/`](cases/README.md) (`cases/AAAA/`). Fora da Publicação.

O Documento canônico de um sistema (README operacional, `CONTEXT.md`, ADR daquele sistema) mora no repo do sistema. Como criar cada um: [Receitas](AGENTS.md#receitas).

## Índice

Gerado por `python3 bootstrap/scripts/indices.py` do título e da primeira frase de cada Documento ([regra](patterns/indices.md#regerar)); não edite à mão.

<!-- GERADO_INI: não edite à mão; rode python3 bootstrap/scripts/indices.py -->

### Padrão

- [Padrão de documentação para agentes](patterns/agentes.md) — Como uma Sessão grava texto.
- [Documentação com a stack de IA](patterns/documentacao.md) — Como o time cria Documento com um agente de IA (Claude Code, Cursor ou outro que leia `AGENTS.md`).
- [Etiquetas registradas](patterns/etiquetas.md) — A lista fechada de Etiquetas do repo: Etiqueta só vale se estiver aqui.
- [Incidente (opcional)](patterns/incidente.md) — Como o time registra um incidente enquanto ele acontece: o Caso aberto, a Passagem e as Pendências.
- [Um arquivo por item e os índices gerados](patterns/indices.md) — Como To-do e sistema do Mapa viram um arquivo por item, e como o `indices.py` gera os índices `todo.md`, `systems.md` e a lista de Documentos do README.
- [Grafo no Obsidian (opcional)](patterns/obsidian.md) — Como ver o grafo de Vínculos deste repo no Obsidian: abra a pasta do clone como vault.
- [Ponteiro nos outros repos](patterns/ponteiro.md) — Como um repo operacional aponta para este: um `AGENTS.md` curto, instalado na visita a esse repo.
- [Revisão cega](patterns/revisao-cega.md) — Como um agente novo revisa um Documento antes do commit.
- [Skills do Matt Pocock (opcional)](patterns/skills-matt.md) — Como o time usa as skills do Matt Pocock numa Sessão de documentação: o setup uma vez por repo e o grill.

### Runbook

(nenhum item ainda)

### Guia

(nenhum item ainda)

### Bootstrap

(nenhum item ainda)

### ADR

(nenhum item ainda)

### Caso

(nenhum item ainda)

<!-- GERADO_FIM -->
