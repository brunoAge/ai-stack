# Documentação do time `<time>`

Repo `<nome do repo>`. Fonte em git. Destino da Publicação (recorte do Vigente, não o original): `<destino da Publicação>`.

Premissa: muita gente usa estes repos para aprender e estudar. Toda decisão e convenção diz por que existe, com a fonte quando houver, e o repo explica a própria estrutura ([`patterns/agentes.md`, Porquê de cada decisão](patterns/agentes.md#porquê-de-cada-decisão)).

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

1. Este modelo nasce com o [copier](https://copier.readthedocs.io) a partir do Parent repo (o [ai-stack](https://github.com/brunoAge/ai-stack) ou um Template repo que nasceu dele), de preferência pela skill `new-docs-repo`. O repo novo guarda o Parent repo no `LINEAGE.md` e recebe as atualizações pela `update-docs-repo`; o que é do time não muda, e nada dele sai do repo sem Promotion. À mão, com o copier 9.19.1 (o `install.sh` do Parent repo o instala):

   ```zsh
   copier copy --trust <Parent repo> ~/git/<nome do repo>
   cd ~/git/<nome do repo> && git init -b main && git add -A
   git commit -m "chore: copy <Parent repo> <_commit do arquivo de respostas>"
   ```

   O `copier copy` assim faz cada pergunta; com `--defaults` e `-d chave=valor` (como a skill faz), as respostas vão de uma vez. O `--trust` deixa o modelo rodar o código das `_migrations` na máquina ([recursos inseguros](https://copier.readthedocs.io/en/stable/configuring/#unsafe)): só para o ai-stack e os Template repos que nasceram dele. O Parent repo precisa de uma tag de versão (`vX.Y.Z`): o copier copia da última tag e a atualização vai de tag em tag, então sem tag não há base estável para a mescla de três vias. A primeira tag (`v1.0.0`) vem da skill `release-template`. Sem tag o copier ainda copia, do que estiver no branch padrão, e grava um commit solto; quando o Parent repo puser a tag num commit mais antigo, o `copier update` se recusa a ir para ela ("Downgrades are not supported") até sair uma tag mais nova. Por isso a skill `new-docs-repo` recusa Parent repo sem tag.

   O primeiro commit é a cópia pura porque ele é a base de toda mescla de três vias depois: a edição do time é o que mudou desde os bytes do próprio Parent repo. Ele é a cópia pura; o preenchimento (os passos abaixo) vem no seguinte. Num Template repo, pare aqui: os placeholders e esta seção ficam para os Docs repos que nascem dele.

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

Cada pasta existe para uma pergunta do [Onde gravar](AGENTS.md#onde-gravar) ter um lugar só, e cada arquivo da raiz, para uma ferramenta ou um leitor achá-lo sem procurar:

- **Mapa**: [`systems.md`](systems.md), índice gerado de `systems/` (um arquivo por sistema já revisado, por seção). Snapshot, com `Verificado em`. Um arquivo por sistema para dois Documentos não brigarem pela mesma linha no merge.
- **To-do**: [`todo.md`](todo.md), índice gerado de `todo/` (um arquivo por item, com o prefixo do Documento dono). Pelo mesmo motivo do Mapa ([`patterns/indices.md`](patterns/indices.md)).
- **Bootstrap**: uma vez por máquina, em [`bootstrap/`](bootstrap/README.md), à parte porque se lê na instalação, não no dia a dia; os scripts do repo moram em `bootstrap/scripts/`.
- **Padrão**: como o time trabalha, em `patterns/`, para a regra ter um dono e não se repetir em cada Runbook.
- **Runbook**: abre quando a atividade acontece, em [`runbooks/`](runbooks/README.md), separado do Padrão porque é passo a passo, não regra.
- **Guia**: para quem não é do time fazer sozinho, em [`guias/`](guias/README.md), à parte porque o leitor e a Publicação são outros.
- **ADR**: decisões de plataforma, em [`adr/`](adr/README.md), para o porquê longo não inchar o Padrão.
- **Casos**: narrativas datadas depois da Portaria, em [`cases/`](cases/README.md) (`cases/AAAA/`). Fora da Publicação. À parte porque contam o que aconteceu, não o que vale hoje.
- **Config das skills**: `docs/agents/`, onde as skills do Matt Pocock leem o tracker, as etiquetas de triagem e onde ficam glossário e ADR; não é Documento ([`patterns/documentacao.md`](patterns/documentacao.md#layout)).
- **Agente e glossário**: `AGENTS.md` (a primeira coisa que o agente lê) e `CONTEXT.md` (os termos), na raiz porque as ferramentas os procuram lá.
- **Git**: `.gitignore` (tira `_scratch/` e o que não é Documento) e `.gitattributes` (mescla os índices gerados sem conflito).
- **Linhagem**: `LINEAGE.md` e o arquivo de respostas do copier (`.copier-answers.yml`; num Template repo, `.copier-answers.org.yml`), para saber de onde o repo veio e receber atualizações ([De onde vem este repo](#de-onde-vem-este-repo)).
- **Stack de IA**: `bootstrap/cursor/`, `bootstrap/claude-code/`, `bootstrap/kiro/` e o `install.sh` da raiz, para cada máquina do time ter as mesmas rules, subagentes e skills. Com Org layer, o `bootstrap/org-layer.txt` diz quais peças dela são obrigatórias e quais opcionais ([Bootstrap](bootstrap/README.md)).
- **Só num Template repo**: `copier.yml` (as perguntas e o que fica de fora para os repos que nascem dele), os arquivos `.tmpl` (renderizados um nível abaixo) e o `CHANGELOG.md` das versões.

O Documento canônico de um sistema (README operacional, `CONTEXT.md`, ADR daquele sistema) mora no repo do sistema. Como criar cada um: [Receitas](AGENTS.md#receitas).

## De onde vem este repo

O `LINEAGE.md` diz o Parent repo, o tipo do repo (Template repo ou Docs repo), o Document language e o que nunca sai daqui (`Never promote`). Arquivo no mesmo caminho do Parent repo é herdado; o resto é a Team layer ([termos](CONTEXT.md#árvore-de-repos)). Atualizar: skill `update-docs-repo` (com `status`, a lista do que é herdado). Levar uma mudança para o Parent repo: Promotion, um pull request lá, conferido antes pelo `python3 bootstrap/scripts/nao_sobe.py`. A stack de IA de cada ferramenta vem em `bootstrap/cursor/`, `bootstrap/claude-code/` e `bootstrap/kiro/`; `bash install.sh`, na raiz, a instala no HOME.

Por que assim: um só Parent repo para cada repo deixa a atualização num caminho só, sem dois modelos brigando pelo mesmo arquivo; o copier faz a mescla de três vias e as migrações, em vez de um script próprio; e o `LINEAGE.md` existe porque o arquivo de respostas é para o copier, não para quem lê. O raciocínio e as alternativas descartadas: [ADR 0001 do ai-stack](https://github.com/brunoAge/ai-stack/blob/main/docs/adr/0001-docs-tree-with-copier.md).

**Para quem programa.** É herança simples: cada repo tem um único Parent repo. O Template repo é a classe abstrata (só modelo, nenhum Documento); o Docs repo, a classe final (ninguém herda dele). Reescrever um arquivo herdado é o Override. A interface comum, o polimorfismo, é o mesmo layout de `bootstrap/`, o mesmo `install.sh` e as mesmas skills em qualquer repo da árvore. Sobrecarga não se aplica. Onde a analogia quebra: a atualização não é automática (é como recompilar contra a versão nova do Parent repo, quando o dono quer), e o filho pode remover um arquivo herdado.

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
