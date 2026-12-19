# ai-stack (pt-BR)

Resumo em português. Opções, lista de peças, notas, pins, créditos e links ficam no [README](README.md) (em inglês); os termos, no [glossário](GLOSSARY.md).

O `./install.sh` põe rules, subagentes, skills e um hook do RTK (Rust Token Killer) em `~/.cursor/`, `~/.claude/` e, com Kiro, `~/.kiro/` (as skills em `~/.agents/skills/`), e instala as CLIs dos agentes que faltam: Cursor CLI, Claude Code e, com `--kiro`, Kiro CLI (sem a flag, o Kiro só é configurado se o `kiro-cli` já estiver no PATH).

As rules pessoais (`abbreviaturas`, `pt-br`, `horarios`, `shell-zsh`, `sudo-pkexec`, `model-budget`; a lista é `PERSONAL_RULES` no `install.sh`) são hábitos meus e só entram com `--personal-rules` ou com um sim à pergunta do install.

**Foi feita para as minhas máquinas e contas.** As rules pessoais e os slugs de modelo são escolhas minhas, não padrão. Leia "O que muda no seu HOME" e rode `./install.sh --dry-run` antes de instalar.

## Início rápido

```bash
git clone https://github.com/brunoAge/ai-stack.git && cd ai-stack
./install.sh --dry-run     # o plano; não grava nem baixa nada
./install.sh               # pergunta antes de cada sobrescrita, de cada instalador remoto e das rules pessoais
```

Precisa de `bash`, `curl`, `jq` e Node.js (`npx`) para as [skills do Matt Pocock](https://github.com/mattpocock/skills) (uma coleção pública de skills para agentes, do educador de TypeScript Matt Pocock). Os instaladores remotos rodam o que o upstream servir no dia, e cada um pergunta antes; se um falhar, o install avisa, segue com o resto e sai com código 1.

## Rodado por agente

O shell do agente não tem terminal no stdin, então toda pergunta recebe não, e o script avisa. Rode `./install.sh --dry-run`, mostre a saída ao usuário e só com o ok dele rode `./install.sh --yes`. O `--yes` deixa as rules pessoais de fora: pergunte ao usuário e só ponha `--personal-rules` depois do sim. O `--yes` nunca troca o `~/.claude/CLAUDE.md`; só acrescenta a linha `@RTK.md`.

## O que muda no seu HOME

| Caminho | Mudança |
|---|---|
| `~/.local/bin/` | As CLIs que faltam (`agent`, `claude`, `kiro-cli`, `rtk`), pelos instaladores oficiais, cada um depois de um sim |
| `~/.cursor/rules/`, `~/.cursor/hooks.json` | `workflow-preferences.mdc`, `ponytail.mdc`, as pessoais se escolhidas; uma entrada `rtk hook cursor` no `hooks.json`, o resto fica |
| `~/.claude/rules/`, `~/.claude/agents/` | `workflow-preferences.md`, `ponytail.md`, as pessoais se escolhidas; os cinco subagentes |
| `~/.claude/CLAUDE.md`, `RTK.md`, `settings.json` | O `CLAUDE.md` só é criado ou ganha a linha `@RTK.md`; uma entrada `rtk hook claude` no `settings.json`, o resto fica |
| `~/.agents/skills/`, `~/.claude/skills/` | `update-stack/`, `troglodita/` e as skills do Matt; um link por skill em `~/.claude/skills/`, sem trocar o que já existe |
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
