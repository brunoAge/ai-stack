# ai-stack (pt-BR)

Resumo em português. Opções, lista de peças, notas, pins, créditos e links ficam no [README](README.md) (em inglês); os termos, no [glossário](GLOSSARY.md).

O ai-stack é duas coisas: um instalador da minha stack de IA para programar e a raiz de uma [árvore de repos de docs](#repos-de-docs) (o `copier copy` a partir daqui cria um Template repo ou um Docs repo, que leva esta stack em `bootstrap/` e recebe as atualizações dela depois).

Premissa deste repo e de todo repo que nasce dele: muita gente usa estes repos para aprender e estudar, então cada decisão e convenção diz por que existe, com a fonte quando houver, e cada repo explica a própria estrutura. O raciocínio longo fica nos [ADRs](docs/adr/). Por que existe cada pasta e arquivo da raiz deste repo: [Repo layout](README.md#repo-layout), no README.

O `./install.sh` põe rules, subagentes, skills e um hook do RTK (Rust Token Killer) em `~/.cursor/`, `~/.claude/` e, com Kiro, `~/.kiro/` (as skills em `~/.agents/skills/`), e instala as CLIs dos agentes que faltam: Cursor CLI, Claude Code e, com `--kiro`, Kiro CLI (sem a flag, o Kiro só é configurado se o `kiro-cli` já estiver no PATH).

As rules pessoais (`abbreviaturas`, `pt-br`, `horarios`, `shell-zsh`, `sudo-pkexec`, `model-budget`; a lista é `PERSONAL_RULES` no `install.sh`) são hábitos meus e só entram com `--personal-rules` ou com um sim à pergunta do install.

**Foi feita para as minhas máquinas e contas.** As rules pessoais e os slugs de modelo são escolhas minhas, não padrão. Leia "O que muda no seu HOME" e rode `./install.sh --dry-run` antes de instalar.

## Início rápido

```bash
git clone https://github.com/brunoAge/ai-stack.git && cd ai-stack
./install.sh --dry-run     # o plano; não grava nem baixa nada
./install.sh               # pergunta antes de cada sobrescrita, de cada instalador remoto e das rules pessoais
```

**Um repo por máquina.** O `install.sh` daqui é para a máquina que segue o ai-stack direto. Se o seu time ou a sua empresa tem um repo nascido dele, rode o `install.sh` de lá: ele instala esta stack mais as peças dos repos do meio, e instalar daqui trocaria os arquivos do time pelos genéricos. A primeira instalação daqui avisa. Depois dela, o manifesto sabe que repo a máquina segue, e o install de outro repo lista o que trocaria e pergunta; o `--yes` para ali, porque é o modo do agente, e o repo pode ser engano dele. Para mudar a máquina de repo de propósito, `--switch-repo`; vale também para o mesmo repo num caminho novo, porque o manifesto conhece o repo pelo caminho.

Precisa de `bash`, `curl`, `jq` e Node.js (`npx`) para as [skills do Matt Pocock](https://github.com/mattpocock/skills) (uma coleção pública de skills para agentes, do educador de TypeScript Matt Pocock). Os instaladores oficiais das CLIs rodam o que o upstream servir no dia (o do RTK vai fixo numa versão, conferida pelo SHA-256), e cada um pergunta antes; se um falhar, o install avisa, segue com o resto e sai com código 1.

## Rodado por agente

O shell do agente não tem terminal no stdin, então toda pergunta recebe não, e o script avisa. Rode `./install.sh --dry-run`, mostre a saída ao usuário e só com o ok dele rode `./install.sh --yes`. O `--yes` deixa as rules pessoais de fora: pergunte ao usuário e só ponha `--personal-rules` depois do sim. O `--yes` nunca troca o `~/.claude/CLAUDE.md`; só acrescenta a linha `@RTK.md`.

## O que muda no seu HOME

| Caminho | Mudança |
|---|---|
| `~/.local/bin/` | As CLIs que faltam (`agent`, `claude`, `kiro-cli`, `rtk`), pelos instaladores oficiais, cada um depois de um sim |
| `~/.cursor/rules/`, `~/.cursor/hooks.json` | `workflow-preferences.mdc`, `ponytail.mdc`, as pessoais se escolhidas; uma entrada `rtk hook cursor` no `hooks.json`, o resto fica |
| `~/.claude/rules/`, `~/.claude/agents/`, `~/.claude/hooks/` | `workflow-preferences.md`, `rm-temp.md`, `ponytail.md`, as pessoais se escolhidas; os cinco subagentes; os hooks `rm-fora-do-temp.py` (a guarda do `rm`) e `away_mode.py` (o modo ausente, que só age depois de `/away-mode on`) |
| `~/.claude/CLAUDE.md`, `RTK.md`, `settings.json` | O `CLAUDE.md` só é criado ou ganha a linha `@RTK.md`; no `settings.json`, uma entrada `rtk hook claude`, uma da guarda do `rm` e duas do modo ausente (`PreToolUse` e `PermissionRequest`; todas com `python3` no `PATH`) e, só se pedidas (`--claude-permissions` ou sim à pergunta), as regras de `claude-code/permissions.json` (libera leitura, pergunta antes do `git push`, nas duas formas, e barra `--output` e `--pre`); o resto fica |
| `~/.agents/skills/`, `~/.claude/skills/` | `update-stack/`, `troglodita/`, as skills dos repos de docs (`new-docs-repo/`, `update-docs-repo/`, `release-template/`) e as do Matt; um link por skill em `~/.claude/skills/`, sem trocar o que já existe; e `sessoes/` e `away-mode/`, só do Claude Code, copiadas direto em `~/.claude/skills/` |
| `~/.kiro/` (só com Kiro) | `agents/`, `hooks/rtk.json`, `settings/permissions.yaml`, `steering/*.md` |
| `~/.agents/.ai-stack-manifest` | O manifesto: uma linha por mudança que o install fez (arquivo, hook, linha `@RTK.md`, link), para o uninstall desfazer só essas. Nada o apaga: o uninstall completo o deixa vazio, e depois de `--only` ele segue com o resto |
| `<arquivo>.bak` | O seu original, guardado na primeira sobrescrita; cópia antiga que a própria stack gravou (no manifesto e no histórico git do repo) não vira `.bak` |

Arquivo que falta é criado, igual fica, diferente mostra o diff e só é sobrescrito depois do sim. Symlink é pulado com aviso.

## Desinstalar

```bash
./install.sh --uninstall --dry-run   # o plano
./install.sh --uninstall             # o plano de novo e uma pergunta
```

Sai só o que o install anotou no manifesto: o que já estava lá antes (um `RTK.md`, hook e `@RTK.md` do `rtk init -g`, por exemplo) fica. Do que está no manifesto, sai o arquivo igual ao do repo ou a uma versão antiga dele no histórico git (volta o `.bak`, se for o seu original); arquivo que você mudou e symlink ficam. O manifesto fica no fim, vazio depois do uninstall completo, então um segundo `--uninstall` não tira nada que já estava lá. Sem manifesto (install de versão antiga, sem install novo depois), o `--uninstall` não muda nada; o `--legacy-uninstall` vai só pela comparação de conteúdo, e o plano avisa que um arquivo seu igual ao do repo também sai.

Upgrade de versão sem manifesto: o primeiro install lista os arquivos e links da stack já iguais ao repo (ou a uma versão antiga dele) e pergunta uma vez se os adota, para o uninstall poder tirá-los; responda não se algum já era seu antes da stack. Sem terminal, não; com `--yes`, sim. `CLAUDE.md`, `RTK.md`, o `rtk.md` e o `hooks/rtk.json` do Kiro e as entradas de hook nunca são adotados (o `rtk init -g` também os grava): esses, tire à mão. Do `CLAUDE.md` sai só a linha `@RTK.md`; dos hooks, só a entrada do RTK. Ficam as CLIs, o RTK e as skills do Matt. Rode de um checkout git: sem `.git`, arquivo de versão antiga fica.

## Fluxo dos agentes

Em cada ferramenta, a `workflow-preferences` faz da sessão principal o despachante: ela planeja, decide, delega e revisa. Trabalho volumoso vai para os papéis `executor` (mecânico), `researcher` e `reviewer` (só leitura por instrução; têm shell para comandos de leitura), `implementer` (julgamento a cada passo) e, no Claude Code e no Kiro, `especialista` (segunda opinião antes de decisão crítica; no Cursor, `advisor`). Os modelos de cada papel estão nas rules: [Cursor](cursor/rules/workflow-preferences.mdc), [Claude Code](claude-code/rules/workflow-preferences.md), [Kiro](kiro/steering/workflow-preferences.md).

## Repos de docs

Este repo é a raiz de uma árvore de repos de documentação (termos no [glossário](GLOSSARY.md#docs-repos)). O `copier copy` a partir daqui cria um Template repo (só o modelo, Parent repo de outros, como um por empresa) ou um Docs repo (os documentos de um time, projeto ou pessoa), perguntando nome, propósito, Document language (pt-BR, en, es...) e as peças opcionais a deixar de fora (`personal-rules` tira as minhas rules pessoais). Um Template repo declara a Org layer no `bootstrap/org-layer.txt`, cada peça `required` ou `optional`, e o `install.sh` instala as rules dela sem a pergunta das pessoais. Cada repo gerado traz o `LINEAGE.md` (de onde nasceu e o que nunca sai dele), esta stack em `bootstrap/` e o `install.sh` na raiz (`bash install.sh`). As skills: `/new-docs-repo` cria, `/update-docs-repo` atualiza até a última tag do Parent repo (`status` lista o que é herdado), `/release-template` lança versão de um modelo. Promotion é um pull request no Parent repo, conferido antes pelo `nao_sobe.py`. Detalhes na seção [Docs repos](README.md#docs-repos) do README.

## Windows

No Windows nativo não há `install.sh`: a seção [Windows (PowerShell)](README.md#windows-powershell) do README dá o passo a passo para o agente do Cursor seguir, copiando os arquivos em vez de linkar. Nenhuma peça tem relato no Windows ainda.

## Trava de vazamento

Este repo é público. Um hook de pre-push versionado (ligue uma vez por clone: `git config core.hooksPath .githooks`) e um workflow no CI conferem a árvore inteira de cada commit novo, não só a ponta, com o `nao_sobe.py --arvore`: padrões de formato no script (ID do Slack, chave Jira, conta AWS, host interno, e-mail, IPv4 privado, chave e ID da AWS, token pelo prefixo do emissor, chave privada) e os nomes fora do repo, porque o padrão é o próprio nome que não pode vazar: o hook os lê do `Never promote` dos `LINEAGE.md` listados em `~/.config/ai-stack/nao-sobe-lineages.txt` (mais `nao-sobe-extra.txt`; sem a lista, do `nao-sobe.txt` antigo), e os nomes não saem da máquina do dono: o CI roda só os padrões de formato, sem secret. Sem os nomes, ou com um `LINEAGE.md` listado que falta, o hook recusa e só passa com `NAO_SOBE_SO_FORMATO=1`. A trava pega o descuido de quem commita, não a má-fé: achado novo que só a má-fé explora vira nota no README, não código. Os nomes de branch e de tag do push também são conferidos. Todo arquivo é lido como texto (mesmo binário, Latin-1, UTF-16 ou link simbólico); o comprimido (PNG, PDF) não mostra o texto e passa. Detalhes na seção [Leak guard](README.md#leak-guard) do README.

## Claude Code e AGENTS.md

O que o install deixa para cada um configurar no Claude Code (login, modos de permissão, Remote Control, captura de tela) está em [`docs/claude-code.md`](docs/claude-code.md), e a tabela do que cada ferramenta recebe, em [What each tool gets](README.md#what-each-tool-gets) (em inglês).

Desde a v2.1.277, o Claude Code lê o `AGENTS.md` do repo sozinho quando não há `CLAUDE.md`; com `CLAUDE.md`, importe-o com a linha `@AGENTS.md` ([memória](https://code.claude.com/docs/en/memory#agents-md)).
