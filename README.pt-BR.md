# ai-stack (pt-BR)

Resumo em português. Opções, lista de peças, notas, pins, créditos e links ficam no [README](README.md) (em inglês); os termos, no [glossário](GLOSSARY.md).

O ai-stack é duas coisas: um instalador da minha stack de IA para programar e a raiz de uma [árvore de repos de docs](#repos-de-docs) (o `copier copy` a partir daqui cria um Template repo ou um Docs repo, que leva esta stack em `bootstrap/` e recebe as atualizações dela depois).

Premissa deste repo e de todo repo que nasce dele: muita gente usa estes repos para aprender e estudar, então cada decisão e convenção diz por que existe, com a fonte quando houver, e cada repo explica a própria estrutura. O raciocínio longo fica nos [ADRs](docs/adr/). Por que existe cada pasta e arquivo da raiz deste repo: [Repo layout](README.md#repo-layout), no README.

O `./install.sh` põe rules, subagentes, skills e um hook do RTK (Rust Token Killer) na pasta de cada ferramenta que você escolher (`~/.cursor/`, `~/.claude/`, `~/.kiro/`), e instala a CLI da ferramenta escolhida que faltar: Cursor CLI, Claude Code e Kiro CLI. As três são opcionais, e a que você não escolheu fica exatamente como está ([Escolha as ferramentas](#escolha-as-ferramentas)).

As rules pessoais (`abbreviaturas`, `pt-br`, `horarios`, `shell-zsh`, `sudo-pkexec`, `model-budget`; a lista é `PERSONAL_RULES` no `install.sh`) são hábitos meus e só entram com `--personal-rules` ou com um sim à pergunta do install. No `install.ps1` o parâmetro é `-PersonalRules`.

**Foi feita para as minhas máquinas e contas.** As rules pessoais e os slugs de modelo são escolhas minhas, não padrão. Leia "O que muda no seu HOME" e rode `./install.sh --dry-run` antes de instalar. No Windows nativo, rode `powershell -ExecutionPolicy Bypass -File .\install.ps1 -DryRun -Tools cursor` ([Windows](#windows)).

## Início rápido

```bash
git clone https://github.com/brunoAge/ai-stack.git && cd ai-stack
./install.sh --dry-run     # o plano; não grava nem baixa nada
./install.sh               # pergunta quais ferramentas e, depois, antes de cada sobrescrita, de cada instalador remoto e das rules pessoais
```

No Windows nativo, sem bash, os comandos do Cursor estão em [Windows](#windows).

### Escolha as ferramentas

Cursor CLI, Claude Code e Kiro CLI são opcionais, e nenhuma é o padrão. A máquina diz quais usa, e a stack configura só essas: a ferramenta que ficou de fora não recebe arquivo, hook, permissão, steering, instalador de CLI nem pergunta. A escolha é da máquina, não do repo, porque um repo de time serve gente que usa ferramentas diferentes ([decisão](docs/adr/0003-tools-chosen-per-machine.md)).

```bash
./install.sh --tools claude           # diz as ferramentas (sem terminal, como no shell de um agente, é o único jeito)
./install.sh                          # as próximas rodadas, o --yes e o /update-stack seguem as lembradas
./install.sh --tools kiro             # acrescenta uma depois
./install.sh --uninstall --only kiro  # tira uma: sai o que o install anotou dela, e a escolha junto
```

- O manifesto lembra a escolha na linha `tools <nomes>`. CLI no `PATH` aparece na pergunta como dica e nunca escolhe. Sem terminal, sem `--tools` e sem escolha lembrada, o script para com erro antes de gravar qualquer coisa.
- Máquina instalada por versão antiga não responde nada: valem as ferramentas de que o manifesto tem arquivos. Se o Kiro só foi configurado ali porque o `kiro-cli` estava no `PATH`, `./install.sh --uninstall --only kiro` o tira.
- As skills vão para a pasta de cada ferramenta escolhida (`~/.cursor/skills/`, `~/.claude/skills/`, `~/.kiro/skills/`), uma cópia em cada; as do Matt vão do mesmo jeito.
- Versões antigas punham as skills em `~/.agents/skills/`, que o Cursor e o Kiro leem sozinhos. O install deixa essas cópias como estão, e avisa que não são mais atualizadas. Para mudá-las de lugar: `./install.sh --uninstall --only skills` (antes, com `--dry-run`) e depois `./install.sh`.
- Pasta de uma ferramenta que é link para dentro de outra ferramenta, de `~/.agents` ou de uma pasta que não existe é pulada, com um aviso. No Windows nativo, o `install.ps1` grava através de `~\.cursor\skills` quando essa pasta é ponto de nova análise, inclusive uma junção para `~\.agents\skills`.
- Um limite: o Cursor lê `~/.claude/` sozinho. Um Cursor seu, que você não escolheu, pode rodar os hooks e carregar as skills e os subagentes que o Claude Code recebeu. Os hooks se desligam em Settings, Agents, Third-Party Imports; a CLI do Cursor não tem essa opção ([fontes](docs/adr/0003-tools-chosen-per-machine.md#consequences)).
- Como acrescentar uma ferramenta nova: [Add a tool](README.md#add-a-tool), no README em inglês.

### Peças opcionais

Três peças do Claude Code vêm do jeito de trabalhar do dono deste repo, e nem todo mundo trabalha assim. Estão aqui porque o padrão pode servir a outras pessoas, e desligadas porque cada uma muda o que as suas sessões fazem. O install cita as três numa linha e só as põe quando você pede:

```bash
./install.sh --only away-mode              # acrescenta uma (ou mais: --only away-mode,sessoes)
./install.sh                               # as próximas rodadas a mantêm atualizada
./install.sh --uninstall --only away-mode  # tira; as próximas rodadas não a trazem de volta
```

| Peça | O problema que resolve | Como se usa | O que custa |
|---|---|---|---|
| `away-mode` (modo ausente) | Você deixa uma sessão trabalhando, ela para no primeiro pedido de permissão, e na volta nada andou | Abra a sessão numa worktree do git, em modo auto, passe a tarefa, digite `/away-mode on` e saia. Ela pula o que precisaria do seu ok e lista no fim. Na volta: `/away-mode off`, leia o relatório, revise a branch e faça o push você mesmo ([passo a passo, em inglês](docs/claude-code.md#away-mode)) | Quase nada: o hook só roda num pedido de permissão ou num `git push` |
| `sessoes` | Uma sessão longa que faz tudo fica lenta e mistura assuntos, e várias abertas à mão são difíceis de acompanhar | Uma sessão principal conversa com você e abre outra em segundo plano para cada tarefa, cada uma na sua pasta ou worktree. Você pede "abre uma sessão naquele repo para fazer X", "como estão as outras?" ou "para aquela", também do celular, pelo [Remote Control](docs/claude-code.md#remote-control) | Cada sessão gasta a cota por conta própria, e as sessões em segundo plano ainda são prévia no Claude Code |
| `gnome-screen`, **só para GNOME** (não serve em KDE, macOS, Windows nem WSL) | O [controle de tela do próprio Claude Code](https://code.claude.com/docs/en/computer-use) não cobre Linux, e um guia com print de um menu precisa de alguém para abrir o menu e segurar | Você pede "tira um print do menu daquele ícone". Ela mostra os passos, você diz sim e larga o mouse, e ela abre o menu, tira o print e fecha. Não instala serviço, extensão nem pacote além do que o Ubuntu traz | A permissão de print que o GNOME grava vale para todo programa do seu usuário, por isso a skill a [desfaz](bootstrap/claude-code/skills/gnome-screen/SKILL.md#permission) no fim do trabalho, e o GNOME pergunta de novo no próximo. O Claude lê tudo o que está na tela. Não digita texto nem acha janela: para isso há projetos como o [computer-use-linux](https://github.com/agent-sh/computer-use-linux) e o [deskwright](https://pypi.org/project/deskwright/) (não testados aqui), que instalam mais coisa |

Máquina que já tem `away-mode` ou `sessoes`, de uma versão que as instalava para todos, continua com elas, e a rodada sem `--only` as mantém atualizadas.

### Antes de rodar

**Um repo por máquina.** O `install.sh` daqui é para a máquina que segue o ai-stack direto. Se o seu time ou a sua empresa tem um repo nascido dele, rode o `install.sh` de lá: ele instala esta stack mais as peças dos repos do meio, e instalar daqui trocaria os arquivos do time pelos genéricos. A primeira instalação daqui avisa. Depois dela, o manifesto sabe que repo a máquina segue, e o install de outro repo lista o que trocaria e pergunta; o `--yes` para ali, porque é o modo do agente, e o repo pode ser engano dele. Para mudar a máquina de repo de propósito, `--switch-repo`; vale também para o mesmo repo num caminho novo, porque o manifesto conhece o repo pelo caminho.

Precisa de `bash`, `curl`, `jq` e Node.js (`npx`) para as [skills do Matt Pocock](https://github.com/mattpocock/skills) (uma coleção pública de skills para agentes, do educador de TypeScript Matt Pocock). O `install.ps1` precisa de PowerShell e Git: clona o repo do Matt e não chama `npx`. Os instaladores oficiais das CLIs rodam o que o upstream servir no dia (o do RTK vai fixo numa versão, conferida pelo SHA-256), e cada um pergunta antes; se um falhar, o install avisa, segue com o resto e sai com código 1.

## Rodado por agente

O shell do agente não tem terminal no stdin, então toda pergunta recebe não, e o script avisa. Em máquina sem ferramenta escolhida, o script para e avisa: pergunte ao usuário quais ele usa e passe `--tools`; nunca escolha por ele. Rode `./install.sh --dry-run`, mostre a saída ao usuário e só com o ok dele rode `./install.sh --yes`. No Windows nativo, o dry-run é `powershell -ExecutionPolicy Bypass -File .\install.ps1 -DryRun -Tools cursor` e o ok é `powershell -ExecutionPolicy Bypass -File .\install.ps1 -Yes -Tools cursor`. O `-Yes` deixa as rules pessoais de fora: pergunte ao usuário e só ponha `-PersonalRules` depois do sim. Se o manifesto já lista essas rules, o dry-run e o ok levam `-PersonalRules`, para o plano mostrá-las. O `--yes` nunca troca o `~/.claude/CLAUDE.md`; só acrescenta a linha `@RTK.md`.

## O que muda no seu HOME

| Caminho | Mudança |
|---|---|
| `~/.local/bin/` | As CLIs que faltam das ferramentas escolhidas e o RTK (`agent`, `claude`, `kiro-cli`, `rtk`), pelos instaladores oficiais, cada um depois de um sim |
| `~/.cursor/rules/`, `~/.cursor/hooks.json` | `workflow-preferences.mdc`, `ponytail.mdc`, as pessoais se escolhidas; uma entrada `rtk hook cursor` no `hooks.json`, o resto fica |
| `~/.claude/rules/`, `~/.claude/agents/`, `~/.claude/hooks/` | `workflow-preferences.md`, `rm-temp.md`, `ponytail.md`, as pessoais se escolhidas; os cinco subagentes; o hook `rm-fora-do-temp.py` (a guarda do `rm`) e, só com a peça opcional `away-mode`, o `away_mode.py` (o modo ausente, que só age depois de `/away-mode on`) |
| `~/.claude/CLAUDE.md`, `RTK.md`, `settings.json` | O `CLAUDE.md` só é criado ou ganha a linha `@RTK.md`; no `settings.json`, uma entrada `rtk hook claude`, uma da guarda do `rm` e, só com a peça opcional `away-mode`, duas do modo ausente (`PreToolUse` e `PermissionRequest`; as que rodam `python3`, só com ele no `PATH` e fora do Windows nativo) e, só se pedidas (`--claude-permissions` ou sim à pergunta), as regras de `bootstrap/claude-code/permissions.json` (libera leitura, pergunta antes do `git push`, nas duas formas, e barra `--output` e `--pre`); o resto fica |
| `~/.cursor/skills/`, `~/.claude/skills/`, `~/.kiro/skills/` | Na pasta de cada ferramenta escolhida, uma cópia de `update-stack/`, `troglodita/` e das skills dos repos de docs (`new-docs-repo/`, `update-docs-repo/`, `release-template/`), e as do Matt; em `~/.claude/skills/`, também `sessoes/`, `away-mode/` e `gnome-screen/`, só do Claude Code e só se você pedir ([Peças opcionais](#peças-opcionais)). O `install.sh` não grava nada novo em `~/.agents/skills/`, e o que uma versão antiga da stack pôs lá fica até você mudar de lugar. No Windows nativo, se `~\.cursor\skills` for uma junção ou um symlink de pasta, inclusive apontando para `~\.agents\skills`, o `install.ps1` grava através desse link |
| `~/.kiro/` | `agents/`, `hooks/rtk.json`, `settings/permissions.yaml`, `steering/*.md` |
| `~/.agents/.ai-stack-manifest` | O manifesto: uma linha por mudança que o install fez (arquivo, hook, linha `@RTK.md`, link), para o uninstall desfazer só essas, e a linha `tools`, com as ferramentas escolhidas. Nada o apaga: o uninstall completo o deixa vazio, e depois de `--only` ele segue com o resto. No Windows nativo o `install.ps1` também anota um arquivo que já estava idêntico, e não há uninstall: não apague cada caminho do manifesto como se este install o tivesse criado |
| `<arquivo>.bak` | O seu original, guardado na primeira sobrescrita; cópia antiga que a própria stack gravou (no manifesto e no histórico git do repo) não vira `.bak`. No Windows nativo, quando esse `.bak` já existe e difere do arquivo atual, o `install.ps1` guarda o arquivo atual em `<arquivo>.<timestamp>.bak` |

Arquivo que falta é criado, igual fica, diferente mostra o diff e só é sobrescrito depois do sim. Symlink é pulado com aviso. No Windows nativo o `install.ps1` grava através de uma pasta de skills que é ponto de nova análise (junção ou symlink de pasta) e deixa o link; só pula o `hooks.json` quando esse arquivo é ponto de nova análise, com aviso, e a rodada ainda pode sair com código 0.

## Desinstalar

```bash
./install.sh --uninstall --dry-run   # o plano
./install.sh --uninstall             # o plano de novo e uma pergunta
```

`--uninstall --only <ferramenta>` tira uma ferramenta só e a esquece; o uninstall completo esquece todas. Sai só o que o install anotou no manifesto: o que já estava lá antes (um `RTK.md`, hook e `@RTK.md` do `rtk init -g`, por exemplo) fica. Do que está no manifesto, sai o arquivo igual ao do repo ou a uma versão antiga dele no histórico git (volta o `.bak`, se for o seu original); arquivo que você mudou e symlink ficam. O manifesto fica no fim, vazio depois do uninstall completo, então um segundo `--uninstall` não tira nada que já estava lá. Sem manifesto (install de versão antiga, sem install novo depois), o `--uninstall` não muda nada; o `--legacy-uninstall` vai só pela comparação de conteúdo, e o plano avisa que um arquivo seu igual ao do repo também sai.

Upgrade de versão sem manifesto: o primeiro install lista os arquivos e links da stack já iguais ao repo (ou a uma versão antiga dele) e pergunta uma vez se os adota, para o uninstall poder tirá-los; responda não se algum já era seu antes da stack. Sem terminal, não; com `--yes`, sim. `CLAUDE.md`, `RTK.md`, o `rtk.md` e o `hooks/rtk.json` do Kiro e as entradas de hook nunca são adotados (o `rtk init -g` também os grava): esses, tire à mão. Do `CLAUDE.md` sai só a linha `@RTK.md`; dos hooks, só a entrada do RTK. Ficam as CLIs, o RTK e as skills do Matt. Rode de um checkout git: sem `.git`, arquivo de versão antiga fica.

No Windows nativo não há uninstall da parte do Cursor. O `install.ps1` anota no manifesto cada arquivo das skills do Matt, e também um arquivo que já estava idêntico: não apague cada caminho do manifesto como se este install o tivesse criado. Tire à mão só o que quiser remover ([Windows](#windows)).

## Fluxo dos agentes

Em cada ferramenta, a `workflow-preferences` faz da sessão principal o despachante: ela planeja, decide, delega e revisa. Trabalho volumoso vai para os papéis `executor` (mecânico), `researcher` e `reviewer` (só leitura por instrução; têm shell para comandos de leitura), `implementer` (julgamento a cada passo) e, no Claude Code e no Kiro, `especialista` (segunda opinião antes de decisão crítica; no Cursor, `advisor`). Os modelos de cada papel estão nas rules: [Cursor](bootstrap/cursor/rules/workflow-preferences.mdc), [Claude Code](bootstrap/claude-code/rules/workflow-preferences.md), [Kiro](bootstrap/kiro/steering/workflow-preferences.md). Antes de criar uma peça nova que alguém vai ter de manter (hook, skill, script de repo, serviço), o agente sugere uma vez procurar se ela já existe pronta. Pedido, to-do, card, pull request e pedido de decisão que ele escreve para uma pessoa dizem o quê, por quê e quando (do [5W2H](https://digital.ahrq.gov/health-it-tools-and-resources/evaluation-resources/workflow-assessment-health-it-toolkit/all-workflow-tools/5w2h)).

## Repos de docs

Este repo é a raiz de uma árvore de repos de documentação (termos no [glossário](GLOSSARY.md#docs-repos)). O `copier copy` a partir daqui cria um Template repo (só o modelo, Parent repo de outros, como um por empresa) ou um Docs repo (os documentos de um time, projeto ou pessoa), perguntando nome, propósito, Document language (pt-BR, en, es...) e as peças opcionais a deixar de fora (`personal-rules` tira as minhas rules pessoais). Um Template repo declara a Org layer no `bootstrap/org-layer.txt`, cada peça `required` ou `optional`, e o `install.sh` instala as rules dela sem a pergunta das pessoais. Cada repo gerado traz o `LINEAGE.md` (de onde nasceu e o que nunca sai dele), esta stack em `bootstrap/` e o `install.sh` na raiz (`bash install.sh`). As skills: `/new-docs-repo` cria, `/update-docs-repo` atualiza até a última tag do Parent repo (`status` lista o que é herdado), `/release-template` lança versão de um modelo. Promotion é um pull request no Parent repo, conferido antes pelo `nao_sobe.py`. Detalhes na seção [Docs repos](README.md#docs-repos) do README.

## Windows

O passo a passo completo, dos pré-requisitos aos problemas conhecidos, está em [`docs/windows.md`](docs/windows.md) (em inglês). No WSL (Subsistema do Windows para Linux), siga os passos do Linux, deixe a `/tmp` no disco, e não na memória, e use o Docker Desktop 4.101.0 ou mais novo: [`docs/wsl.md`](docs/wsl.md) (em inglês).

O `install.sh` precisa de bash. No Windows nativo, o Cursor entra pelo PowerShell, com o `install.ps1`, e os arquivos da stack para o Claude Code entram pelo Git Bash, com o `install.sh`. O `install.ps1` configura só o Cursor. Não instala Claude Code, Kiro nem CLI, e não tem uninstall. Mantém um `rtk` que já existe e não aplica o `RTK_PIN` do `install.sh`. O cabeçalho de [`install.ps1`](install.ps1) tem o resto.

```powershell
powershell -ExecutionPolicy Bypass -File .\install.ps1 -Yes -Tools cursor
powershell -ExecutionPolicy Bypass -File .\check.ps1
```

Os programas em si (Claude Code, Kiro e copier) são instalados à mão. Os passos estão na seção [Windows (PowerShell)](README.md#windows-powershell) do README.

## Trava de vazamento

Este repo é público. Um hook de pre-push versionado (ligue uma vez por clone: `git config core.hooksPath .githooks`) e um workflow no CI conferem a árvore inteira de cada commit novo, não só a ponta, com o `nao_sobe.py --arvore`: padrões de formato no script (ID do Slack, chave Jira, conta AWS, host interno, e-mail, IPv4 privado, chave e ID da AWS, token pelo prefixo do emissor, chave privada) e os nomes fora do repo, porque o padrão é o próprio nome que não pode vazar: o hook os lê do `Never promote` dos `LINEAGE.md` listados em `~/.config/ai-stack/nao-sobe-lineages.txt` (mais `nao-sobe-extra.txt`; sem a lista, do `nao-sobe.txt` antigo), e os nomes não saem da máquina do dono: o CI roda só os padrões de formato, sem secret. Sem os nomes, ou com um `LINEAGE.md` listado que falta, o hook recusa e só passa com `NAO_SOBE_SO_FORMATO=1`. A trava pega o descuido de quem commita, não a má-fé: achado novo que só a má-fé explora vira nota no README, não código. Os nomes de branch e de tag do push também são conferidos. Todo arquivo é lido como texto (mesmo binário, Latin-1, UTF-16 ou link simbólico); o comprimido (PNG, PDF) não mostra o texto e passa. Detalhes na seção [Leak guard](README.md#leak-guard) do README.

## Claude Code e AGENTS.md

O que o install deixa para cada um configurar no Claude Code (login, modos de permissão, Remote Control) está em [`docs/claude-code.md`](docs/claude-code.md), e a tabela do que cada ferramenta recebe, em [What each tool gets](README.md#what-each-tool-gets) (em inglês).

Desde a v2.1.277, o Claude Code lê o `AGENTS.md` do repo sozinho quando não há `CLAUDE.md`; com `CLAUDE.md`, importe-o com a linha `@AGENTS.md` ([memória](https://code.claude.com/docs/en/memory#agents-md)).
