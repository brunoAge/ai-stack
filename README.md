# ai-stack

[Português (pt-BR)](README.pt-BR.md)

`./install.sh` puts rules, subagents, skills and an RTK hook into `~/.cursor/`, `~/.claude/` and, with Kiro, `~/.kiro/` (skills in `~/.agents/skills/`), and installs the agent CLIs that are missing. It is my personal AI coding stack for [Cursor CLI](https://cursor.com/docs/cli/overview) and [Claude Code](https://code.claude.com/docs/en/overview), plus [Kiro CLI](https://kiro.dev/docs/cli/) when it is installed.

Each tool has its own folder (`cursor/`, `claude-code/`, `kiro/`). The rules the tools share live once, in `cursor/rules/`: Claude Code loads the same `.mdc` files unchanged, renamed to `.md`; Kiro gets them as steering files, with the frontmatter swapped for `inclusion: always` (see [Rule formats](#rule-formats)). Terms are defined in the [glossary](GLOSSARY.md).

**It is built for my machines and accounts.** The [personal rules](#personal-and-core-rules) and the [model slugs](#model-slugs-are-examples) are my choices, not defaults. Read [What changes in your HOME](#what-changes-in-your-home) and run `./install.sh --dry-run` before installing.

## Quick start

```bash
git clone https://github.com/brunoAge/ai-stack.git && cd ai-stack
./install.sh --dry-run     # the plan; writes and downloads nothing
./install.sh               # asks before each overwrite, each remote installer and the personal rules
```

Requires `bash`, `curl`, `jq` (`sudo apt install jq` on Debian and Ubuntu, `sudo dnf install jq` on Fedora, `brew install jq` on macOS), and Node.js (`npx`) for [Matt Pocock's skills](https://github.com/mattpocock/skills) (a public collection of agent skills by Matt Pocock, a TypeScript educator). Then log in: `agent login` (Cursor CLI), run `claude` once (Claude Code), `kiro-cli login` (Kiro). Run `/setup-matt-pocock-skills` once per repo.

**Remote code without a pin.** Three downloads run whatever upstream serves on the day: the RTK installer (`curl | sh` from its `master` branch), Matt Pocock's skills (latest, through the pinned skills CLI) and the official Cursor CLI, Claude Code and Kiro CLI installers (`curl | bash`). Each one asks first and shows its URL (no terminal: no; `--yes`: yes). `--dry-run` prints each command without running it, and `--only` leaves out the pieces you do not want (`cli`, `rtk`, `skills`). A remote step that fails is reported and the rest of the install goes on; the run then exits 1.

**Run by an agent.** An agent's shell has no terminal on stdin, so every question gets no: remote installers, files that differ, hooks in existing files, personal rules and the uninstall are skipped, and the script prints a warning saying so. Run `./install.sh --dry-run`, show its output to the user, and only after their ok run `./install.sh --yes`. `--yes` leaves the [personal rules](#personal-and-core-rules) out: ask the user whether they want them, and add `--personal-rules` only after a yes. `--yes` never replaces the user's `~/.claude/CLAUDE.md`; it only appends `@RTK.md` to it.

## What changes in your HOME

Everything the install can touch, before you run it. `--only` limits it to some [parts](#options); `--dry-run` prints the exact list for your machine.

| Path | Change | Part |
|---|---|---|
| `~/.local/bin/agent`, `claude`, `kiro-cli`, `rtk` | Official installers add the missing CLIs, each after a yes (they also write their own data; see their docs) | `cli`, `rtk` |
| `~/.cursor/rules/` | `workflow-preferences.mdc`, `ponytail.mdc`, and the personal rules if chosen; offers to rename an old `model-slots.mdc` to `.bak` | `rules` |
| `~/.cursor/hooks.json` | Adds one `preToolUse` entry (`rtk hook cursor`); the rest of the file stays | `rtk` |
| `~/.claude/rules/`, `~/.claude/agents/` | `workflow-preferences.md`, `ponytail.md`, personal rules if chosen; the five subagents | `rules` |
| `~/.claude/CLAUDE.md`, `~/.claude/RTK.md` | A missing `CLAUDE.md` is created with one line, `@RTK.md`. An existing one is never replaced: if it lacks that line, the install asks and appends it, the rest stays. The uninstall takes out only that line | `rtk` |
| `~/.claude/settings.json` | Adds one `PreToolUse` entry (`rtk hook claude`); the rest of the file stays | `rtk` |
| `~/.agents/skills/` | `update-stack/`, `troglodita/`; Matt's skills through the skills CLI (which also writes `~/.agents/.skill-lock.json` and uses npm's cache) | `skills` |
| `~/.claude/skills/` | One symlink per skill in `~/.agents/skills/` (Claude Code reads only this folder); an existing entry is never replaced | `skills` |
| `~/.kiro/` (only with Kiro) | `agents/` (five agents), `hooks/rtk.json`, `settings/permissions.yaml`, `steering/*.md` (rules, Ponytail, `rtk.md`) | `rules`, `rtk` |
| `~/.agents/.ai-stack-manifest` | The install manifest: one line per change the install made (`file`, `hook`, `line` or `link`, then the path), so the uninstall undoes only those. A real install starts it, even empty, and nothing removes it: a full uninstall leaves it empty, so a later uninstall finds nothing to undo and a later install adopts nothing | |
| `<file>.bak` | Next to a file a yes overwrote, made only the first time, so it stays your original; no tool loads it. An older copy the stack itself wrote (listed in the manifest, and a version in this repo's git history) gets no `.bak`. When a `.bak` exists and the file changed again, the question says the current version will not be kept | |

A file that is missing is created; a file that is identical is left alone; a file that differs shows a diff and is overwritten only after a yes. A target that is a symlink (into a dotfiles repo, say) is skipped with a warning, and the uninstall keeps it; for `hooks.json` and `settings.json` the warning prints the `jq` command that adds or removes the hook in the file the link points to.

The RTK hook goes in with `jq`, not `rtk init -g`, so the change shows as a diff and asks first. If `rtk` is not on the `PATH`, no hook is added (it would fail on every shell command). A hook config that is not valid JSON stops the run before any step, unchanged.

## Uninstall

```bash
./install.sh --uninstall --dry-run   # the plan
./install.sh --uninstall             # the plan again, then one question
```

It undoes only what the install recorded in `~/.agents/.ai-stack-manifest` (under `AGENTS_HOME`), walking the same list the install uses. A file, hook entry, `@RTK.md` line or link that was there before the install (an `RTK.md`, hook and `@RTK.md` from `rtk init -g`, say) is not in the manifest, so it stays, listed as `kept …: it was there before the stack`. The manifest starts with the first install of a version that has it. That install lists the stack files and skill links already on disk and identical to the repo, or to an older committed version of it (what an older version installed), and asks once to adopt them, so the uninstall can remove them; answer no if you had any of them before the stack. No terminal answers no and `--yes` adopts. `CLAUDE.md`, `RTK.md`, Kiro's `rtk.md` and `hooks/rtk.json`, and the hook entries are never adopted, since `rtk init -g` writes those too: remove them by hand. Without a manifest (an older version installed and no newer install ran since) `--uninstall` changes nothing; `--legacy-uninstall` goes by content alone, as below, and the plan warns that a file you had before can go too. Each item below applies to what the manifest lists:

- A file identical to the repo's copy, or to an older committed version of it, is removed, or replaced by its `<file>.bak` when there is one (a `.bak` that is itself an older copy of the stack goes too). A file you changed since is kept and listed as `kept`.
- `~/.claude/CLAUDE.md`: only the `@RTK.md` line comes out, the rest stays. The file itself goes only when it is exactly the stack's one-liner (or gets its `.bak` back, left by an older version of the stack that replaced it).
- A symlink is kept, and listed as `kept`; a symlinked hook config gets the `jq` command that removes the hook by hand.
- The RTK hook entries come out of `~/.cursor/hooks.json` and `~/.claude/settings.json`, the rest of each file stays. When the hook was the only change, the `.bak` comes back; a file that held only the hook is removed.
- Links in `~/.claude/skills/` to the repo's skills, and links to `~/.agents/skills/` whose skill is gone, are removed. Real folders are never touched.
- Folders left empty are removed, never `~/.cursor`, `~/.claude`, `~/.kiro` or `~/.agents` themselves.
- Ponytail: if a copy is on disk, the real run fetches the pinned file to compare (the dry run does not).
- The manifest: each change it lists is dropped once handled (a file you changed is yours from then on); links to Matt's skills stay listed until those skills go. The file itself stays, empty after a full uninstall and still listing the rest after `--only`, so a second `--uninstall` changes nothing that was there before.

It stays: the CLIs and RTK (each has its own uninstall in its docs), Matt's skills (`npx --yes skills@1.9.0 remove <names> -g -y`; a second `--uninstall` then removes their dangling links), `model-slots.mdc.bak`, and the files you changed. Older versions are recognized through the repo's git history, so run it from a git checkout: from a copy without `.git`, a file installed by an older version differs from the current one and is kept.

## Options

| Option | Effect |
|---|---|
| `-n`, `--dry-run` | Prints every step, with diffs, without writing or downloading. Ponytail is only named, not fetched |
| `--only LIST` | Comma-separated parts. Tools: `cursor`, `claude`, `kiro`. Pieces: `cli` (the agent CLIs), `rtk` (RTK, its hooks, `RTK.md`, the `@RTK.md` line in `CLAUDE.md`, Kiro's `rtk.md`), `skills` (Matt's skills, `update-stack`, `troglodita`, the Claude Code links), `rules` (rules, steering, agents, Ponytail, Kiro permissions). A tool alone gets all pieces, a piece alone goes to all tools, both together give only those pieces for those tools: `--only claude,rules` installs only Claude Code's rules and agents. `kiro` implies `--kiro` |
| `--kiro` | Also installs Kiro CLI when missing and configures it. Without it, Kiro is configured only if `kiro-cli` is on the `PATH` |
| `--personal-rules` | Installs the [personal rules](#personal-and-core-rules) without asking |
| `-y`, `--yes` | Answers yes to every question: run the remote installers, overwrite (keeping `.bak`), add a hook to an existing file, append `@RTK.md` to an existing `CLAUDE.md`, apply the uninstall. It does not include the personal rules. `ASSUME_YES=1` does the same |
| `--uninstall` | See [Uninstall](#uninstall). Combines with `--dry-run`, `--yes` and `--only` |
| `--legacy-uninstall` | `--uninstall` for an install by an older version that left no manifest: it goes by content alone, so a file you had before that matches the repo goes too. With a manifest it is `--uninstall` |
| `-h`, `--help` | Prints the options |

`CLAUDE_HOME` (default `$CLAUDE_CONFIG_DIR`, else `~/.claude`), `KIRO_HOME` (Kiro's own variable, default `~/.kiro`; [settings](https://kiro.dev/docs/reference/settings/)), `CURSOR_HOME` and `AGENTS_HOME` point the script at other folders. `DRY_RUN=1` is `--dry-run`.

Self-check (syntax, shellcheck if installed, and the install and uninstall logic against temp dirs, with `curl` and `npx` stubbed out): `./check.sh`.

## What's in it

| Piece | What it does | Source |
|---|---|---|
| [Cursor CLI](https://cursor.com/docs/cli/overview) (`agent`), [Claude Code](https://code.claude.com/docs/en/overview) (`claude`), [Kiro CLI](https://kiro.dev/docs/cli/) (`kiro-cli`, optional) | The agents | Official installers |
| [RTK](https://github.com/rtk-ai/rtk) (Rust Token Killer) | Hook that rewrites shell commands to cut tokens, plus the instructions that explain it | [`cursor/hooks.json`](cursor/hooks.json), [`claude-code/RTK.md`](claude-code/RTK.md) (imported by [`CLAUDE.md`](claude-code/CLAUDE.md); Kiro's `rtk.md` is made from it), [`kiro/hooks/rtk.json`](kiro/hooks/rtk.json) |
| [Matt Pocock's skills](https://github.com/mattpocock/skills) | On-demand procedures such as `/ask-matt`, `/tdd`, `/grill-me`. Installed by their own installer, not copied here; Kiro reads `~/.agents/skills/` itself | Upstream |
| `ponytail` (core) | Lazy senior dev mode: smallest complete change | Fetched from [DietrichGebert/ponytail](https://github.com/DietrichGebert/ponytail), pinned to a commit in `install.sh` |
| `workflow-preferences` (core) | Which model runs the main session and each subagent role, and the Git conventions. In Cursor the roles exist only in this rule: Cursor CLI reads declared agents (`.cursor/agents/`) at project level only | [Cursor](cursor/rules/workflow-preferences.mdc), [Claude Code](claude-code/rules/workflow-preferences.md), [Kiro](kiro/steering/workflow-preferences.md) |
| [Claude Code subagents](claude-code/agents/) | `executor` (Haiku), `researcher` and `reviewer` (Sonnet; read-only by instruction: they have a shell to run read commands), `implementer` (Opus), `especialista` (Fable, second opinion before a high-stakes decision) ([sub-agents](https://code.claude.com/docs/en/sub-agents)) | `claude-code/agents/` |
| [Kiro custom agents](kiro/agents/) | The same five roles, with Kiro model ids ([custom agents](https://kiro.dev/docs/custom-agents/)) | `kiro/agents/` |
| [Kiro permissions](kiro/settings/permissions.yaml) | Allows the rtk forms of read-only git commands and starting the five sub-agents without a prompt ([permissions](https://kiro.dev/docs/permissions/)) | `kiro/settings/` |
| [`update-stack`](cursor/skills/update-stack/SKILL.md) | `/update-stack`: syncs this repo and Ponytail into `~/.cursor/`, `~/.claude/`, `~/.kiro/` and `~/.agents/`, diff first, and checks for newer pins (see [Update](#update)) | `cursor/skills/` |
| [`troglodita`](cursor/skills/troglodita/SKILL.md) | Compressed pt-BR replies (telegraphic diagnoses, imperative actions) while the mode is on; text that leaves the chat only when asked. The personal rule `pt-br` turns it on for chat replies. A personal version of [leninejunior/troglodita](https://github.com/leninejunior/troglodita) | `cursor/skills/` |
| Personal rules | See below | `cursor/rules/` |

Not here on purpose: permissions, MCP (Model Context Protocol) servers and other personal settings (`~/.cursor/cli-config.json`, `~/.claude/settings.json` beyond the RTK hook, `~/.claude.json`, `~/.kiro/settings/mcp.json` and `cli.json`). Each machine keeps its own. The one exception is Kiro's `permissions.yaml`: without it, every rtk-rewritten command and every sub-agent launch prompts.

### Personal and core rules

Core rules go to everyone: `workflow-preferences`, `ponytail` and the RTK instructions. Personal rules are my habits and stay out unless you ask for them (`--personal-rules`, or yes to the install's question). The list is `PERSONAL_RULES` in `install.sh`:

| Rule | What it does |
|---|---|
| [`abbreviaturas`](cursor/rules/abbreviaturas.mdc) (in Portuguese) | Expand a domain acronym on first use in prose |
| [`pt-br`](cursor/rules/pt-br.mdc) | Reply in Brazilian Portuguese to Portuguese, with the `troglodita` skill in chat; code and docs in the repo's language |
| [`horarios`](cursor/rules/horarios.mdc) | Write every time in -03 (America/Sao_Paulo); convert UTC sources first |
| [`shell-zsh`](cursor/rules/shell-zsh.mdc) | Commands work in zsh with Oh My Zsh |
| [`sudo-pkexec`](cursor/rules/sudo-pkexec.mdc) | Root on Linux via [pkexec](https://polkit.pages.freedesktop.org/polkit/pkexec.1.html), asked first; the password never passes through the agent |
| [`model-budget`](cursor/rules/model-budget.mdc) (Cursor only) | My budget for third-party models in Cursor: an `other_models: open\|closed` switch, Gemini Carbon when I ask for the "ceiling", a hand-off prompt when I ask for effort "high", and the models I leave out |

## Update

In an agent chat, Claude Code or Kiro session opened in this repo, run `/update-stack`. It fetches Matt's skills (the list in his `plugin.json`; skills you have that are not in it are reported as "not in Matt's list", never removed unless you ask), the pinned Ponytail and this repo, shows the diff for every tool, lists missing and broken skill links in `~/.claude/skills/`, reports newer versions of the Ponytail and `skills` pins, and writes only after you say ok. Personal rules you did not install are listed apart, outside the ok. It never commits.

## Notes and gotchas

### Rule formats

The shared rules are Cursor `.mdc` files with a frontmatter (`description`, `alwaysApply`). Claude Code loads the same bytes as `.md`: from a rule's frontmatter it reads only `paths`, which none of these set, so they always load, and the Cursor keys do nothing there. Kiro reads `inclusion` instead, so the install replaces the frontmatter with `inclusion: always` ([steering](https://kiro.dev/docs/steering/)). `workflow-preferences.mdc` and `model-budget.mdc` are Cursor only (`CURSOR_ONLY` in `install.sh`).

### Model slugs are examples

The model slugs in the workflow preferences and agent files are my choices for my plans and quotas: `opus`, `sonnet`, `haiku` and `fable` in Claude Code, `grok-4.7`, Composer 2.5 and `claude-opus-5-5-medium` in Cursor (plus `gemini-4-carbon` in `model-budget`), `claude-haiku-5.5`, `claude-sonnet-5.5`, `claude-opus-5.5` and `gpt-5.6-sol` in Kiro. Change them to models your account lists; the install ends by listing the files that hold them. Fable needs access to it: without it, set `model: opus` in `~/.claude/agents/especialista.md` and drop the "Fable doing the work" case from `~/.claude/rules/workflow-preferences.md`.

### Claude Code

- Matt's `code-review` has the same name as Claude Code's built-in skill: with the link, `/code-review` is Matt's.
- Claude Code reads `CLAUDE.md`, not `AGENTS.md`. In a repo that only has `AGENTS.md`, add a `CLAUDE.md` with one line: `@AGENTS.md`.
- The Claude Code rule assumes the main session runs Opus: `"model": "opus"` in `~/.claude/settings.json`, or `/model opus`. The script does not set it.

### Kiro

- The Kiro rule assumes the main session runs Claude Opus 5.5. The script does not set it: `/model` in a session, or `kiro-cli settings chat.defaultModel claude-opus-5.5` for new sessions (effort per model goes in `chat.modelDefaults` in `~/.kiro/settings/cli.json`).
- The agents pin paid-plan models ([models](https://kiro.dev/docs/models/)). An agent whose model the account lacks fails on its first prompt, with no fallback: change `model` in `~/.kiro/agents/<name>.md` to one that `/model` lists.
- Custom agents load neither steering nor skills by default ([steering](https://kiro.dev/docs/steering/), [skills](https://kiro.dev/docs/skills/)): the sub-agents work from the brief alone, as the rule says. Add `resources` to an agent if it needs them.
- MCP servers: add your own in `~/.kiro/settings/mcp.json` (`{"mcpServers": {}}` is a valid empty file; [MCP configuration](https://kiro.dev/docs/mcp/configuration/)). Remote servers take `url` with `headers` or `oauth` natively.
- Skills in `~/.agents/skills/` need Kiro CLI 3.7.1 or later; the RTK hook rewrites commands with `updatedInput`, which needs 3.4.0 or later ([hook types](https://kiro.dev/docs/hooks/types/)).

## Pins and versions

| Piece | Version | Where it is set |
|---|---|---|
| Ponytail | Fixed: commit `2a1fe84` | `PONYTAIL_URL` in `install.sh` |
| skills CLI | Fixed: `skills@1.9.0` | `install.sh`, `/update-stack` |
| Matt's skills | Latest of [mattpocock/skills](https://github.com/mattpocock/skills) at install time | `/update-stack` updates them after a diff |
| RTK | Latest: the installer from the `master` branch (see [Quick start](#quick-start)) | upstream |
| Cursor CLI, Claude Code, Kiro CLI | Latest from each official installer; they update themselves | upstream |
| This repo's files | The checkout you run | `git pull` |

`/update-stack` reports newer Ponytail commits and `skills` versions and proposes the bump.

## Docs repo template

[`templates/docs-repo/`](templates/docs-repo/) is a template for a team documentation repo (glossary, ADRs, patterns, runbooks and the agent instructions that go with them). Copy it to start a new docs repo; its own README explains how to fill it in. `install.sh` does not touch it.

## Credits and licenses

This repo's own files are under the [MIT License](LICENSE). The pieces below belong to their authors; none is redistributed here except where noted, each is downloaded from upstream at install time. Their licenses and terms are on the linked pages.

| Piece | Author | How it gets here |
|---|---|---|
| [Ponytail](https://github.com/DietrichGebert/ponytail) | Dietrich Gebert | `ponytail.mdc` fetched at a pinned commit |
| [RTK](https://github.com/rtk-ai/rtk) | rtk-ai | Official installer. [`claude-code/RTK.md`](claude-code/RTK.md) is based on the file `rtk init -g` writes |
| [Matt Pocock's skills](https://github.com/mattpocock/skills) | Matt Pocock | The skills CLI downloads them |
| [Troglodita](https://github.com/leninejunior/troglodita), the pt-BR take on [caveman](https://github.com/JuliusBrussee/caveman) (Julius Brussee) | Lenine Júnior | Redistributed, changed, as [`cursor/skills/troglodita/`](cursor/skills/troglodita/SKILL.md) under its MIT license ([`LICENSE`](cursor/skills/troglodita/LICENSE)) |
| [skills CLI](https://github.com/vercel-labs/skills) | Vercel Labs | Run through `npx` at a pinned version |
| [Claude Code](https://code.claude.com/docs/en/overview) | Anthropic | Official installer; commercial product under Anthropic's terms |
| [Cursor CLI](https://cursor.com/docs/cli/overview) | Anysphere (Cursor) | Official installer; commercial product under Cursor's terms |
| [Kiro CLI](https://kiro.dev/docs/cli/) | Amazon Web Services | Official installer; commercial product under Kiro's terms |

## References

- Cursor CLI: <https://cursor.com/docs/cli/overview>, hooks: <https://cursor.com/docs/hooks>, rules: <https://cursor.com/docs/context/rules>
- Claude Code: <https://code.claude.com/docs/en/overview>, settings: <https://code.claude.com/docs/en/settings>, hooks: <https://code.claude.com/docs/en/hooks>, memory and rules: <https://code.claude.com/docs/en/memory>, sub-agents: <https://code.claude.com/docs/en/sub-agents>, skills: <https://code.claude.com/docs/en/skills>
- Kiro CLI: <https://kiro.dev/docs/cli/>, steering: <https://kiro.dev/docs/steering/>, custom agents: <https://kiro.dev/docs/custom-agents/>, hooks: <https://kiro.dev/docs/hooks/>, permissions: <https://kiro.dev/docs/permissions/>, MCP: <https://kiro.dev/docs/mcp/configuration/>, skills: <https://kiro.dev/docs/skills/>, settings: <https://kiro.dev/docs/reference/settings/>
- RTK: <https://github.com/rtk-ai/rtk>
- Matt Pocock's skills: <https://github.com/mattpocock/skills>, skills CLI: <https://github.com/vercel-labs/skills>, <https://skills.sh>
- Ponytail: <https://github.com/DietrichGebert/ponytail>
- Conventional Commits: <https://www.conventionalcommits.org/>

## Working on this repo

A `.claude/` folder at the root, if you have one, is Claude Code's project config for working on this repo, not part of the stack; the whole folder (`settings.local.json` holds one machine's paths and permissions) is git-ignored.
