# Each machine chooses its tools, and a tool is one block in install.sh

## Context

The stack configures three tools (Cursor CLI, Claude Code, Kiro CLI), and more will come. Until now a run configured Cursor and Claude Code always, and Kiro whenever `kiro-cli` was on the `PATH`. Someone who uses one tool got the files, hooks and CLI installer offers of the others; someone who uses the stack for Claude Code and keeps a Kiro of their own got steering, agents, a hook and permissions written into it.

The shared skills made it worse without any file in a tool's folder: they lived in `~/.agents/skills/`, which Cursor reads ([skills](https://cursor.com/docs/context/skills)) and Kiro CLI reads from 3.7.1 on ([skills](https://kiro.dev/docs/skills/)), whether the stack configured that tool or not. Adding a tool meant editing many steps of `install.sh` (install, uninstall, adoption, repo switch, JSON check, help).

## Decision

- **The choice is the machine's.** A repo of the tree carries every tool's folder; the person says which tools this machine uses, at the question of the first install or with `--tools`. The manifest remembers it in one line, `tools <names>`, and every later run (`--yes`, `/update-stack`) keeps to it.
- **Explicit, never guessed.** A CLI on the `PATH` is a hint in the question, not a choice. No terminal, no `--tools` and nothing remembered: the run stops before any write. A machine installed by an older version does not answer again: the tools its manifest has files of count as chosen.
- **A tool not chosen is not touched**: no file, hook, permission, steering, CLI installer or question. One log line names the tools left alone, which is also how a tool that reaches the repo later is announced.
- **Skills go to each chosen tool's own folder** (`~/.cursor/skills/`, `~/.claude/skills/`, `~/.kiro/skills/`), a copy each, and nothing new to `~/.agents/skills/`. Matt Pocock's skills go the same way for the three tools: the skills CLI fetches them once into a temporary `HOME` (`-g -a claude-code --copy`), and the install copies each skill from there into the folders, never over one that exists.
- **A folder of a chosen tool that is a symlink into another tool's folder, or into `~/.agents`, is not written through**: the files would configure the other tool. A link to a folder that does not exist is skipped too. A link to anywhere else is the person's layout and is followed, and another home that is itself a link to the chosen tool's real home is no obstacle.
- **The install does not migrate the old copies.** What an older version left in `~/.agents/skills/`, and the links to it in `~/.claude/skills/`, stay exactly as they are: the machine works as before, a tool that reads that folder gets no second copy, and one warning says the copies are no longer updated and names the two commands that move them (`./install.sh --uninstall --only skills`, then `./install.sh`). The uninstall already knew how to take those files and links one by one and keep a changed file; the install adds no second way.
- **A tool is a name in `TOOLS` and a block of functions** (`<name>_tool`, `_rule`, `_files`, and optionally `_settings`, `_models`, `_render`). The shared steps loop over the chosen tools and call what each has, so no step names a tool (README, Add a tool).
- Dropping a tool is `--uninstall --only <tool>`: what the manifest lists for it goes, and it leaves the `tools` line.

## Consequences

- An upgrade changes nothing in `~/.agents/skills/`: the person moves the old skills with two commands, when they choose. Until then those copies are frozen at the old version, and a tool that reads the folder, chosen or not, still loads them.
- A skill folder of the person's in `~/.agents/skills/` with the name of one of the stack's keeps the tools that read that folder from getting the stack's copy; one line says so.
- A skill that names its own script by the fixed path `~/.agents/skills/<name>/...` breaks with the move, and so does a permission rule a person wrote with that path. A repo born from this one has to make such paths relative to the skill's folder before it takes this version (README, What each tool gets).
- More bytes on disk: one copy of each skill per chosen tool. The install keeps them equal; a copy the person edits is theirs, as with any file.
- No lock file of the skills CLI knows Matt's copies (it stays in the temporary `HOME`), so `/update-stack` updates them from a clone at the pinned commit, and the uninstall leaves them, as it leaves the CLIs: only a new fetch could tell a copy the person changed.
- Cursor reads Claude Code's folders by itself, and that is a limit the stack cannot remove. So a Cursor that was not chosen may run the stack's RTK, rm guard and away mode hooks and see its skills and subagents, and a machine with both chosen has each skill in two folders Cursor reads. What Cursor's docs say (served from docs.grok.com, read on 2026-12-22):
  - The IDE runs the hooks of `~/.claude/settings.json`; `PreToolUse` is mapped and `PermissionRequest` is not. The setting "Include Third-Party Plugins, Skills, and Other Configs" turns them off and is on by default ([third-party hooks](https://docs.grok.com/build/agents-window/reference/third-party-hooks)).
  - It loads `~/.claude/skills/` ([skills](https://docs.grok.com/build/agents-window/skills)) and `~/.claude/agents/` ([subagents](https://docs.grok.com/build/agents-window/subagents)). No page says whether that setting covers them, nor which of two skills of the same name wins.
  - The CLI does not read subagents from the home folder, and has no way to turn the import off, as Cursor staff said on 2026-07-29 ([forum](https://forum.cursor.com/t/no-way-to-opt-out-of-third-party-claude-code-codex-config-loading-the-flag-is-hardcoded/166558)).
- A machine where Kiro was configured only because `kiro-cli` was on the `PATH` keeps it as chosen until the person drops it. The manifest cannot tell that case from a choice.
- `--tools` only adds. `--kiro` stays as `--tools kiro`; `--only <tool>` on a machine that had not chosen that tool now chooses it.
- The repos born from this one still list the tool folders in three places (the symlinks under `bootstrap/`, `indices.py`, `aviso_sessao.py`) and offer only Kiro in copier's `drop`. The shared rules and skills live in `cursor/`, and Kiro's `rtk.md` comes from `claude-code/`, so a repo cannot leave those two folders out yet.

## Alternatives rejected

- **Move the old copies during the install**: tried, and dropped. A run would have to prove, before removing anything, that every tool of the machine gets its own copy in that same run (a skills folder that is a link, a tool this repo has no folder for, a run with `--only`, a checkout without history to tell an old copy from a change). Each case needed its own state, for a handful of machines that take this step once. Two commands the person runs are less code and cannot take a skill away unasked.
- **Choice per repo** (copier's `drop`): one team repo serves people with different tools, and a folder absent from the repo does not undo what is already in a HOME.
- **Detect by the CLI on the `PATH` or by the config folder**: it is what wrote into a Kiro the person keeps for themselves. Having a tool is not asking the stack to configure it.
- **The skills CLI installing Matt's skills per tool** (`-a <tool> --copy`): for Cursor it only writes to `~/.agents/skills/`, so Cursor users would get none, or every tool that reads that folder would get them. One fetch and three plain copies is also less code than a name per tool in that CLI.
- **Keep `~/.agents/skills/` and link from each tool**: every tool that reads the folder loads the skills, chosen or not; a link per tool does not take them away from the others.
- **A file per tool, sourced by `install.sh`** (`tools/<name>.sh`): `install.sh` runs as one file, also piped and copied alone into a child repo's root, and the tree would have one more inherited path to merge. A block in the same file is the same single place.
- **A separate file for the choice** (`~/.config/...`): the manifest already says what the stack did to this machine, and the uninstall already reads it.
