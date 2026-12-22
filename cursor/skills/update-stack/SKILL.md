---
name: update-stack
description: Syncs this repo's Cursor, Claude Code and Kiro rules, agents, skills and RTK hooks, Matt Pocock's skills and the pinned upstream Ponytail rule into ~/.cursor/, ~/.claude/, ~/.kiro/ and ~/.agents/, showing the diff before writing, and checks for newer pins.
disable-model-invocation: true
---

# Update stack

Run when the user asks for `/update-stack`. Fetch, show the diff and stop. Write only after an explicit yes from the user, in any language. A partial ok replaces the list: write only what it confirmed.

Folders: as `install.sh` reads them, `$CURSOR_HOME` (default `~/.cursor/`), `$CLAUDE_HOME` (default `$CLAUDE_CONFIG_DIR`, else `~/.claude/`), `$KIRO_HOME` (default `~/.kiro/`) and `$AGENTS_HOME` (default `~/.agents/`); every `~/.cursor/`, `~/.claude/`, `~/.kiro/` and `~/.agents/` below means that folder. Tools: Cursor, Claude Code or Kiro if its folder exists. Targets of a missing tool stay out of the report.

Repo: the open workspace has `install.sh` and `cursor/rules/workflow-preferences.mdc`, or is a repo born from ai-stack (docs repo or Template repo), with `install.sh` at its root and every repo path below under `bootstrap/`. If it does not, ask the user for the path of their `ai-stack` checkout. Without a repo, skip the repo part of the report; Matt and Ponytail still run.

One repo per machine, checked before the fetch, because the wrong one replaces the team's files with generic ones:

- `~/.agents/.ai-stack-manifest` has `from <path><TAB><repo>` lines that name another repo: name both to the user, and go on from this one only if they say the machine should move to it (or that it is the same repo at a new path); the write step then moves every `from` line to it.
- No manifest, or no `from` line in it, and the repo has a `copier.yml` at its root (ai-stack or a Template repo, which others are born from): ask whether their team has a repo born from it, and use that one if so.

## 1. Fetch

Three sources. If a fetch this round needs fails: stop, name the source and write nothing.

1. **Matt.** Clone of `https://github.com/mattpocock/skills.git` into a temp dir, checked out at the commit of `MATT_SKILLS` in the repo's `install.sh` (the pin, so the diff is what the install gives; at the latest commit only after the user's ok to bump it). Stable set = the skills listed in `.claude-plugin/plugin.json` of that clone (the `skills` array, read with `jq`; or `gh api repos/mattpocock/skills/contents/.claude-plugin/plugin.json`). Installed = keys of `~/.agents/.skill-lock.json` whose `source` is `mattpocock/skills`.
2. **Ponytail.** Raw bytes of the `PONYTAIL_URL` pinned in the repo's `install.sh`.
3. **Repo.** If the checkout has an `origin` remote, run `git fetch origin main` and read `origin/main`; otherwise read the working tree. Keep the temp dir: the ok reuses these bytes.

Done when this round's sources are on disk, or you stopped at the one that failed.

## 2. Diff

Build the report and stop. Write nothing in this step.

**Matt.** Three lists: new (in the stable set, not in the lock), not in Matt's list (in the lock, not in the stable set; never removed unless the user asks), changed (`diff -rq` between the clone and the installed folder). For each changed skill, paste the `SKILL.md` diff and list the other files.

**Ponytail.** Unified diff against `~/.cursor/rules/ponytail.mdc` and `~/.claude/rules/ponytail.md` (the same bytes), and against `~/.kiro/steering/ponytail.md` after the Kiro conversion (`kiro_steering` in `install.sh`). The repo does not keep a copy.

**Claude Code links.** A skill in `~/.agents/skills/` without a link in `~/.claude/skills/` (new link), and a link in `~/.claude/skills/` whose target is gone (broken link). Both are part of the ok.

**Repo.** Map repo → machine:

| Repo | Machine |
| --- | --- |
| `cursor/rules/<name>.mdc` | `~/.cursor/rules/<name>.mdc` |
| `cursor/skills/<name>/` | `~/.agents/skills/<name>/` |
| `cursor/hooks.json` entry `rtk hook cursor` | entry in `~/.cursor/hooks.json` |
| `cursor/rules/<name>.mdc`, except the Cursor-only ones (`CURSOR_ONLY` in `install.sh`) | `~/.claude/rules/<name>.md` (same bytes) |
| `claude-code/rules/<name>.md`, `claude-code/agents/<name>.md` | `~/.claude/rules/<name>.md`, `~/.claude/agents/<name>.md` |
| `claude-code/CLAUDE.md`, `claude-code/RTK.md` | `~/.claude/CLAUDE.md` (only its `@RTK.md` line: never replace the file), `~/.claude/RTK.md` |
| entry `rtk hook claude` (matcher `Bash`) | entry in `~/.claude/settings.json` `hooks.PreToolUse` |
| `claude-code/hooks/<name>.py` | `~/.claude/hooks/<name>.py` |
| `claude-code/skills/<name>/` (Claude Code only) | `~/.claude/skills/<name>/`, a real folder, never in `~/.agents/skills/` |
| `claude-code/permissions.json` (opt-in: only when the manifest lists `allow`, `ask` or `deny` lines for `~/.claude/settings.json`, or the user names it) | the rules missing from `permissions.allow`, `permissions.ask` and `permissions.deny` in `~/.claude/settings.json`; never copied as a file |
| entry `python3 <CLAUDE_HOME>/hooks/rm-fora-do-temp.py` (matcher `Bash`; `rm_guard_jq` in `install.sh`), only with `python3` on the `PATH` | entry in `~/.claude/settings.json` `hooks.PreToolUse`; any entry that runs a file of that name counts as present |
| two entries `python3 <CLAUDE_HOME>/hooks/away_mode.py` (matcher `*`; `away_mode_jq` in `install.sh`), only with `python3` on the `PATH` | one entry in `hooks.PreToolUse` and one in `hooks.PermissionRequest` of `~/.claude/settings.json`; any entry that runs a file of that name counts as present, per event |
| `kiro/<path>` | `~/.kiro/<path>` |
| `cursor/rules/<name>.mdc`, except the Cursor-only ones, and `claude-code/RTK.md` | `~/.kiro/steering/<name>.md`, `~/.kiro/steering/rtk.md`, built as `copy_kiro_files` in `install.sh` does (frontmatter replaced by `inclusion: always`) |

Unified diff for every file the ok may write. A missing machine file is listed as new, except a personal rule (`PERSONAL_RULES` in `install.sh`, less the rules the repo's `bootstrap/org-layer.txt` lists, which are the organization's) missing on every tool: list it once as "personal, not installed", outside the ok unless the user names it. For each hook, report only whether the rtk entry is present; the ok adds that one entry and keeps everything else in the file. `~/.cursor/rules/model-slots.mdc` present: list it as "rename to `model-slots.mdc.bak`", part of the ok.

**Pins.** Latest upstream versions against the pins in `install.sh`:

- Ponytail: `gh api 'repos/DietrichGebert/ponytail/commits?path=.cursor/rules/ponytail.mdc&per_page=1' --jq '.[0].sha'`. If it differs from the pinned commit, show the unified diff of `ponytail.mdc` between the pinned and the latest commit.
- Skills CLI: `npm view skills version` against `SKILLS_CLI` in `install.sh`.
- Matt's skills: `git ls-remote https://github.com/mattpocock/skills HEAD` against the commit in `MATT_SKILLS`. If it differs, list the skills whose folder changed between the two commits.
- RTK: `gh api repos/rtk-ai/rtk/releases/latest --jq .tag_name` against `RTK_PIN`. If it differs, list the changelog entries between the two tags (`https://github.com/rtk-ai/rtk/blob/master/CHANGELOG.md`) that touch the hook, permission rules or the commands the stack names (`rtk hook`, `rtk proxy`, `rtk gain`), and say so when the range crosses a major (its `BREAKING_CHANGES.md`). A bump moves `RTK_PIN` and `RTK_URL` together: `RTK_URL` is the installer at the tag's commit (`git ls-remote https://github.com/rtk-ai/rtk 'refs/tags/<tag>^{}'`, or without `^{}` when the tag is lightweight).

Propose bumping the pin in `install.sh`; edit it only after the user's ok.

Close the report with what the ok writes and what stays out. Nothing to write: say so and stop.

Done when the user has the report and no file was written.

## 3. Write

After the ok, in this order, with the bytes already fetched:

1. **Ponytail** to `~/.cursor/rules/ponytail.mdc` and `~/.claude/rules/ponytail.md`, converted to `~/.kiro/steering/ponytail.md` (and the bumped pin in `install.sh`, if confirmed).
2. **Matt**, only the names in the diff. `<SKILLS_CLI>` and `<MATT_SKILLS>` are the values in `install.sh` (bumped, if confirmed). Remove one only when the user asks (`npx --yes <SKILLS_CLI> remove <names> -g -y`). Update the changed ones and add the new ones with `npx --yes <SKILLS_CLI> add <MATT_SKILLS> -g -a cursor -y -s <name>`, repeating `-s`: a skill installed at a commit stays on it under `skills update`, so the add at the pinned commit is the update.
3. **Repo** files. Single file: keep the old one as `<file>.bak` unless a `.bak` already exists or the old one is an older committed version of the repo file that the manifest lists, or any older committed version when there is no manifest (`ours` and `past_version` in `install.sh`: a stack copy, not the user's) (the first `.bak` is the user's original; if the target also differs from that `.bak`, say before the ok that its current version will not be kept), then copy over the target; a target that is a symlink is left alone and reported. `~/.claude/CLAUDE.md`: create it with `@RTK.md` when missing, append that line when absent, never replace it. Directory: the target becomes that copy. Hooks: add the entry with `jq`, keeping the rest of `~/.cursor/hooks.json` or `~/.claude/settings.json` (same `.bak` rule; a hook config that is a symlink is left alone and reported with the `jq` command). Rename `model-slots.mdc` if it was in the ok.
4. **Claude Code links**: `ln -s ~/.agents/skills/<name> ~/.claude/skills/<name>` for each new link, including skills step 2 or 3 just added, and `rm` each broken link in the ok. Never remove a real folder in `~/.claude/skills/`, only a link.
5. **Manifest**: if `~/.agents/.ai-stack-manifest` exists, append one line `<kind> <path>` for each path written that it does not list yet (`file` for a file, `hook` for a hook entry, `line` for the `@RTK.md` line, `link` for a skill link; the rm guard entry is `hook <settings.json path>#rm-guard`, each allow rule `allow <settings.json path>#allow:<rule>`, each ask rule `ask <settings.json path>#ask:<rule>` and each deny rule `deny <settings.json path>#deny:<rule>`; a hook config it creates also gets `made <path>#made`, and is never backed up), so `install.sh --uninstall` removes it later. For each repo file written, also set its `from <path><TAB><repo>` line (the repo's absolute path, replacing a line that names another repo), and after a confirmed move the same for every `from` line, also of files not written: the next install or `/update-stack` compares against it.

Stop at the first failing command and say what already reached disk. Delete the temp dir. Do not commit or push.

Done when each item of the ok is on disk, or you stopped at the failure and listed what was written.

Close with what changed on the machine, what changed in the repo working tree, and that this chat still has the old rules loaded until a new chat or session starts. The commit is the user's.
