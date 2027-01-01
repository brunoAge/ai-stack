# ai-stack

[Português (pt-BR)](README.pt-BR.md)

ai-stack is two things: an installer for my AI coding stack, and the root of a [tree of docs repos](#docs-repos) (`copier copy` from here makes a Template repo or a Docs repo that carries this stack under `bootstrap/` and gets its updates later).

`./install.sh` puts rules, subagents, skills and an RTK hook into the config folder of each tool you choose (`~/.cursor/`, `~/.claude/`, `~/.kiro/`), and installs the CLI of a chosen tool when it is missing. It is my personal AI coding stack for [Cursor CLI](https://cursor.com/docs/cli/overview), [Claude Code](https://code.claude.com/docs/en/overview) and [Kiro CLI](https://kiro.dev/docs/cli/). Each of the three is optional: a tool you did not choose is left exactly as it is ([Choose your tools](#choose-your-tools)).

Premise of this repo and of every repo born from it: many people use them to learn and study, so every decision and convention says why it exists, with a source when there is one, and each repo explains its own structure (here: [Repo layout](#repo-layout)). The long reasoning lives in the [ADRs](docs/adr/).

The files are in `bootstrap/`: one folder per tool (`cursor/`, `claude-code/`, `kiro/`), and `shared/` for the rules and skills every tool gets, kept once. Cursor gets a shared rule as `.mdc`, Claude Code as it is, and Kiro as a steering file, with the frontmatter swapped for `inclusion: always` (see [Rule formats](#rule-formats)). Terms are defined in the [glossary](GLOSSARY.md).

**It is built for my machines and accounts.** The [personal rules](#personal-and-core-rules) and the [model slugs](#model-slugs-are-examples) are my choices, not defaults. Read [What changes in your HOME](#what-changes-in-your-home) and run `./install.sh --dry-run` before installing. On native Windows, use `install.ps1` instead ([Windows (PowerShell)](#windows-powershell)).

## Repo layout

Why each item exists:

| Item | Why it is here |
|---|---|
| `bootstrap/` | The files `install.sh` copies. Under the name the repos born from here give the same folder, so a path reads the same in all of them ([decision](docs/adr/0001-docs-tree-with-copier.md)) |
| `bootstrap/shared/` | The rules and skills every tool gets, once, so the three tools cannot drift ([Rule formats](#rule-formats)); in no tool's folder, because they belong to none ([decision](docs/adr/0003-tools-chosen-per-machine.md)) |
| `bootstrap/cursor/` | What only Cursor reads: its hook file, its workflow rule and the model budget |
| `bootstrap/claude-code/` | What only Claude Code reads: its `CLAUDE.md`, `RTK.md`, its own rules (workflow, rm guard), the five subagents, the rm guard and away mode hooks, its own skills (`sessoes`, `away-mode`, `gnome-screen`, all [optional](#optional-pieces)) and the opt-in permission rules |
| `bootstrap/kiro/` | What only Kiro reads: agents, the RTK hook, permissions, its workflow steering file |
| `templates/docs-repo/` | The docs template, the source copier renders into Template repos and Docs repos ([Docs repos](#docs-repos), and its own [`TEMPLATE-SOURCE.md`](templates/docs-repo/TEMPLATE-SOURCE.md)) |
| `copier.yml` | Makes this repo a copier template: the questions at birth and what each kind of repo leaves out |
| `docs/adr/` | The decisions that are hard to reverse, with the trade-offs, so a one-line why elsewhere can point to the long one |
| `docs/claude-code.md` | The Claude Code setup the install leaves to you (settings, permission modes, Remote Control), kept out of `bootstrap/claude-code/` because every `.md` there is copied into `~/.claude/` |
| `docs/windows.md` | The full setup on native Windows, step by step, with what works, what does not and the known problems |
| `docs/wsl.md` | The standard for WSL: `/tmp` on the disk, because in memory an agent's temporary files can fill it and take the memory of everything else, and Docker Desktop 4.101.0 or later, because with an older one Windows programs called from Linux can fail |
| `install.sh` | The one installer for the whole tree: it copies `bootstrap/` into the folders of your tools and records each change, so the uninstall undoes only those |
| `install.ps1` | The native Windows installer for Cursor only: rules, skills, Ponytail, Matt's skills and, when `rtk` is on the `PATH`, the Cursor hook. No CLI install, no RTK download, no uninstall ([Windows (PowerShell)](#windows-powershell)) |
| `check.sh` | `install.sh`'s self-check against throwaway homes, with the downloads stubbed out, so a change to the installer can be tested without touching your machine |
| `check.ps1` | The native Windows check: repo structure (including template markers, jinja/tmpl twins, and copier drop lines), a scratch `install.ps1` run, and the installed HOME (including the manifest `tools cursor` and `at` lines). The bash-only parts of `check.sh` are skipped |
| `GLOSSARY.md` | The terms, defined once, so the README, the skills and the template use the same words |
| `CHANGELOG.md` | The released versions, for the owners of the repos born from this one (`/release-template` writes it) |
| `TODO.md` | Later work, so it is written down without being promised |
| `README.md`, `README.pt-BR.md` | This guide, and a Portuguese summary for readers who prefer it |
| `LICENSE` | MIT, for this repo's own files ([Credits and licenses](#credits-and-licenses)) |
| `.gitignore` | Keeps `.claude/` out: Claude Code's project config for working on this repo holds one machine's paths ([Working on this repo](#working-on-this-repo)) |
| `.gitattributes` | LF line endings on every system, so the shell scripts keep working in WSL and Git Bash whatever `core.autocrlf` says ([Windows (PowerShell)](#windows-powershell)) |
| `.githooks/`, `.github/workflows/` | The [leak guard](#leak-guard) of this public repo: a pre-push hook on the owner's machine and the same scan in CI |

## Quick start

```bash
git clone https://github.com/brunoAge/ai-stack.git && cd ai-stack
./install.sh --dry-run     # the plan; writes and downloads nothing
./install.sh               # asks which tools, then before each overwrite, each remote installer and the personal rules
```

On native Windows, without bash, the Cursor commands are in [Windows (PowerShell)](#windows-powershell).

### Choose your tools

Cursor CLI, Claude Code and Kiro CLI are each optional, and none is the default. The machine says which ones it uses, and the stack configures only those: a tool you did not choose gets no file, hook, permission, steering, CLI installer or question. The choice belongs to the machine, not to the repo, because one team repo serves people who use different tools ([decision](docs/adr/0003-tools-chosen-per-machine.md)).

```bash
./install.sh                          # the first run at a terminal asks which tools
./install.sh --tools claude           # or name them: an agent's shell has no terminal to ask at
./install.sh                          # later runs, --yes and /update-stack keep to the remembered tools
./install.sh --tools kiro             # add a tool later
./install.sh --uninstall --only kiro  # drop one: what the install recorded for it goes, and the choice with it
```

- **Remembered.** The manifest keeps the choice in one line, `tools <names>`, so an update needs no flag. Naming a tool on the command line (`--tools`, or a tool in `--only`) adds it.
- **Never guessed.** A CLI on the `PATH` is shown in the question as a hint and is never taken as a choice. With no terminal, no `--tools` and nothing remembered, the run stops with exit code 1 before it writes anything.
- **One line about the rest.** Each run prints `tools of this machine: claude (left alone: cursor, kiro; --tools adds one)`. A tool that reaches the repo later shows up there and nowhere else, until you add it.
- **A machine installed by an older version** answers nothing: the tools its manifest has files of count as chosen. If Kiro was configured there only because `kiro-cli` was on the `PATH`, `./install.sh --uninstall --only kiro` takes it out.
- **Skills go to each tool's own folder** (`~/.cursor/skills/`, `~/.claude/skills/`, `~/.kiro/skills/`), one copy per chosen tool. Older versions kept one copy in `~/.agents/skills/`, but Cursor and Kiro read that folder by themselves ([Cursor](https://cursor.com/docs/context/skills), [Kiro](https://kiro.dev/docs/skills/)), so a tool you did not choose loaded them. The install leaves those old copies as they are, so the machine works as before, and warns that they are no longer updated. To move them: `./install.sh --uninstall --only skills` (first with `--dry-run`), then `./install.sh`. A file you changed there stays; delete that skill's folder to get the stack's copy.
- **Matt Pocock's skills** go the same way. The skills CLI fetches them once into a temporary `HOME`, and the install copies each one from there, never over a folder of that name: asked to install for a tool, that CLI keeps a copy in `~/.agents/skills/`, which several tools read.
- **A folder that is a link into another tool** (`~/.claude/skills` into `~/.kiro`, `~/.cursor` or `~/.agents`, say) is skipped with a warning, because the files would configure that other tool. So is a link to a folder that does not exist. A link to anywhere else, such as a dotfiles repo, is followed. On native Windows, `install.ps1` writes through `~\.cursor\skills` when that folder is a reparse point, including a junction into `~\.agents\skills`.
- **One limit: a Cursor of your own may load what Claude Code got.** The stack writes nothing for a Cursor you did not choose, but Cursor reads `~/.claude/` by itself: its IDE runs the hooks and loads the skills and subagents it finds there. To stop the hooks, turn off **Include Third-Party Plugins, Skills, and Other Configs** (Settings, Agents, Third-Party Imports; on by default). Cursor's docs do not say whether it also covers skills and subagents, and its CLI has no such switch ([sources](docs/adr/0003-tools-chosen-per-machine.md#consequences)).

### Optional pieces

Three pieces of Claude Code come from how the owner of this repo works, and not everyone works that way: `away-mode`, `sessoes` and `gnome-screen` (GNOME desktop only). They are here because the pattern can serve other people, and off by default because each one changes what your sessions do. An install names them in one line and leaves them out until you ask:

```bash
./install.sh --only away-mode              # add one (or more: --only away-mode,sessoes)
./install.sh                               # later runs keep it up to date
./install.sh --uninstall --only away-mode  # take it out; later runs do not bring it back
```

| Piece | The problem it solves | How it is used | What it costs |
|---|---|---|---|
| [`away-mode`](#away-mode) | You leave a session working, it stops at the first approval prompt, and you come back to find nothing done | Open the session in a git worktree, in auto mode, give it the task, type `/away-mode on` and leave. It skips what would need your approval and lists it at the end. Back at the machine: `/away-mode off`, read the report, review the branch, push it yourself ([step by step](docs/claude-code.md#away-mode)) | Next to nothing: the hook starts only on an approval prompt or a `git push` |
| [`sessoes`](bootstrap/claude-code/skills/sessoes/SKILL.md) (Portuguese for "sessions") | One long session that does everything gets slow and mixes subjects, and several opened by hand are hard to follow | One main session talks to you and opens another in the background for each task, each in its own folder or worktree. You ask it "open a session in that repo to do X", "how are the others?" or "stop that one", also from the phone through [Remote Control](docs/claude-code.md#remote-control) | Each session spends your quota on its own, and background sessions are a research preview |
| [`gnome-screen`](bootstrap/claude-code/skills/gnome-screen/SKILL.md), **GNOME only** (not KDE, macOS, Windows or WSL) | Claude Code's own [computer use](https://code.claude.com/docs/en/computer-use) does not cover Linux, so a guide with a print of a menu needs a person to open the menu and hold it | You ask "take a print of that icon's menu". It shows the steps, you say yes and leave the mouse alone, and it opens the menu, takes the screenshot and closes it. No daemon, extension or package beyond what Ubuntu brings | The screenshot permission GNOME stores is for every program of your user, so the skill [undoes it](bootstrap/claude-code/skills/gnome-screen/SKILL.md#permission) when the work ends and GNOME asks you again in the next one. Claude reads all that is on the screen. It does not type text or find windows: for that there are projects such as [computer-use-linux](https://github.com/agent-sh/computer-use-linux) and [deskwright](https://pypi.org/project/deskwright/) (not tested here), which install more |

A machine that already has `away-mode` or `sessoes`, from a version that installed them for everyone, keeps them, and a run without `--only` keeps them up to date.

### Before you run it

**One repo per machine.** This repo's `install.sh` is for a machine that follows ai-stack directly. If your team or company has a repo born from it ([Docs repos](#docs-repos)), run that repo's `install.sh` instead: it installs this stack plus the pieces of the repos in between, and installing from here would replace its files with the generic ones. An install from here on a machine with no repo recorded yet says so. After it, the manifest knows which repo the machine follows, and an install from another one lists what it would replace and asks; `--yes` stops there, because an agent runs with `--yes` and the repo may be its own mistake. To move the machine on purpose, add `--switch-repo`; the same goes for a checkout you moved or cloned again at another path, since the manifest knows a repo by its path.

Requires `bash`, `curl`, `jq` (`sudo apt install jq` on Debian and Ubuntu, `sudo dnf install jq` on Fedora, `brew install jq` on macOS), and Node.js (`npx`) for [Matt Pocock's skills](https://github.com/mattpocock/skills) (a public collection of agent skills by Matt Pocock, a TypeScript educator). `install.ps1` needs PowerShell and Git instead: it clones Matt's repo and does not call `npx`. Then log in to the tools you chose: `agent login` (Cursor CLI), run `claude` once (Claude Code), `kiro-cli login` (Kiro). Run `/setup-matt-pocock-skills` once per repo.

**Remote code without a pin.** The official installer of each chosen tool's CLI (`curl | bash`) runs whatever upstream serves on the day. The RTK installer is pinned ([Pins and versions](#pins-and-versions)). Each one asks first and shows its URL (no terminal: no; `--yes`: yes). `--dry-run` prints each command without running it, and `--only` leaves out the pieces you do not want (`cli`, `rtk`, `skills`). A remote step that fails is reported and the rest of the install goes on; the run then exits 1.

**Run by an agent.** An agent's shell has no terminal on stdin, so every question gets no: remote installers, files that differ, hooks in existing files, personal rules and the uninstall are skipped, and the script prints a warning saying so. On a machine with no tool chosen yet the script stops and says so: ask the user which tools they use, and pass them with `--tools`; never pick for them. Run `./install.sh --dry-run`, show its output to the user, and only after their ok run `./install.sh --yes`. On native Windows, the dry run is `powershell -ExecutionPolicy Bypass -File .\install.ps1 -DryRun -Tools cursor` and the ok is `powershell -ExecutionPolicy Bypass -File .\install.ps1 -Yes -Tools cursor`. `--yes` leaves the [personal rules](#personal-and-core-rules) out: ask the user whether they want them, and add `--personal-rules` only after a yes. On Windows the switch is `-PersonalRules`; when the manifest already lists those rules, the dry run and the ok include it so the plan shows them. `--yes` never replaces the user's `~/.claude/CLAUDE.md`; it only appends `@RTK.md` to it.

## What changes in your HOME

Everything the install can touch, before you run it, for the tools you chose: the rows of a tool you did not choose do not apply. `--only` limits one run to some [parts](#options); `--dry-run` prints the exact list for your machine.

| Path | Change | Part |
|---|---|---|
| `~/.local/bin/agent`, `claude`, `kiro-cli`, `rtk` | Official installers add the missing CLIs of the chosen tools, and RTK, each after a yes (they also write their own data; see their docs) | `cli`, `rtk` |
| `~/.local/bin/copier` | [copier](https://copier.readthedocs.io) 9.19.1 for the [docs repos](#docs-repos), after a yes: `uv tool install copier==9.19.1` (or `pipx install`); a different version only gets a warning | `cli` |
| `~/.cursor/rules/` | `workflow-preferences.mdc`, `ponytail.mdc`, and the personal rules if chosen; offers to rename an old `model-slots.mdc` to `.bak` | `rules` |
| `~/.cursor/hooks.json` | Adds one `preToolUse` entry (`rtk hook cursor`); the rest of the file stays | `rtk` |
| `~/.claude/rules/`, `~/.claude/agents/` | `workflow-preferences.md`, `rm-temp.md`, `ponytail.md`, personal rules if chosen; the five subagents | `rules` |
| `~/.claude/hooks/rm-fora-do-temp.py` | The [rm guard](#rm-guard) hook | `rules` |
| `~/.claude/hooks/away_mode.py`, `~/.claude/skills/away-mode/` | Only if you add it ([Optional pieces](#optional-pieces)): the [away mode](#away-mode) hook and its switch | `away-mode` |
| `~/.claude/skills/sessoes/` | Only if you add it ([Optional pieces](#optional-pieces)): the skill that opens and follows other sessions | `sessoes` |
| `~/.claude/skills/gnome-screen/` | Only if you add it ([Optional pieces](#optional-pieces)): the skill and its script for screenshots, mouse and keyboard on GNOME. The uninstall leaves the screenshots (`~/.cache/gnome-screen/`) and, if a session ended without undoing it, [the permission GNOME stored](bootstrap/claude-code/skills/gnome-screen/SKILL.md#permission) | `gnome-screen` |
| `~/.claude/CLAUDE.md`, `~/.claude/RTK.md` | A missing `CLAUDE.md` is created with one line, `@RTK.md`. An existing one is never replaced: if it lacks that line, the install asks and appends it, the rest stays. The uninstall takes out only that line | `rtk` |
| `~/.claude/settings.json` | Adds one `PreToolUse` entry (`rtk hook claude`); the rest of the file stays | `rtk` |
| `~/.claude/settings.json` | Only on request (`--claude-permissions`, or yes to the question): adds the missing rules of [`bootstrap/claude-code/permissions.json`](bootstrap/claude-code/permissions.json) to `permissions.allow`, `permissions.ask` and `permissions.deny`, each one recorded, so the uninstall takes out only those | `rules` |
| `~/.claude/settings.json` | Adds one `PreToolUse` entry that runs the rm guard (`python3 <CLAUDE_HOME>/hooks/rm-fora-do-temp.py`), only when `python3` is on the `PATH` and runs, and not on native Windows; an entry that already runs a file of that name counts as present. The rest of the file stays | `rules` |
| `~/.claude/settings.json` | Only with the optional piece `away-mode`: adds two entries that run it (`python3 <CLAUDE_HOME>/hooks/away_mode.py`), one for approval prompts (`PermissionRequest`) and one for `git push` (`PreToolUse`, with an `if` filter), only when `python3` is on the `PATH` and runs, and not on native Windows; they do nothing until you turn away mode on. The rest of the file stays | `away-mode` |
| `~/.cursor/skills/`, `~/.claude/skills/`, `~/.kiro/skills/` | In each chosen tool's folder, a copy of `update-stack/`, `troglodita/` and the docs repo skills (`new-docs-repo/`, `update-docs-repo/`, `release-template/`), and Matt's skills (the skills CLI fetches them into a temporary `HOME`, using npm's cache there, and the install copies them from it; a skill folder already there is kept). A skill folder there that is a symlink is skipped, and so is a folder that is a symlink into another tool's ([Choose your tools](#choose-your-tools)). On native Windows, `install.ps1` writes through `~\.cursor\skills` when that folder is a reparse point. | `skills` |
| `~/.agents/skills/` | `install.sh` writes nothing there. The stack's skills an older version put there, and its links to them in `~/.claude/skills/`, stay as they are until you move them (`--uninstall --only skills`, then the install). On native Windows, if `~\.cursor\skills` is a junction or directory symlink, including one that points at `~\.agents\skills`, `install.ps1` writes through that link | `skills` |
| `~/.kiro/` | `agents/` (five agents), `hooks/rtk.json`, `settings/permissions.yaml`, `steering/*.md` (rules, Ponytail, `rtk.md`) | `rules`, `rtk` |
| `~/.agents/.ai-stack-manifest` | The install manifest: one line per change the install made (`file`, `hook`, `line` or `link`, then the path), so the uninstall undoes only those, plus one `from <path><TAB><repo>` line per file it installed or found identical, with the repo it came from: an install from another repo (a docs repo, say) lists the files it would replace and asks once before any step (`--yes` does not answer it, `--switch-repo` does), and a yes moves every `from` line to the new repo. One `at <repo><TAB><commit>` line says which commit the last install came from (not written by a run with `--only` naming pieces, nor by one with no terminal and no `--yes`). One `tools <names>` line holds the [tools this machine chose](#choose-your-tools). A real install starts it, even empty, and nothing removes it: a full uninstall leaves it empty, so a later uninstall finds nothing to undo and a later install adopts nothing. On native Windows, `install.ps1` also records a `file` line for a path that was already identical, and it has no uninstall: do not delete every path the manifest lists as if this install created it | |
| `<file>.bak` | Next to a file a yes overwrote, made only the first time, so it stays your original; no tool loads it. An older copy the stack itself wrote (listed in the manifest, and a version in this repo's git history) gets no `.bak`. When a `.bak` exists and the file changed again, the question says the current version will not be kept. On native Windows, `install.ps1` keeps that later file as `<file>.<timestamp>.bak` when the first `.bak` already differs | |

A file that is missing is created; a file that is identical is left alone; a file that differs shows a diff and is overwritten only after a yes. A target that is a symlink (into a dotfiles repo, say) is skipped with a warning, and the uninstall keeps it; for `hooks.json` and `settings.json` the warning prints the `jq` command that adds or removes the hook in the file the link points to. On native Windows, `install.ps1` writes through a skills folder that is a reparse point (junction or directory symlink) and leaves the link in place; it skips only `hooks.json` when that file is a reparse point, with a warning, and the run can still exit 0.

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
- The RTK hook entries come out of `~/.cursor/hooks.json` and `~/.claude/settings.json`, and the rm guard and away mode entries and the permission rules the install added out of `~/.claude/settings.json`; the rest of each file stays. When the stack's entries were the only change to a file, its `.bak` (the file from before the stack's first change) comes back; a file the stack created gets no `.bak` (the manifest says `made`), and is removed once it holds none of the stack's entries. With two entries in `settings.json`, the dry run plans each removal against the file as it is now, so it says "remove" where the real run ends by restoring the `.bak`.
- What an older version left in `~/.agents/skills/` goes like any other file, and so do its links in `~/.claude/skills/` to the repo's skills. Real folders are never touched.
- `--uninstall --only <tool>` drops one tool: only what the manifest lists for it goes, and the tool leaves the `tools` line, so the next update does not bring it back. A full uninstall leaves no tool chosen. With `--tools` or `--kiro` the uninstall stops before any change and gives this command.
- Only the tools the manifest knows are read: a tool you never chose is not looked at, whatever state its config is in. What an older version left in `~/.agents/skills/` is of no single tool, so it goes with the last tool, or with a full uninstall.
- Folders left empty are removed, never `~/.cursor`, `~/.claude`, `~/.kiro` or `~/.agents` themselves.
- Ponytail: if a copy is on disk, the real run fetches the pinned file to compare (the dry run does not).
- The manifest: each change it lists is dropped once handled (a file you changed is yours from then on); links to Matt's skills stay listed until those skills go. The file itself stays, empty after a full uninstall and still listing the rest after `--only`, so a second `--uninstall` changes nothing that was there before.

It stays: the CLIs and RTK (each has its own uninstall in its docs), Matt's skills (nothing records them, since only a new fetch could tell a copy you changed: delete their folders in the tool's skills folder; for a set an older version installed, `npx --yes skills@1.9.0 remove <names> -g -y`, and a second `--uninstall` then removes their dangling links), `model-slots.mdc.bak`, and the files you changed. Older versions are recognized through the repo's git history, so run it from a git checkout: from a copy without `.git`, a file installed by an older version differs from the current one and is kept.

On native Windows there is no uninstall for the Cursor part. `install.ps1` records each Matt skill file in the manifest, and it also records a file that was already identical: do not delete every path the manifest lists as if this install created it. Remove by hand only what you want gone ([Windows (PowerShell)](#windows-powershell)).

## Options

| Option | Effect |
|---|---|
| `-n`, `--dry-run` | Prints every step, with diffs, without writing or downloading. Ponytail is only named, not fetched |
| `--tools LIST` | The tools this machine uses, comma-separated: `cursor`, `claude`, `kiro`. Only those are configured, and the manifest remembers the choice, so a later run needs no flag; naming a tool later adds it. Without it, the first install asks at a terminal and stops when there is none ([Choose your tools](#choose-your-tools)) |
| `--only LIST` | Comma-separated parts. Tools: `cursor`, `claude`, `kiro`. Pieces: `cli` (the agent CLIs and copier), `rtk` (RTK, its hooks, `RTK.md`, the `@RTK.md` line in `CLAUDE.md`, Kiro's `rtk.md`), `skills` (Matt's skills, `update-stack`, `troglodita` and the docs repo skills in each tool's skills folder), `rules` (rules, steering, agents, Ponytail, Kiro permissions, Claude Code's rm guard hook). [Optional pieces](#optional-pieces), for Claude Code, installed only when named here: `away-mode`, `sessoes`, `gnome-screen`. A tool alone gets all pieces, a piece alone goes to the chosen tools, both together give only those pieces for those tools: `--only claude,rules` installs only Claude Code's rules and agents. It narrows one run; a tool named here that the machine had not chosen is chosen from then on, like `--tools`. The repo's git hooks (`core.hooksPath .githooks`) are turned on only by a run without `--only` |
| `--kiro` | The same as `--tools kiro`, kept for older commands |
| `--personal-rules` | Installs the [personal rules](#personal-and-core-rules) without asking |
| `--claude-permissions` | Adds the [Claude Code permission rules](#claude-code-permissions) to `~/.claude/settings.json` without asking. Without it the install shows the diff and asks; no terminal, or `--yes` alone, leaves them out |
| `-y`, `--yes` | Answers yes to every question: run the remote installers, overwrite (keeping `.bak`), add a hook to an existing file, append `@RTK.md` to an existing `CLAUDE.md`, apply the uninstall. It does not include the personal rules nor the Claude Code permission rules, and it stops, with exit code 1 and nothing changed, when the machine follows another repo of the tree, or this one at another path. `ASSUME_YES=1` does the same |
| `--switch-repo` | Moves the machine to this repo when it follows another one of the tree, or this one at another path ([Quick start](#quick-start)). Each file that differs still shows its diff and asks, unless `--yes` |
| `--uninstall` | See [Uninstall](#uninstall). Combines with `--dry-run`, `--yes` and `--only`; `--uninstall --only kiro` drops one tool |
| `--legacy-uninstall` | `--uninstall` for an install by an older version that left no manifest: it goes by content alone, so a file you had before that matches the repo goes too. With a manifest it is `--uninstall` |
| `-h`, `--help` | Prints the options |

`CLAUDE_HOME` (default `$CLAUDE_CONFIG_DIR`, else `~/.claude`), `KIRO_HOME` (Kiro's own variable, default `~/.kiro`; [settings](https://kiro.dev/docs/reference/settings/)) and `CURSOR_HOME` point the script at other folders, and `AGENTS_HOME` (default `~/.agents`) at the manifest's. `DRY_RUN=1` is `--dry-run`.

Self-check (syntax, shellcheck warnings if installed, and the install and uninstall logic against temp dirs, with `curl`, `npx`, `uv` and `pipx` stubbed out): `./check.sh`. On native Windows, `powershell -ExecutionPolicy Bypass -File .\check.ps1` is the Windows check ([Windows (PowerShell)](#windows-powershell)). The workflow [`.github/workflows/tests.yml`](.github/workflows/tests.yml) runs `python3 -m unittest discover -s templates/docs-repo/bootstrap/scripts`, `python3 -m unittest discover -s .githooks` (the pre-push hook, with a fake `HOME` and a fake `gh`), and `bash check.sh` on Ubuntu, and `install.ps1` then `check.ps1` with Windows PowerShell on `windows-latest`, on every branch push and pull request. The tests do not depend on one machine.

## What's in it

| Piece | What it does | Comes from |
|---|---|---|
| [Cursor CLI](https://cursor.com/docs/cli/overview) (`agent`), [Claude Code](https://code.claude.com/docs/en/overview) (`claude`), [Kiro CLI](https://kiro.dev/docs/cli/) (`kiro-cli`) | The agents, each one optional | Official installers |
| [RTK](https://github.com/rtk-ai/rtk) (Rust Token Killer) | Hook that rewrites shell commands to cut tokens, plus the instructions that explain it | [`bootstrap/cursor/hooks.json`](bootstrap/cursor/hooks.json), [`bootstrap/claude-code/RTK.md`](bootstrap/claude-code/RTK.md) (imported by [`CLAUDE.md`](bootstrap/claude-code/CLAUDE.md); Kiro's `rtk.md` is made from it), [`bootstrap/kiro/hooks/rtk.json`](bootstrap/kiro/hooks/rtk.json) |
| [Matt Pocock's skills](https://github.com/mattpocock/skills) | On-demand procedures such as `/ask-matt`, `/tdd`, `/grill-me`. `install.sh` fetches them with their own installer, not vendored here, and copies them into each chosen tool's skills folder ([Choose your tools](#choose-your-tools)). `install.ps1` clones the pinned commit with Git instead | Third-party project |
| `ponytail` (core) | Lazy senior dev mode: smallest complete change | Fetched from [DietrichGebert/ponytail](https://github.com/DietrichGebert/ponytail), pinned to a commit in `install.sh` |
| `workflow-preferences` (core) | Which model runs the main session and each subagent role, the suggestion to search for something ready before creating a new piece, the what, why and when of what the agent writes for a person: request, to-do, card, pull request, request for a decision (from [5W2H](https://digital.ahrq.gov/health-it-tools-and-resources/evaluation-resources/workflow-assessment-health-it-toolkit/all-workflow-tools/5w2h); a docs repo has its own, longer version in `patterns/5w2h.md`), and the Git conventions. In Cursor the roles exist only in this rule: Cursor CLI reads declared agents (`.cursor/agents/`) at project level only | [Cursor](bootstrap/cursor/rules/workflow-preferences.mdc), [Claude Code](bootstrap/claude-code/rules/workflow-preferences.md), [Kiro](bootstrap/kiro/steering/workflow-preferences.md) |
| [Claude Code subagents](bootstrap/claude-code/agents/) | `executor` (Haiku), `researcher` and `reviewer` (Sonnet; read-only by instruction: they have a shell to run read commands), `implementer` (Opus), `especialista` (Fable, second opinion before a high-stakes decision) ([sub-agents](https://code.claude.com/docs/en/sub-agents)) | `bootstrap/claude-code/agents/` |
| [Kiro custom agents](bootstrap/kiro/agents/) | The same five roles, with Kiro model ids ([custom agents](https://kiro.dev/docs/custom-agents/)) | `bootstrap/kiro/agents/` |
| [rm guard](#rm-guard) (core, Claude Code only) | A Claude Code hook and a rule: an `rm` outside Claude Code's temp folder asks the user, in every permission mode, and one whose target the hook cannot see is refused with how to write it | [`bootstrap/claude-code/hooks/`](bootstrap/claude-code/hooks/rm-fora-do-temp.py), [`bootstrap/claude-code/rules/rm-temp.md`](bootstrap/claude-code/rules/rm-temp.md) |
| [Away mode](#away-mode) (Claude Code only, [optional](#optional-pieces)) | While the person is away (`/away-mode on`), every approval prompt becomes a refusal the session works around, and `git push` is denied | [`bootstrap/claude-code/hooks/`](bootstrap/claude-code/hooks/away_mode.py), [`bootstrap/claude-code/skills/away-mode/`](bootstrap/claude-code/skills/away-mode/SKILL.md) |
| [Kiro permissions](bootstrap/kiro/settings/permissions.yaml) | Allows the rtk forms of read-only git commands and starting the five sub-agents without a prompt, and blocks `--output` in `git diff`, `git log` and `git show`, for the reasons in [Claude Code permissions](#claude-code-permissions) ([permissions](https://kiro.dev/docs/permissions/)) | `bootstrap/kiro/settings/` |
| [`update-stack`](bootstrap/shared/skills/update-stack/SKILL.md) | `/update-stack`: runs this repo's `install.sh` as a dry run, or `install.ps1` for Cursor on native Windows, shows the plan and applies it after your ok, updates Matt's skills, and checks for newer pins (see [Update](#update)) | `bootstrap/shared/skills/` |
| [`new-docs-repo`](bootstrap/shared/skills/new-docs-repo/SKILL.md), [`update-docs-repo`](bootstrap/shared/skills/update-docs-repo/SKILL.md), [`release-template`](bootstrap/shared/skills/release-template/SKILL.md) | Create a docs repo or Template repo, bring it up to its parent repo's latest tag (or list what is inherited, with `status`), and release a template version. See [Docs repos](#docs-repos) | `bootstrap/shared/skills/` |
| [`sessoes`](bootstrap/claude-code/skills/sessoes/SKILL.md) (Claude Code only, [optional](#optional-pieces)) | The main session opens, follows, messages and stops other Claude Code sessions in the background (`claude --bg`, `claude agents`, `SendMessage`), also on another machine of the same account through Remote Control, and asks before trusting a new folder. Needs a Claude Code with background sessions (a research preview). Cursor's agent also reads `~/.claude/skills/` for compatibility ([skills](https://cursor.com/docs/context/skills)), so the skill's description says it is Claude Code only | `bootstrap/claude-code/skills/` |
| [`troglodita`](bootstrap/shared/skills/troglodita/SKILL.md) | Compressed pt-BR replies (telegraphic diagnoses, imperative actions) while the mode is on; text that leaves the chat only when asked. The personal rule `pt-br` turns it on for chat replies. A personal version of [leninejunior/troglodita](https://github.com/leninejunior/troglodita) | `bootstrap/shared/skills/` |
| Personal rules | See below | `bootstrap/shared/rules/` (`model-budget`: `bootstrap/cursor/rules/`) |

Not here on purpose: permissions, MCP (Model Context Protocol) servers and other personal settings (`~/.cursor/cli-config.json`, `~/.claude/settings.json` beyond the RTK hook, the rm guard, away mode and the opt-in permission rules, `~/.claude.json`, `~/.kiro/settings/mcp.json` and `cli.json`). Each machine keeps its own. The exceptions are Kiro's `permissions.yaml` and, on request, Claude Code's [permission rules](#claude-code-permissions): without them, every rtk-rewritten command prompts (and, in Kiro, every sub-agent launch).

### What each tool gets

Use one tool, two or all three ([Choose your tools](#choose-your-tools)). Each chosen one gets the same core, in its own format; where they differ, the reason is in the last column.

| Piece | Cursor | Claude Code | Kiro | Why they differ |
|---|---|---|---|---|
| Shared rules (core and personal) | `~/.cursor/rules/*.mdc` | `~/.claude/rules/*.md`, the same bytes | `~/.kiro/steering/*.md`, frontmatter `inclusion: always` | Only the format ([Rule formats](#rule-formats)) |
| `workflow-preferences` | Its own `.mdc` | Its own `.md` | Its own steering | Each tool has its own models and its own way to start a subagent |
| `model-budget` (personal) | Yes | No | No | A budget for third-party models inside Cursor |
| Ponytail | Rule | Rule | Steering | Only the format |
| RTK hook | `hooks.json`, `preToolUse` on `Shell` | `settings.json`, `PreToolUse` on `Bash` | `hooks/rtk.json` | Each tool's hook format |
| RTK instructions | None | `RTK.md`, imported by `CLAUDE.md` | `steering/rtk.md` | Not carried over to Cursor yet: the hook works without them |
| Subagents | None declared: the roles live in the rule | Five agents in `~/.claude/agents/` | Five agents in `~/.kiro/agents/` | Cursor CLI reads declared agents only at project level (`.cursor/agents/`); the Cursor IDE also loads the ones in `~/.claude/agents/` ([One limit](#choose-your-tools)) |
| Shared skills (`update-stack`, `troglodita`, the docs repo skills) | `~/.cursor/skills/` | `~/.claude/skills/` | `~/.kiro/skills/` | A copy each, in the tool's own folder: `~/.agents/skills/` is read by several tools, chosen or not |
| Matt's skills | `~/.cursor/skills/` | `~/.claude/skills/` | `~/.kiro/skills/` | A copy each, as above |
| [`sessoes`](bootstrap/claude-code/skills/sessoes/SKILL.md) | No | `~/.claude/skills/sessoes/`, if added ([optional](#optional-pieces)) | No | It drives `claude --bg` and `SendMessage`. Cursor's agent also reads `~/.claude/skills/`, so the skill says it is Claude Code only |
| [rm guard](#rm-guard) | No | Hook and rule | No | The temp folder it trusts is Claude Code's |
| [Away mode](#away-mode) | No | Hook and skill, if added ([optional](#optional-pieces)) | No | It answers Claude Code's `PermissionRequest` event |
| [`gnome-screen`](bootstrap/claude-code/skills/gnome-screen/SKILL.md) | No | `~/.claude/skills/gnome-screen/`, if added ([optional](#optional-pieces)) | No | Used only from Claude Code so far; the script itself runs in any shell on GNOME |
| Permissions | None | [Permission rules](#claude-code-permissions), opt-in | `settings/permissions.yaml`, installed | Kiro's file is the stack's own; Claude Code's go into your `settings.json`, so they are asked for; Cursor's `cli-config.json` also holds the CLI's own state (login, model), so the stack does not write it |
| Setup guide | This README | [`docs/claude-code.md`](docs/claude-code.md) | [Kiro notes](#kiro) | Claude Code has the most machine-level setup (modes, Remote Control) |

A skill that runs a script of its own names it by a path relative to the skill's folder (`scripts/check.py`, which the agent resolves from the folder it loaded the `SKILL.md` from), never by a fixed one such as `~/.agents/skills/<name>/scripts/check.py`: the same skill is installed once per chosen tool, in `~/.cursor/skills/`, `~/.claude/skills/` or `~/.kiro/skills/`, and a fixed path is right for one of them at most. The same goes for the messages a script prints and for the docs that tell someone to run it. A permission rule a person wrote with the old path (in `~/.claude/settings.json`, say) no longer matches after the move: it has to name the new folder.

### Add a tool

A tool is its folder plus one block in `install.sh`: no shared step of the script names a tool, so there is no `if kiro` to hunt for.

1. Create `bootstrap/<tool>/`, with the files only that tool reads; what it shares with the others is already in `bootstrap/shared/`.
2. In `install.sh`, under "The tools", add its name to `TOOLS` and write its block next to the other three:

   ```bash
   TOOLS="cursor claude kiro mytool"

   mytool_tool() { # required: the facts the shared steps read
     T_HOME=${MYTOOL_HOME:-$HOME/.mytool} T_DIR=mytool T_NAME="My Tool" T_BIN=mytool
     T_URL=https://example.com/install T_DOC=https://example.com/docs/install
     T_SKILLS=$T_HOME/skills T_SHARED="" # T_SHARED=1 when the tool also loads skills from ~/.agents/skills/
   }
   mytool_rule() { copy_file "$1" "$T_HOME/rules/$2.md"; } # one shared rule, in the tool's format
   mytool_files() { if want rules; then copy_file "$(stack_root)/mytool/own.md" "$T_HOME/own.md"; fi; }
   ```

   Only `mytool_tool` is required, and its home variable is `<NAME>_HOME`, the tool's name in capitals: `check.sh` points each tool at a scratch folder through it. Optional: `mytool_settings check|add|remove` (entries in a JSON file of the person), `mytool_models` and `mytool_render`; the comment above `TOOLS` says what each does. `copy_file` already does the dry run, the diff and the question, the `.bak`, the manifest, the uninstall, the adoption and the repo switch. `--help`, the question and the "left alone" line read `TOOLS`.
3. Run `./check.sh`. Its cases about the tools loop over `TOOLS` and the facts (each tool chosen alone with the others untouched, the remembered choice, the drop), so the new tool is covered with no edit there; add a case only for what its `_files` or `_settings` do that the others do not.
4. For the repos born from ai-stack: a symlink `templates/docs-repo/bootstrap/<tool>` to `../../../bootstrap/<tool>`, and the folder in `STACK` of `indices.py` and in the tuple of `aviso_sessao.py` that lists `"shared", "cursor", "claude-code", "kiro"` (both in `templates/docs-repo/bootstrap/scripts/`; then `python3 -m unittest discover -s templates/docs-repo/bootstrap/scripts`). If a repo may leave the tool out: a `drop` choice and an `_exclude` line in both `copier.yml` files, as `kiro` has.
5. Docs: a column in the table above, a row in [What changes in your HOME](#what-changes-in-your-home), the tool's name in `--tools` and `--only` of [Options](#options), and a line in `CHANGELOG.md`.

No machine gets the new tool by itself: it shows up in the "left alone" line, and `--tools <tool>` adds it.

On Windows without WSL, `install.ps1` sets up Cursor, and `install.sh`, in Git Bash, Claude Code: [`docs/windows.md`](docs/windows.md). In WSL the install runs as on Linux; keep `/tmp` on the disk and Docker Desktop up to date there: [`docs/wsl.md`](docs/wsl.md).

### Personal and core rules

Core rules go to everyone: `workflow-preferences`, `ponytail` and the RTK instructions. Personal rules are my habits and stay out unless you ask for them (`--personal-rules`, or yes to the install's question). The list is `PERSONAL_RULES` in `install.sh`. A repo born with the copier answer `drop` `personal-rules` has none of them, and a rule a Template repo's Org layer lists is not personal there ([Docs repos](#docs-repos)):

| Rule | What it does |
|---|---|
| [`abbreviaturas`](bootstrap/shared/rules/abbreviaturas.md) (in Portuguese) | Expand a domain acronym on first use in prose |
| [`pt-br`](bootstrap/shared/rules/pt-br.md) | Reply in Brazilian Portuguese to Portuguese, with the `troglodita` skill in chat; code and docs in the repo's language |
| [`horarios`](bootstrap/shared/rules/horarios.md) | Write every time in -03 (America/Sao_Paulo); convert UTC sources first |
| [`shell-zsh`](bootstrap/shared/rules/shell-zsh.md) | Commands work in zsh with Oh My Zsh |
| [`sudo-pkexec`](bootstrap/shared/rules/sudo-pkexec.md) | Root on Linux via [pkexec](https://polkit.pages.freedesktop.org/polkit/pkexec.1.html), asked first; the password never passes through the agent |
| [`model-budget`](bootstrap/cursor/rules/model-budget.mdc) (Cursor only) | My budget for third-party models in Cursor: an `other_models: open\|closed` switch, Gemini Carbon when I ask for the "ceiling", a hand-off prompt when I ask for effort "high", and the models I leave out |

## Update

`git pull`, then `./install.sh` again: it leaves what is identical alone, and asks, with the diff, about each file that differs. On native Windows, `git pull` and then `install.ps1` again for Cursor ([Windows (PowerShell)](#windows-powershell)), and `install.sh` in Git Bash for Claude Code ([`docs/windows.md`](docs/windows.md#5-the-stack-for-claude-code)).

Or, in an agent chat, Claude Code or Kiro session opened in this repo, `/update-stack`. It runs `./install.sh --dry-run`, shows you the plan, and after your ok runs `./install.sh --yes` with the flags your machine already uses (`--personal-rules`, `--claude-permissions`); the tools are the ones the manifest remembers. On native Windows, for Cursor, it runs `powershell -ExecutionPolicy Bypass -File .\install.ps1 -DryRun -Tools cursor` (with `-PersonalRules` when the manifest already lists those rules) and, after the ok, the same flags with `-Yes`; Claude Code there gets a plan of its own. The skill holds no copy of the installer's logic: a second installer written in prose would drift from the script, and nothing would test it. What it adds is what the script does not do: it updates Matt's skills (the list in his `plugin.json`; skills you have that are not in it are reported as "not in Matt's list", never removed unless you ask), lists broken skill links an older version left in `~/.claude/skills/`, and reports newer versions of the Ponytail, Matt's skills, `skills` and RTK pins. It never commits.

A machine does not follow its repo by itself, so an install notes the commit it came from in the manifest, and in a repo born from this one a Claude Code session says when the stack on the machine is behind (`bootstrap/scripts/aviso_sessao.py`; [Docs repos](#docs-repos)).

## Notes and gotchas

### Rule formats

A shared rule is a `.md` file with Cursor's frontmatter (`description`, `alwaysApply`). Cursor gets the same bytes as `.mdc`, the extension its rules must have ([rules](https://docs.grok.com/build/agents-window/rules)), and Claude Code as `.md`: from a rule's frontmatter it reads only `paths`, which none of these set, so they always load, and the Cursor keys do nothing there. Kiro reads `inclusion` instead, so the install replaces the frontmatter with `inclusion: always` ([steering](https://kiro.dev/docs/steering/)). `workflow-preferences.mdc` and `model-budget.mdc` are Cursor only (`CURSOR_ONLY` in `install.sh`).

### Model slugs are examples

The model slugs in the workflow preferences and agent files are my choices for my plans and quotas: `opus`, `sonnet`, `haiku` and `fable` in Claude Code, the latest `grok-*`, Composer 2.5 and `claude-opus-5-5-medium` in Cursor (plus `gemini-4-carbon` in `model-budget`), `claude-haiku-5.5`, `claude-sonnet-5.5`, `claude-opus-5.5` and `gpt-5.6-sol` in Kiro. Change them to models your account lists; the install ends by listing the files that hold them. Fable needs access to it: without it, set `model: opus` in `~/.claude/agents/especialista.md` and drop the "Fable doing the work" case from `~/.claude/rules/workflow-preferences.md`.

### Claude Code

- Matt's `code-review` has the same name as Claude Code's built-in skill: once it is in `~/.claude/skills/`, `/code-review` is Matt's.
- Since v2.1.277 Claude Code reads a repo's `AGENTS.md` by itself when there is no `CLAUDE.md` (or `CLAUDE.local.md`) in the folder or above it; with one, import it there with a line `@AGENTS.md` ([memory](https://code.claude.com/docs/en/memory#agents-md)).
- Rules and `CLAUDE.md` are context, not enforcement ([memory](https://code.claude.com/docs/en/memory)). To have Claude Code ask before an action that leaves the machine, add `permissions.ask` rules to your own `~/.claude/settings.json` ([permissions](https://code.claude.com/docs/en/permissions)). An example, not installed: an MCP rule is `mcp__<server>__<tool>`, so the names depend on how each server is named on your machine (`/mcp` lists them; claude.ai connectors show as `mcp__claude_ai_<server>__<tool>`).

  ```json
  {
    "permissions": {
      "ask": [
        "mcp__slack__slack_send_message",
        "mcp__slack__slack_schedule_message",
        "mcp__gmail__send_email",
        "mcp__gmail__reply_to_email",
        "mcp__gmail__forward_email",
        "mcp__sendpulse__execute",
        "mcp__jira__create_issue",
        "Bash(rm *)"
      ]
    }
  }
  ```
- The Claude Code rule assumes the main session runs Opus, the subagents run on cheaper models unless told otherwise, and sessions start where you approve each edit. The script sets none of it, since `~/.claude/settings.json` is yours; an example, not installed, with my values:

  ```json
  {
    "model": "opus",
    "modelSettings": {
      "claude-opus-5-6": { "effortLevel": "medium" },
      "claude-opus-5-5": { "effortLevel": "medium" },
      "claude-fable-5-2": { "effortLevel": "medium" }
    },
    "env": { "CLAUDE_CODE_SUBAGENT_MODEL": "sonnet" },
    "permissions": { "defaultMode": "default" }
  }
  ```

  - [`model`](https://code.claude.com/docs/en/settings-reference#model): the model every new session starts with (an alias or a full id); `/model` switches mid-session, and `--model` or `ANTHROPIC_MODEL` override it for one session.
  - [`modelSettings`](https://code.claude.com/docs/en/settings-reference#modelsettings): the effort level per model, under the model's canonical name (`claude-opus-5-6`; the alias matches the entry of the model it points to). Both Opus entries because a level saved for Opus 5.5 does not carry over to 5.6, and since v2.1.354 `opus` means 5.6 only where it is on: on an Enterprise plan an admin turns it on, and until then the alias stays on 5.5 ([changelog](https://code.claude.com/docs/en/changelog)). Per model because in `~/.claude/settings.json` the top-level [`effortLevel`](https://code.claude.com/docs/en/settings-reference#effortlevel) is ignored for Opus 5.5, Sonnet 5.5, Haiku 5.5, Fable 5.2 and newer models. `/effort` writes this key for the model in use; `--effort` and `CLAUDE_CODE_EFFORT_LEVEL` override it.
  - [`CLAUDE_CODE_SUBAGENT_MODEL`](https://code.claude.com/docs/en/env-vars), in `env`: the model of a subagent that gets none another way. The five agents of this stack declare `model`, and the rule has the main session pass `model` to `general-purpose`, both of which win over this variable; it catches the rest (a built-in subagent, a call without `model`), so they do not run on the main session's Opus.
  - [`permissions.defaultMode`](https://code.claude.com/docs/en/settings-reference#permissions-defaultmode): `default` (manual) makes every session start asking before an edit or a command outside the allow rules. Without it, since v2.1.283 an interactive session starts in auto mode, where a classifier approves instead of you ([which mode a session starts in](https://code.claude.com/docs/en/permission-modes#which-mode-a-session-starts-in)). More on the modes in [the Claude Code guide](docs/claude-code.md#permission-modes).
- What the install leaves to you (the login, `remoteControlAtStartup`, the permission modes, a Remote Control server for sessions opened from the phone): [`docs/claude-code.md`](docs/claude-code.md).

### Claude Code permissions

[`bootstrap/claude-code/permissions.json`](bootstrap/claude-code/permissions.json) holds three lists for your `~/.claude/settings.json`: `allow` for read-only commands in their plain form (`git status`, `git log`, `git diff`, `cat`, `grep`, `rg`, `ls`...), plus `rtk gain` and `rtk --version`; `ask` for `git push`; and `deny` for the flags of those reads that write or run something. They are written for the RTK hook, which changes what a rule matches. Checked on Claude Code 2.1.353 and 2.1.354 with RTK 0.45.0, and again on 2.1.357 with RTK 1.4.0, the pinned version:

- **Claude Code matches the rewrite.** The hook (`rtk hook claude`) turns `git push` into `rtk git push` and hands back only the new command ([`updatedInput`](https://code.claude.com/docs/en/hooks#pretooluse-decision-control)); Claude Code checks its rules against that, not against what Claude wrote.
- **RTK matches the original.** Since 0.33.1 the hook reads the rules in Claude Code's settings and matches them against the command Claude wrote: a plain-form allow rule (`Bash(git status *)`) makes the hook answer `allow` along with the rewrite, so the rewritten read runs without a prompt; a deny rule makes it leave the command as it is, and Claude Code then denies it. A command with a redirection, a `$(...)`, or a chained command with no rule gets no `allow` from the hook (or is not rewritten), and Claude Code checks it on its own. That is why the reads are in the plain form, which is the form you would write anyway, and why the stack needs RTK 0.33.1 or later (the [pin](#pins-and-versions) is newer).
- **The reads reach outside the repo.** Without the RTK hook, `Bash(cat *)` is not enough for Claude Code to read a file outside the working directory: it still asks. With the hook, the `allow` it answers is enough, so `cat ~/.config/<app>/token` runs without a prompt (measured on 2.1.354 with RTK 0.45.0 and on 2.1.357 with 1.4.0, on a test file: `cat` refused without the hook, `cat` and `grep` run with it). If you keep secrets in files and do not want that, leave the file-reading rules (`cat`, `head`, `tail`, `grep`, `rg`, `diff`) out.
- **No `Bash(rtk *)`.** It allows everything RTK runs: `rtk git push`, and `rtk proxy <any command>` (`rtk bypass` since 1.0, both names work), which runs the command unfiltered ([rtk-ai/rtk#4649](https://github.com/rtk-ai/rtk/issues/4649)). In a test, a note hidden in a README was enough for the agent to push without a prompt. If your `settings.json` has it, replace it with these rules.
- **`ask` in both forms**: `Bash(git push)`, `Bash(git push *)`, `Bash(rtk git push)` and `Bash(rtk git push *)`. RTK does not act on an ask rule, so it rewrites the push, and the plain form no longer matches what Claude Code checks ([rtk-ai/rtk#4644](https://github.com/rtk-ai/rtk/issues/4644), open; tested on 0.45.0 and 1.4.0). Without the `rtk` form the ask rule does nothing, and the push gets whatever else applies: an allow rule such as `Bash(rtk *)`, or auto mode's classifier.
- **`ask` also with git options before `push`**: `Bash(git -* push)` and `Bash(git -* push *)`, plus their `rtk` forms. A rule matches the command from its first word, so `Bash(git push *)` misses `git -C <dir> push` and `git -c <key>=<value> push`: in auto mode, `git -C <dir> push` ran without a prompt (measured on 2.1.357). They also ask for the rare command with an option and the word push that is not a push (`git -C <dir> stash push`, or a commit message with that word in the middle). `rtk proxy git push` matches none of these rules: it gets what any command without a rule gets, a prompt in manual mode and the classifier in auto mode.
- **`deny` in both forms**: `--output` of `git diff`, `git log` and `git show` (git writes the file it names) and `--pre` of `grep` and `rg` (`rg --pre <command>` runs that command on every file it searches; `rtk grep` takes rg flags too, `rtk grep --help`). The plain form is the one RTK reads; the `rtk` form covers a deny that RTK misses (one in a settings file it does not read), when it rewrites the command and the plain form stops matching. Deny, not ask: an ask rule opens a prompt in auto mode too, and the agent has the Write tool for any file it really needs to write. A deny or ask rule wins over an allow rule ([rule evaluation](https://code.claude.com/docs/en/permissions#manage-permissions)).
- **Exact forms where a prefix would write**: `git branch`, `git branch --show-current`, `-a` and `-vv`, not `git branch *` (`git branch -D`); `git remote`, `git remote -v` and `git remote get-url *`, not `git remote *`, which also matches `git remote add` and `git remote set-url` (a changed remote that a later, approved `git push` would use); `rtk gain` and `rtk gain --history`, not `rtk gain *`, which matches `--reset`.
- **The built-in set.** Without RTK, Claude Code runs a [built-in set of read-only commands](https://code.claude.com/docs/en/permissions#read-only-commands) without a prompt, with its own checks for flags that write. A plain-form allow rule skips those checks, which is why the `deny` list comes with it: keep both if you copy one.
- **Opt-in**: settings are yours and an allow rule widens what runs without a question, so the install asks, shows the diff, and `--yes` alone leaves them out; `--claude-permissions` adds them without the question. Only the rules your file lacks are added, after the ones you have, each recorded in the manifest (`allow <settings.json>#allow:<rule>`, and the same with `ask` and `deny`), so `--uninstall` takes out only those.
- A newer RTK does not fix the ask rule: #4644 is still open, and on 1.4.0 the plain form alone still did not ask. Keep both forms after a bump ([Pins and versions](#pins-and-versions)).

### rm guard

Rules are context, not enforcement, and in auto mode a background classifier, not you, approves most shell commands ([permission modes](https://code.claude.com/docs/en/permission-modes)). The rm guard puts one deletion rule where a hook enforces it: [`rm-fora-do-temp.py`](bootstrap/claude-code/hooks/rm-fora-do-temp.py), a `PreToolUse` hook on `Bash`, answers `ask` to an `rm` outside Claude Code's temp folder and `deny` to one whose targets it cannot see, and the rule [`rm-temp.md`](bootstrap/claude-code/rules/rm-temp.md) tells the agent how to write an `rm` the hook can read. The hook never approves anything: an `rm` inside the folder goes through Claude Code's usual permission check.

- **The folder** is the one Claude Code itself uses for scratchpads: `$CLAUDE_CODE_TMPDIR/claude-<uid>/` when that variable is set, else `<os.tmpdir()>/claude-<uid>/` on Linux and WSL (`$TMPDIR`, else `/tmp`) and `/tmp/claude-<uid>/` on macOS ([`CLAUDE_CODE_TMPDIR`](https://code.claude.com/docs/en/env-vars)). Why that folder: it is per user, and Claude Code puts the scratchpads of the session and of each subagent there.
- **A clean Claude Code worktree** (`<repo>/.claude/worktrees/<name>`, nothing uncommitted, not locked) also passes: its commits stay on its branch, so only uncommitted work could be lost.
- **It reads the text of the command**, before it runs. It undoes the shell's quoting (`\rm`, `"rm"`), looks through wrappers and their options (`sudo -u root rm`, `timeout 5 rm`, `xargs -0 rm`), and reads the script of `bash -c`, `sh -c` and `eval` and a command in backticks as commands too. It follows symlinks to the path `rm` reaches. A glob right in the temp folder asks.
- **A target it cannot see is refused, not asked**: a command substitution, a loop variable, a variable from an earlier call, a variable whose value has whitespace (unquoted, the shell splits it into several targets), brace expansion, or a relative path after a `cd` in the same command. Claude reads the reason of a `deny` ([hooks](https://code.claude.com/docs/en/hooks)) and sends the command again with the path written out. Why not ask: the prompt would show `rm -rf "$D"`, which you cannot judge either. On one machine, 33 of the 117 questions of the guard's first four days were these, and all 117 were approved, which teaches a person to approve without reading.
- **Text that mentions `rm` is not an `rm`**: the body of a heredoc with a quoted delimiter (`<<'EOF'`) that `cat` writes to a file (or `tee` with `>/dev/null`), or that `python`, `git` or `gh` reads (67 of the same 117). Any other heredoc counts as commands, because a pipe, a group or a `$(...)` around it can hand it to a shell.
- **Not covered**: an `rm` that another program starts (`find -exec rm`, a script file, also one the same command writes and runs, a shell function or alias), a command word the hook cannot resolve (`$(echo rm) x`, a variable from an earlier call), and other ways to delete (`find -delete`, `git clean`, `unlink`). It is a guard against the common case, not a sandbox ([sandboxing](https://code.claude.com/docs/en/sandboxing) is).
- Needs `python3` 3.9 or later; Linux, macOS and WSL. Self-check: `python3 bootstrap/claude-code/hooks/rm-fora-do-temp.py --selftest` (also run by `./check.sh`).
- Claude Code only: Cursor and Kiro have hooks too, but the temp folder is Claude Code's.

### Away mode

An [optional piece](#optional-pieces): `./install.sh --only away-mode` adds it. For a session you leave running with nobody at the machine. A session stops at the first approval prompt and waits until someone answers, and auto mode does not prevent that: an `ask` rule prompts in auto mode too ([permission modes](https://code.claude.com/docs/en/permission-modes)).

Turn it on in the middle of the conversation with `/away-mode on`, and back with `/away-mode off`; `/away-mode status` shows the state and whether the session is in a git worktree. The switch is the file `~/.claude/away-mode`, so it holds for every session on the machine. While it exists, [`away_mode.py`](bootstrap/claude-code/hooks/away_mode.py):

- **refuses every approval prompt** (`PermissionRequest`), telling the agent to skip the step, carry on, and list it in its final report ([decision](https://code.claude.com/docs/en/hooks#permissionrequest-decision-control));
- **refuses `git push`** (`PreToolUse`), also after `git -C <dir>`, `sudo` or `&&`, even where an allow rule or auto mode would let it run: a push publishes the work before you have seen it.

Use it with auto mode (Shift+Tab): in manual mode every command outside your allow rules prompts, so every one becomes a refusal, `git commit` included. Work in a worktree, so the unpushed commits stay on their own branch for you to review. Only the person runs the skill: it has `disable-model-invocation: true` ([who invokes a skill](https://code.claude.com/docs/en/skills#control-who-invokes-a-skill)).

- **Cost**: none on an ordinary call. The hook starts only on an approval prompt and, through the [`if` filter](https://code.claude.com/docs/en/hooks#common-fields) (Claude Code 2.1.85 or later), on a command that has `git` and `push` in it.
- **Not covered**: it guards against a careless call, not a determined one. A push inside quotes (`sh -c 'git push'`), behind a variable, an alias or a script gets through. It does not protect `~/.claude` either: the agent can change it, or turn the switch off, whenever nothing prompts for that (in auto mode the classifier decides, [protected paths](https://code.claude.com/docs/en/permission-modes#protected-paths)). For a push that must never happen, protect the branch on the remote.
- **Without the piece**: Claude Code (2.1.319 or later) has a setting that refuses the prompts, [`permissions.denyInsteadOfPrompting`](https://code.claude.com/docs/en/settings-reference#permissions-denyinsteadofprompting). It is enough when you know at the start that you will leave; this piece exists because no command turns the setting on inside a conversation. With pushes refused too: `claude --worktree <name> --permission-mode auto --settings '{"permissions":{"denyInsteadOfPrompting":true,"deny":["Bash(git push)","Bash(git push *)","Bash(rtk git push)","Bash(rtk git push *)","Bash(git -C * push *)","Bash(rtk git -C * push *)"]}}'`.
- **Measured** on Claude Code 2.1.356, in auto mode, with `--permission-prompt-tool stdio` and an answer held for 6 seconds, as if nobody were there: the prompt of an `rm` waited with the switch off, was refused by the hook with it on, and waited again with it off, in one conversation; `git push`, `env FOO=1 git push`, `/usr/bin/git push` and `git -C "<dir with a space>" push` were refused, and `git commit -m "docs: say when to git push"` ran. The setting above did the same for the prompts and pushes, also with `--resume`. Not tested: the terminal screen, where the prompt may show for an instant.
- Needs `python3`. Self-check: `python3 bootstrap/claude-code/hooks/away_mode.py --selftest` (also run by `./check.sh`).

### Kiro

- The Kiro rule assumes the main session runs Claude Opus 5.5. The script does not set it: `/model` in a session, or `kiro-cli settings chat.defaultModel claude-opus-5.5` for new sessions (effort per model goes in `chat.modelDefaults` in `~/.kiro/settings/cli.json`).
- The agents pin paid-plan models ([models](https://kiro.dev/docs/models/)). An agent whose model the account lacks fails on its first prompt, with no fallback: change `model` in `~/.kiro/agents/<name>.md` to one that `/model` lists.
- Custom agents load neither steering nor skills by default ([steering](https://kiro.dev/docs/steering/), [skills](https://kiro.dev/docs/skills/)): the sub-agents work from the brief alone, as the rule says. Add `resources` to an agent if it needs them.
- MCP servers: add your own in `~/.kiro/settings/mcp.json` (`{"mcpServers": {}}` is a valid empty file; [MCP configuration](https://kiro.dev/docs/mcp/configuration/)). Remote servers take `url` with `headers` or `oauth` natively.
- Skills go to `~/.kiro/skills/`, Kiro's own folder ([skills](https://kiro.dev/docs/skills/)); the RTK hook rewrites commands with `updatedInput`, which needs 3.4.0 or later ([hook types](https://kiro.dev/docs/hooks/types/)).

## Pins and versions

| Piece | Version | Where it is set |
|---|---|---|
| Ponytail | Fixed: commit `2a1fe84` | `PONYTAIL_URL` in `install.sh` |
| copier | Fixed: `9.19.1`, the version the [prototype](docs/adr/0001-docs-tree-with-copier.md) validated, so every machine writes the same answers file and merges updates the same way; bump it in all three places at once | `COPIER_PIN` in `install.sh`, `_min_copier_version` in both `copier.yml` |
| skills CLI | Fixed: `skills@1.9.0`, so every machine runs the same installer | `SKILLS_CLI` in `install.sh` |
| Matt's skills | Fixed: commit `6634aff` of [mattpocock/skills](https://github.com/mattpocock/skills), so every install gets the same skill files and a change upstream reaches you only when the pin is bumped on purpose (`owner/repo@<commit>`, [source formats](https://github.com/vercel-labs/skills/blob/main/docs/commands.md)) | `MATT_SKILLS` in `install.sh`; `/update-stack` reports newer commits |
| RTK | Fixed: release `v1.4.0`, Apache-2.0 edition (`RTK_EDITION=oss`), installed by the RTK installer fetched at that tag's commit (`53db0fe`). Since 1.0 RTK's default download adds a compression engine under the Business Source License 1.1, for the output of the agent's own Read and MCP tools; the hook and the command filters, which are what this stack uses, are the same in both ([editions](https://github.com/rtk-ai/rtk/blob/v1.4.0/docs/guide/resources/editions.md)). The installer reads `RTK_VERSION` instead of asking GitHub for the latest release, and refuses a binary whose SHA-256 differs from the release's `checksums.txt`, so every machine gets the same binary and a change upstream reaches you only when the pin moves. To bump: read RTK's [changelog](https://github.com/rtk-ai/rtk/releases) for the new version (hook format, flags of `rtk hook`), take the tag's commit (`git ls-remote https://github.com/rtk-ai/rtk refs/tags/vX.Y.Z`, plus `^{}` when the tag is annotated), change both values together and release ai-stack. A bump does not fix the `ask` rule for `git push`: keep it in both forms ([rtk-ai/rtk#4644](https://github.com/rtk-ai/rtk/issues/4644), still open on 1.4.0; [Claude Code permissions](#claude-code-permissions)) | `RTK_PIN` and `RTK_URL` in `install.sh`; `/update-stack` reports a newer release |
| Cursor CLI, Claude Code, Kiro CLI | Latest from each official installer; they update themselves | third-party project |
| This repo's files | The checkout you run | `git pull` |

`/update-stack` reports newer Ponytail and Matt's skills commits and `skills` and RTK versions, and proposes the bump.

The install leaves an RTK that is already on the machine as it is, whatever its version. To move it to the pin, in this repo's folder:

```bash
(eval "$(grep -E '^RTK_(PIN|URL)=' install.sh)"; curl -fsSL "$RTK_URL" | RTK_VERSION=$RTK_PIN RTK_EDITION=oss sh)
```

It installs into `~/.local/bin`. Then check `command -v rtk` and `rtk --version`: if they still show the old one, another copy (Homebrew, cargo, a system package) comes first on the `PATH`; upgrade or remove it with the tool that installed it.

## Docs repos

This repo is the root of a tree of documentation repos ([terms](GLOSSARY.md#docs-repos), [decision](docs/adr/0001-docs-tree-with-copier.md)). [`templates/docs-repo/`](templates/docs-repo/) is the docs template (glossary, ADRs, patterns, runbooks and the agent instructions, in pt-BR), and the root [`copier.yml`](copier.yml) makes it a [copier](https://copier.readthedocs.io) template that asks the kind of repo, its name, purpose, Document language and the optional pieces to leave out, and, for a Docs repo, its short facts (team, owner, issue tracker and its default project and card type, where the Publicação goes, shell), rendered into the inherited files so they stay equal to the parent repo's and take its updates without a merge:

- **Template repo** (`kind: template`): only the template, the parent repo of other repos (one per organization, say). It may add an Org layer, and has its own `copier.yml`.

  Its Org layer is declared in `bootstrap/org-layer.txt`, one piece per line, `required <path>` or `optional <path>` (the path under `bootstrap/`, such as `shared/skills/aws-login` or `shared/rules/horarios.md`; [decision](docs/adr/0002-org-layer-file.md)). Plain text, not `.md` or YAML: `install.sh` reads it line by line in bash, which has no YAML parser, and a `.md` under `bootstrap/` would be indexed by `indices.py` as a Bootstrap Documento and checked like one. The two kinds exist because some pieces every team must have and others a team may not want: required means the team cannot leave it out; optional means the team chooses when its repo is born. An optional piece therefore gets a `drop` choice and an `_exclude` line in the Template repo's `copier.yml`, so a team leaves it out at birth and the answer keeps it out on every update; a required one gets neither. A required path that is also an `_exclude` line of the inherited `copier.yml` (one of the `drop` `personal-rules` lines, say) would still be removed at birth: the Template repo then Overrides its `copier.yml` to remove that choice and line, and `obrigatorias.py`, run by `/release-template`, fails until it does. An Org layer rule lives in `bootstrap/shared/rules/` (`<name>.md`), the one place `install.sh` copies rules from to every tool. A repo whose own pieces are still in `bootstrap/cursor/`, where older versions kept the shared ones, stops the install before any change, with the `git mv` of each. `install.sh` reads the file: it logs the pieces, warns when a required one is missing, and installs a rule listed there by default, without the personal rules question, even when the rule has the name of one of mine. Why a file and not an edit of `install.sh`: `install.sh` is an Inherited file, and an organization's Override of it would conflict on most Template updates. An organization with rules of the same name as my personal ones (its own `pt-br`, say) is born with `drop` `personal-rules`, so its rules are its own files and my changes never merge into them; with none of my personal rules left and its own listed, its repos ask no personal rules question.
- **Docs repo** (`kind: docs`): a team's, project's or person's documents.

Each generated repo has a `LINEAGE.md` (its parent repo, kind, Document language, and the `Never promote` list), the copier answers file as the source of truth, this stack under `bootstrap/`, and `install.sh` at its root: `bash install.sh` there installs the stack plus the Org and Team layers (the copy is not executable). Its `.githooks/pre-commit` runs `bootstrap/scripts/conferir.py` on every commit (index and links, the scripts' and skills' tests, hook selftests, in a Template repo the release checks, the Org layer's required pieces): one command, deterministic and offline, which a team's CI can call too. No CI file comes with the template, since the git host differs from team to team.

| To | How |
|---|---|
| Create | `/new-docs-repo` in an agent session (Child repo of a template, or Sibling of a repo). By hand: `copier copy --trust https://github.com/brunoAge/ai-stack.git <folder>` (it asks each question; `--defaults` with `-d key=value` answers them up front), then `git init` and the first commit as the pure copy, named after the `_commit` in the answers file. The first commit is the pure copy because it is the base of every later 3-way merge: the team's edits are what changed since the parent repo's own bytes. `--trust` because the template runs its `_tasks` and `_migrations` code on your machine ([unsafe features](https://copier.readthedocs.io/en/stable/configuring/#unsafe)): give it only to ai-stack and Template repos born from it. The parent repo needs a release tag (`vX.Y.Z`): copier copies from the latest tag and updates move tag to tag, so without one there is no stable base for the 3-way merge. ai-stack's first tag, `v1.0.0`, comes from `/release-template`. Without a tag copier still copies, from whatever the default branch holds, and records a bare commit; once the parent repo tags an older commit, `copier update` refuses to go there ("Downgrades are not supported") until a newer tag exists. So `/new-docs-repo` refuses an untagged parent repo. |
| Update | `/update-docs-repo` in the repo (a Claude Code session opened in it says when the parent repo has a newer tag, its main is behind origin, or the stack on the machine is behind it: `.claude/settings.json` runs `bootstrap/scripts/aviso_sessao.py`): clean tree; check the new tag is on the parent repo's main and has not moved (`bootstrap/scripts/tag_na_main.py`: `fetch --force --tags`, the remote's tag commit, `merge-base --is-ancestor`), since a tag elsewhere would run unreviewed code under `--trust`, and update by the commit it prints; read the parent repo's `git diff <current tag>..<new tag>` first, with care for `copier.yml` (`_tasks`, `_migrations`) and the scripts, since `--trust` runs that code on your machine; then `copier update --trust --vcs-ref <new tag>`, always a tag and never `HEAD`, because a tag is a released version and the base of the next 3-way merge; conflicts (`<<<<<<<`, `*.rej`) resolved with the owner, except one inside a generated index, which is not merged by hand; `indices.py` regenerates the indices after the merge and `--check` exits 0; commit after the ok, with `Diff do Parent revisado: vA..vB` in its body. The same at every level of the tree (the template's `bootstrap/README.md`, Atualizar do Parent repo). `status` lists each file as inherited, Override or team |
| Promote | A pull request in the parent repo, made generic and checked first with `nao_sobe.py --lineage <repo>/LINEAGE.md main..HEAD`, run in the parent repo's clone: `python3 bootstrap/scripts/nao_sobe.py` in a Template repo, `python3 templates/docs-repo/bootstrap/scripts/nao_sobe.py` in ai-stack. Into ai-stack it is still a pull request here, but its content is the generic idea rewritten by the owner, not a copied diff: ai-stack is public, and what fits one team rarely fits everyone |
| Release | `/release-template` in a Template repo or here: tests, the rename check (`sem_migracao.py`: a renamed or removed file needs a `_migrations` entry), in a Template repo the Org layer check (`obrigatorias.py`: no `required` piece in `_exclude`), [`CHANGELOG.md`](CHANGELOG.md), then the `vX.Y.Z` tag |

Release pace: after v2.0.1, no new version of ai-stack is released until the tree has a second Docs repo or someone reports a test on Windows with WSL; changes pile up on `main`. Why: each release costs every repo below a Template update with its merge, and with one Docs repo and no WSL report a new release only reshapes what nothing has tested yet. Native Windows, without WSL, is in [Windows (PowerShell)](#windows-powershell).

Checks of the template: `python3 -m unittest discover -s templates/docs-repo/bootstrap/scripts`. Later work: [`TODO.md`](TODO.md).

## Windows (PowerShell)

The full setup, from the prerequisites to the known problems: [`docs/windows.md`](docs/windows.md).

`install.sh` and `check.sh` need bash. On native Windows, without WSL, Cursor goes in from PowerShell, with `install.ps1`, and the stack's files for Claude Code from Git Bash, with `install.sh`. `install.ps1` configures Cursor only. It does not install Claude Code, Kiro, or a CLI, and it has no uninstall. It keeps an existing `rtk` and does not apply `RTK_PIN` from `install.sh`. The header of [`install.ps1`](install.ps1) has the rest.

```powershell
powershell -ExecutionPolicy Bypass -File .\install.ps1 -Yes -Tools cursor
powershell -ExecutionPolicy Bypass -File .\check.ps1
```

The programs themselves (Claude Code, Kiro and copier) are installed by hand:

1. **Claude Code** (optional): `irm https://claude.ai/install.ps1 | iex`, then `claude --version` ([setup](https://code.claude.com/docs/en/setup)). Git for Windows gives it Git Bash for its Bash tool; without it, it uses PowerShell. Tested on Windows 11; the `PATH` fix it may need, and the stack's files for it, through `install.sh` in Git Bash: [`docs/windows.md`](docs/windows.md#4-claude-code).
2. **Kiro CLI** (optional): the official docs list Windows 11 (PowerShell) as supported ([installation](https://kiro.dev/docs/getting-started/installation/), [CLI 2.0](https://kiro.dev/changelog/cli/2-0/)); take the PowerShell command from the installation page. Windows: not reported yet.
3. **copier** (for docs repos): [uv](https://docs.astral.sh/uv/getting-started/installation/) (`powershell -ExecutionPolicy ByPass -c "irm https://astral.sh/uv/install.ps1 | iex"`), then `uv tool install copier==9.19.1`. copier clones ai-stack, whose template links the stack folders with symlinks: turn on Windows Developer Mode and run `git config --global core.symlinks true` first, or create the repo in WSL, cloned inside the Linux file system (`~/git/...`), not under `/mnt/c` (slower, and the scripts lose their executable bit; `.gitattributes` keeps LF there whatever `core.autocrlf` says). Then `/new-docs-repo` as on Linux. Windows: not reported yet.

Cursor CLI, if it is missing: `irm 'https://cursor.com/install?win32=true' | iex`, then `agent --version` ([installation](https://cursor.com/docs/cli/installation)).

## Credits and licenses

This repo's own files are under the [MIT License](LICENSE). The pieces below belong to their authors; none is redistributed here except where noted, each is downloaded from upstream at install time. Their licenses and terms are on the linked pages.

| Piece | Author | How it gets here |
|---|---|---|
| [Ponytail](https://github.com/DietrichGebert/ponytail) | Dietrich Gebert | `ponytail.mdc` fetched at a pinned commit |
| [RTK](https://github.com/rtk-ai/rtk) | rtk-ai | Official installer. `install.ps1` does not download it. [`bootstrap/claude-code/RTK.md`](bootstrap/claude-code/RTK.md) is based on the file `rtk init -g` writes |
| [Matt Pocock's skills](https://github.com/mattpocock/skills) | Matt Pocock | The skills CLI downloads them. `install.ps1` clones the pinned commit with Git instead |
| [Troglodita](https://github.com/leninejunior/troglodita), the pt-BR take on [caveman](https://github.com/JuliusBrussee/caveman) (Julius Brussee) | Lenine Júnior | Redistributed, changed, as [`bootstrap/shared/skills/troglodita/`](bootstrap/shared/skills/troglodita/SKILL.md) under its MIT license ([`LICENSE`](bootstrap/shared/skills/troglodita/LICENSE)) |
| [search-first](https://github.com/shimo4228/search-first) | shimo4228 | Nothing is downloaded: "Before creating something new", in `workflow-preferences`, takes from it the default of using what exists and having to justify building |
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

## Leak guard

This repo is public, and its content often starts in private repos (a [Promotion](GLOSSARY.md#docs-repos) is rewritten here by the owner). Rewriting by hand misses things, so two checks scan the whole tree of every new commit, not only the latest diff or the tip: a leak already in the tree is still public, and a name that one commit adds and the next removes stays in the history.

Threat model: the guard catches the carelessness of whoever commits (a name left in a rewritten Promotion), not bad faith; someone with write access who wants a name out can always get it out. So a new finding that only bad faith could exploit becomes a note in this section, not code, and the guard stays frozen as it is: every layer added against bad faith was one more thing for a team of three to keep working.

- **Before a push**, the versioned hook [`.githooks/pre-push`](.githooks/pre-push). Git does not run hooks from the repo by itself (a clone must never run code without asking), so turn it on once per clone: `git config core.hooksPath .githooks` (`./install.sh` does it for the repo it lives in, whatever folder it runs from and whichever repo the machine follows, unless `core.hooksPath` already points elsewhere, which it leaves with a warning). It scans each commit of `git rev-list <remote sha>..<local sha>` (a new ref, or a remote sha this clone does not have: the commits on no remote-tracking branch of that remote yet and not in `v1.3.2`, public already; a commit already on another remote, such as a private one, is scanned too, and the remote-tracking branches exclude nothing when the remote has a `pushurl` other than its `url` or the push goes to a URL), plus the local and remote ref names, with `GIT_NO_REPLACE_OBJECTS=1` so a `git replace` cannot show it another object, and refuses the push when the scan finds something. `git push --no-verify` skips it, and CI still catches it.
- **On every branch push and pull request**, the workflow [`.github/workflows/nao-sobe.yml`](.github/workflows/nao-sobe.yml), for pushes made without the hook (another clone, the web editor, `--no-verify`), with the format patterns only (below). It clones the whole history (`fetch-depth: 0`) and scans `before..sha` of a push, falling back to every commit after `v1.3.2` (the last release before the guard took e-mail and the whole `Never promote` lists; its history was already public and keeps matches of those stricter rules) for a new branch or a force push, and `base..head` of a pull request. Outside `main`, that fallback also leaves out what `main` already has: it was scanned when it got there, and a match in one of its commits would fail every new branch. A tag push is scanned like a new branch, plus the object of an annotated tag (with `fetch-depth: 0`, `actions/checkout` fetches `+refs/tags/*:refs/tags/*`, so the tag keeps its object), and the ref name (`GITHUB_REF`, and the source branch of a pull request) is scanned too. `actions/checkout` is pinned by commit, since a tag can be moved. A pull request from a branch of this repo runs its own copy of the workflow and the scanner, so it could weaken them: acceptable because the repo has one owner, the only one with write access.

Both run `templates/docs-repo/bootstrap/scripts/nao_sobe.py --arvore` (Python 3.8 or later, the standard library only; 3.8 is Ubuntu 20.04's) over each commit's files and over the commit object itself (author, committer, message, and a signed tag that a merge embeds in it), plus the object of an annotated tag (name, tagger, message), with two layers of patterns:

- **Format patterns**, versioned in the script (`FORMATOS`), since a format reveals nothing: Slack IDs (with at least one digit, so words in capitals pass), Jira keys, 12-digit AWS account numbers, hosts ending in `.local` or `.internal`, e-mail addresses, private IPv4 ([RFC 1918](https://www.rfc-editor.org/rfc/rfc1918)), AWS access key and unique IDs (`AKIA`, `ASIA`, `AIDA`, `AROA`... [prefixes](https://docs.aws.amazon.com/IAM/latest/UserGuide/reference_identifiers.html#identifiers-unique-ids)), tokens by their issuer's prefix and length, also right after `_` or a URL escape such as `%3D` (GitHub `ghp_`/`gho_`/`ghu_`/`ghs_`/`ghr_`/`github_pat_`; Slack `xoxb-`/`xoxp-`/`xoxe-`/`xapp-`; Atlassian API tokens `ATATT` and Bitbucket app passwords `ATBB`, not the `ATCTT` of Bitbucket access tokens, which Atlassian does not document; GitLab `glpat-`; Google `AIza`; Anthropic `sk-ant-`; OpenAI `sk-proj-`/`sk-svcacct-`/`sk-admin-` and the old key with its `T3BlbkFJ` marker, not a bare old `sk-`, too broad; AWS secret keys have no prefix and are not covered), and private key headers (PEM and PGP). A key or token of only `X` after its prefix is a placeholder and passes. A private repo that runs the same scan, where a format is legitimate content of whole files (a directory of people with their Slack IDs), passes `--excecoes <file>`: a versioned file with one path glob per line, followed by the names of the patterns it exempts (at least one; a line without one, or a glob that matches every file such as `*` or `**`, exits 2, since it would switch the scan off without a word), so a new exception shows in the pull request's diff. This repo has none.
- **Named patterns** (the company, people, hosts), kept out of the repo because each pattern is itself the name that must not leak: Python regexes. The hook reads them from the private repos whose content is promoted here, so a new name in their lists reaches the guard on the next push with no list to rebuild by hand: `~/.config/ai-stack/nao-sobe-lineages.txt` holds one `LINEAGE.md` path per line (`#` starts a comment line, `~/` is the home folder), every item of each `Never promote` list counts (`nao_sobe.py --lineage`, repeated), and `~/.config/ai-stack/nao-sobe-extra.txt`, if present, adds names that are in no `LINEAGE.md` (one regex per line). Without the paths file the hook falls back to `~/.config/ai-stack/nao-sobe.txt` (one regex per line), the format before v1.4.0. The hook fails closed, since a scan without the names would let them through: a `LINEAGE.md` in the paths file that is missing, unreadable or has an empty list, or no config at all, refuses the push, unless `NAO_SOBE_SO_FORMATO=1` asks for the format layer only (a machine that never holds the names). The names never leave the owner's machine: CI runs the format layer only, with no secret. Until v2.0.1 the hook also copied the list into a repo secret for CI (`gh secret set`, with a list of allowed repos and a hash file); it was dropped because it guarded only a push made without the hook, a case of bad faith or of a second machine, and cost a GitHub token, a URL parser and three more files to keep right.

A finding that is exactly a known example (`PROJ-123`, AWS's example account `123456789012` and example keys (`AKIAIOSFODNN7EXAMPLE`), the example networks of the template, technical names such as `SHA-256` or `CVE-2024-1234`, the `noreply@anthropic.com` commit trailer, addresses at the domains reserved for examples by [RFC 2606](https://www.rfc-editor.org/rfc/rfc2606) such as `example.com` or `.invalid`, Claude Code's `@file.md` imports, and the SSH user `git@` of GitHub, GitLab and Bitbucket) passes (`PERMITIDOS` in the script). Any other line that must keep a format match ends with the marker `nao-sobe: ok`, visible in the diff on purpose, so a reviewer sees the exception. The marker frees only a match that is exactly what a format pattern finds (also when a `Never promote` item, such as its e-mail regex, finds the same text), not a name inside it (the domain of an e-mail, a host), and not on a path: a name waved through by a line of this repo would pass in CI too, so a named match is reworded instead. Text and named patterns are compared after Unicode NFKC normalization and with zero-width characters removed, so a name written with a decomposed accent, full-width letters or a zero-width space is still caught. Named patterns keep the case they are written in: made case-insensitive, they gave 13 more matches on this repo's history (surnames that are also common words). The name of the copyright holder in the root `LICENSE` of `v1.3.2` passes wherever it appears whole (as in the author of the owner's commits), since the `LICENSE` already publishes it (`--licenca v1.3.2`: a fixed, public rev, not the commit scanned, which could write into `LICENSE` the very name it wants through); GitHub's commit address `<id>+<login>@users.noreply.github.com` passes too, being made to be public, and so does `noreply@github.com`, the committer GitHub writes on a merge or an edit made on its site. The output names the commit, the file, the line and the pattern (for a named pattern, only its line in the patterns file), never the matched content, so the scan does not leak what it guards in a CI log. File paths are scanned too, as line 0, and a match there prints the path: the path is already in the repo, and the rule is about content and named patterns.

Not covered:

- Compressed files (PNG, PDF, xlsx...): every blob is read as text from the git object (a `binary` or `-diff` attribute, a NUL byte, read both dropped and as a space, Latin-1 or cp1252, UTF-16 and a symlink's target do not take a file out), but compressed content shows no text to match. Keep such files out of the repo, or open and review each one by hand before it goes in.
- History that reaches GitHub without the hook or the workflow seeing it: a commit pushed before the guard existed, or history rewritten and pushed from elsewhere while the workflow was off. A force push is scanned in full (outside `main`, less what `main` has), but what was public before it stays in GitHub's caches and in forks.
- A push to `main` whose workflow did not run (`[skip ci]`, a cancelled run): later branches and tags leave out what `main` has, so nothing scans those commits again. A red or missing run on `main` is the only notice.
- Named patterns on a push without the hook (`--no-verify`, the web editor, a clone without `core.hooksPath`): CI sees formats only.
- Pull request text (title, description, comments) and anything else written on GitHub: the files, the commit and annotated tag objects and the pushed ref names are scanned, not what GitHub keeps outside git.

## Working on this repo

A `.claude/` folder at the root, if you have one, is Claude Code's project config for working on this repo, not part of the stack; the whole folder (`settings.local.json` holds one machine's paths and permissions) is git-ignored.
