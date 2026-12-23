# AI stack

A personal AI coding stack (the repo owner's): the repo defines it, and each computer holds an installed copy. The [README](README.md) links here for the terms below.

## Language

**Repo**:
The definition of the stack.
_Avoid_: machine, the other PC, docs repo

**Machine**:
One computer's installed copy of the stack.
_Avoid_: repo, stack

**Stack**:
The set of pieces the repo says a machine has.
_Avoid_: user rules, and skills the repo does not define

**Tool**:
An agent the stack can configure: Cursor CLI, Claude Code or Kiro CLI. Each is optional and has its own folder in `bootstrap/` (`cursor/`, `claude-code/`, `kiro/`) and its own block in `install.sh`.
_Avoid_: IDE, client

**Chosen tool**:
A tool the person said this machine uses, at the first install's question or with `--tools`. The manifest remembers it in its `tools` line, and the stack configures only chosen tools; a CLI on the `PATH` does not choose one.
_Avoid_: detected tool, default tool

**Shared rule**:
A rule in `bootstrap/shared/rules/` that every tool gets from the same file: Cursor renamed to `.mdc`, Claude Code as it is, Kiro as a steering file with `inclusion: always` instead of the Cursor frontmatter.
_Avoid_: Cursor rule, when the rule is shared

**Cursor-only rule**:
A rule in `bootstrap/cursor/rules/` that only Cursor loads: `workflow-preferences` (Claude Code and Kiro have their own) and `model-budget` (the `CURSOR_ONLY` list in `install.sh`).

**Workflow preferences**:
The always-on rule, one per tool, that assigns a model to the main session and to each role and sets the Git conventions. The Cursor one also caps third-party calls at one per task; the owner's budget switch on top of it is the personal rule `model-budget`.
_Avoid_: model-slots, model rule

**Role**:
A named kind of subagent whose model comes from the workflow preferences. In Claude Code and Kiro each role is also a declared agent file; in Cursor it exists only in the rule.
_Avoid_: slot

**Personal rule**:
A rule that encodes the owner's habits rather than a general practice: `abbreviaturas` (written in Portuguese), `pt-br`, `horarios`, `shell-zsh`, `sudo-pkexec`, `model-budget` (Cursor only) (the `PERSONAL_RULES` list in `install.sh`). In `bootstrap/shared/rules/`, but for `model-budget`. Installed only with `--personal-rules` or a yes to the install's question.
_Avoid_: optional rule

**Core rule**:
A rule installed for everyone: `workflow-preferences`, `ponytail`, and the RTK instructions (`RTK.md`, Kiro's `rtk.md`).

**Rule**:
Always-on text a tool adds to every session: Cursor `.mdc` files in `~/.cursor/rules/`, Claude Code `.md` files in `~/.claude/rules/`. Kiro calls the same thing a steering file.

**Steering file**:
Kiro's rule: a `.md` file in `~/.kiro/steering/` whose frontmatter `inclusion: always` makes it load in every session.

**Skill**:
An on-demand procedure in a folder with a `SKILL.md`, loaded only when invoked (`/name`) or when its description matches the task. The install copies it into the skills folder of each chosen tool (`~/.cursor/skills/`, `~/.claude/skills/`, `~/.kiro/skills/`), never into `~/.agents/skills/`, which several tools read.
_Avoid_: rule, for something that loads only on demand

**Frontmatter**:
The `---` block at the top of a rule or skill. Cursor reads `description`, `globs` and `alwaysApply`; Claude Code reads only `paths`, which the shared rules do not set, so they always load there; for Kiro the install swaps it for `inclusion: always`.

**Subagent**:
A separate agent run, with its own context window and model, that the main session starts for one task and that reports back only its conclusion. Kiro calls it a sub-agent or custom agent.

**Hook**:
A command a tool runs on an event. The stack adds one `PreToolUse` (`preToolUse` in Cursor) hook that passes each shell command through RTK.

**Away mode**:
A Claude Code session left running with nobody to answer its prompts. While the marker `~/.claude/away-mode` exists, the hook `away_mode.py` denies every approval prompt and every `git push`; the person turns it on and off with `/away-mode`, and the session pairs it with auto mode.
_Avoid_: night mode; auto mode, which is the Claude Code mode it runs on top of

**RTK**:
Rust Token Killer ([rtk-ai/rtk](https://github.com/rtk-ai/rtk)): a CLI proxy that rewrites shell commands to `rtk <command>`, whose output is shorter, so the agent spends fewer tokens.
_Avoid_: Rust Type Kit, an unrelated crate with the same binary name

**Ponytail**:
The upstream "lazy senior dev" rule ([DietrichGebert/ponytail](https://github.com/DietrichGebert/ponytail)): solve the task with the smallest complete change. Fetched at install time, not copied into the repo.

**Pin**:
A fixed version of an upstream piece written in `install.sh`, so every machine gets the same bytes: Ponytail and Matt Pocock's skills at a commit, the skills CLI at `skills@<version>`, RTK at a release (its installer at that tag's commit). `/update-stack` reports newer versions; bumping a pin is a repo change.

**Model slug**:
The id a tool uses to pick a model (`opus`, `claude-sonnet-5.5`, `grok-4.7`). The ones in the workflow preferences and agent files are the owner's choice and plan; change them to the ones your account lists.

**Part**:
What `install.sh --only` selects: a tool (`cursor`, `claude`, `kiro`) or a piece (`cli`, `rtk`, `skills`, `rules`).

**Manifest**:
`~/.agents/.ai-stack-manifest` (under `AGENTS_HOME`): one line per change the install made (`file`, `hook`, `line` or `link`, then the path), plus which repo each file came from (`from`) and the commit of the last install (`at`). The uninstall undoes only the changes, so what was there before the install stays. It is never removed: empty after a full uninstall, still listing the rest after `--only`. Without one, `--uninstall` changes nothing and `--legacy-uninstall` goes by content alone.

**Adoption**:
What the first install without a manifest offers, once: to add to the manifest the stack files and skill links already on disk and identical to the repo (or to an older committed version of it), left by an older version, so the uninstall can remove them. No terminal answers no; `--yes` adopts. `CLAUDE.md`, the RTK files and the hook entries are never adopted (`rtk init -g` writes those too).

**Backup (`.bak`)**:
The version of a file before the install first overwrote it, kept next to it as `<file>.bak`; a later overwrite keeps it, so it stays the user's original, and its question warns that the current version will not be kept. An older copy the stack itself wrote (listed in the manifest, and a version in the repo's git history) gets no `.bak`. No tool loads it. The uninstall moves it back, or removes it when it is an older copy of the stack.

**Dry run**:
`install.sh --dry-run`: prints every step the install or uninstall would take, with diffs, and writes and downloads nothing.

## Docs repos

**Base stack**:
The **Stack** this **Repo** defines for anyone: the tools' rules, subagents, skills and hooks, before any **Org layer** or **Team layer**.
_Avoid_: core stack, our stack

**Team layer**:
What one **Docs repo** adds on top of the **Base stack** and any **Org layer** for its team: its own rules, subagents, skills and onboarding guide, kept as full copies so the team never depends on its **Parent repo**. A file is in the **Team layer** when its **Parent repo** has no file at that path.
_Avoid_: company stack, overlay

**Docs template**:
The blank structure of a **Docs repo** that this **Repo** keeps in `templates/docs-repo/`, with an empty place for a **Team layer**. A piece of the **Stack**.
_Avoid_: base repo, skeleton

**Template repo**:
A repository that keeps only a **Docs template**, with no documents, as the **Parent repo** of other **Docs repos**, often one per organization. It may hold an **Org layer**.
_Avoid_: middle repo, hub

**Org layer**:
What a **Template repo** adds on top of the **Base stack** for every **Docs repo** born from it: the tools and rules the whole organization uses, on by default. Each piece is marked required or optional in the **Template repo**'s `bootstrap/org-layer.txt`; a team may remove an optional one when its **Docs repo** is born.
_Avoid_: company stack, shared layer

**Docs repo**:
A repository born from the **Docs template** that holds one team's, project's or person's documents, and may hold a **Team layer**. It is never the **Parent repo** of another **Docs repo**.
_Avoid_: vault

**Sibling**:
A **Docs repo** born with the same **Parent repo** as another and a one-time copy of its **Team layer**. Siblings never update each other; when several want the same changes, they get a **Template repo** of their own.
_Avoid_: clone, fork

**Parent repo**:
The repository and commit a **Docs repo** or **Template repo** came from or was last updated to, recorded in the repo itself (the copier answers file is the source of truth; `LINEAGE.md` repeats it for people): this **Repo**, or a **Template repo**. Each has exactly one. Always "parent repo", never "parent" alone, which in git means a commit.
_Avoid_: origin, upstream, source

**Child repo**:
A repo whose **Parent repo** is the one in question: a **Template repo** or **Docs repo** born from this **Repo**, or a **Docs repo** born from a **Template repo**. The plain word stays because "child of which template" reads naturally; it always pairs with **Parent repo**.
_Avoid_: downstream, fork

**Inherited file**:
A file of a **Docs repo** or **Template repo** that exists at the same path in its **Parent repo**, changed by the team or not (a changed one is an **Override**). **Template updates** keep it in step.
_Avoid_: base file, upstream file

**Override**:
An **Inherited file** the team rewrote for itself. From then on **Template updates** merge the parent's changes into it and stop for the owner only where both changed the same lines.
_Avoid_: owned by team, fork, customization

**Template update**:
Bringing into a **Docs repo** or **Template repo** what changed in its **Parent repo** since the recorded commit (up to the parent repo's latest tag), only in the files that came from it, after a diff and the owner's ok. It only moves down.
_Avoid_: sync, pull

**Promotion**:
Taking a change made in one **Docs repo** or **Template repo** back into its **Parent repo** as a pull request there, made generic and checked first against the names the repo says must never leave it (`Never promote` in its `LINEAGE.md`). It moves one level at a time, and it is the only way a change reaches another **Docs repo**.
_Avoid_: backport, upstreaming

**Document language**:
The language the agent writes a **Docs repo**'s documents in, asked when the repo is born and recorded with its answers (`language`; `Document language` in `LINEAGE.md`): any, such as `pt-BR`, `en` or `es`. Apart from the language of the **Docs template** itself (that of its **Template repo**, pt-BR here) and of the chat (each person's rule).
_Avoid_: repo language, locale
