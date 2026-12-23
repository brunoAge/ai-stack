---
name: update-stack
description: Brings this machine up to the repo it follows, by running that repo's install.sh (or, for Cursor on native Windows, install.ps1) as a dry run, showing the plan and applying it after the ok; also updates Matt Pocock's skills and checks for newer pins (Ponytail, Matt's skills, skills CLI, RTK).
disable-model-invocation: true
---

# Update stack

Run when the user asks for `/update-stack`. Fetch, show the plan and stop. Write only after an explicit yes from the user, in any language.

`install.sh` does the work: which file goes where, the diffs, the `.bak`, the hook entries, the manifest and the lock of one repo per machine, all tested by `check.sh`. On native Windows, `install.ps1` does the Cursor part of that work, and `check.ps1` tests it. Never copy a stack file, edit a hook config or write the manifest by hand: a second installer in prose drifts from the script, and nothing tests it.

On native Windows, Cursor never goes through `bash install.sh`. Dry run: `powershell -ExecutionPolicy Bypass -File .\install.ps1 -DryRun -Tools cursor`, adding `-PersonalRules` when the manifest already lists those personal rules, so the plan shows them. After the ok: the same flags with `-Yes` instead of `-DryRun`. Ask before adding `-PersonalRules` on a machine whose manifest does not list those rules. That installer has no uninstall, no CLI install and no `--claude-permissions`. The bash commands below are for a machine that runs `install.sh`.

Claude Code on native Windows is a second install, made in Git Bash, with a manifest of its own: `~/.agents-claude/.ai-stack-manifest`. When that file exists, do each step for it too (only for it, when `~/.agents/.ai-stack-manifest` does not exist), and read it where this skill names the other. Its commands are the `install.sh` ones below, each starting with `AGENTS_HOME="$HOME/.agents-claude"` and, unless it already has an `--only`, ending with `--only rules,skills`, plus `,rtk` when that manifest lists `RTK.md`: the manifest does not remember the pieces, and without `--only` the update would add new ones. Run them only in a shell where `uname -s` says `MINGW` or `MSYS`; in PowerShell, plain `bash` can be the one of WSL, so there give the user the commands to run in Git Bash. Report the two plans apart; the ok for one is not the ok for the other. A pin bump is asked once: both installers read the pins from `install.sh`.

Repo: the open workspace, if it is ai-stack or a repo born from it: `install.sh` at its root, and `cursor/rules/workflow-preferences.mdc` at the root or under `bootstrap/`. Another repo's `install.sh` may not know `--dry-run`, so never run it. If it is not, the repo that the `from <path><TAB><repo>` lines of `~/.agents/.ai-stack-manifest` name; without them, ask the user for the path. `~/.agents`, `~/.cursor`, `~/.claude` and `~/.kiro` below are the folders `install.sh` reads (`$AGENTS_HOME`, `$CURSOR_HOME`, `$CLAUDE_HOME`, `$CLAUDE_CONFIG_DIR`, `$KIRO_HOME`). The skills folder of a tool is `skills/` in its folder.

## 1. Fetch

If a fetch fails: stop, name the source and write nothing.

1. **Repo.** `git fetch origin`, when the checkout has an `origin`. `install.sh` and `install.ps1` install the working tree, so the checkout must be current first: behind origin, ask for the ok to `git pull --ff-only`, and pull before the dry run. On another branch, or with uncommitted changes to stack files, say that those are the bytes the install would take, and ask.
2. **Matt.** Clone `https://github.com/mattpocock/skills.git` into a temp dir, at the commit of `MATT_SKILLS` in `install.sh`.
3. **Ponytail.** Download `PONYTAIL_URL` of `install.sh` into the temp dir.

Done when the three are on disk, or you stopped at the one that failed.

## 2. Diff

Write nothing in this step. On a machine that runs `install.sh`, run `bash install.sh --dry-run` with the flags this machine needs, and keep them for step 3. For Cursor on native Windows, run `powershell -ExecutionPolicy Bypass -File .\install.ps1 -DryRun -Tools cursor` instead, adding `-PersonalRules` when the manifest already lists those personal rules, and keep the same flags for step 3:

- `--personal-rules`, when the manifest lists a rule named in `PERSONAL_RULES` of `install.sh` (one that `bootstrap/org-layer.txt` lists does not count): without it, `--yes` leaves that rule at its old version.
- `--claude-permissions`, when the manifest has `allow`, `ask` or `deny` lines, for the same reason.
- No flag for the tools with `install.sh`: the manifest remembers the ones this machine chose, and the first line of the plan names them (`tools of this machine: ...`). The tools it lists as left alone stay out; add one (`--tools <name>`) only when the user asks for it.

Three lines of the `install.sh` output stop the update until the user answers (`install.ps1` stops with `no tool chosen` when `-Tools` is missing):

- `no tool chosen for this machine yet`: nothing was planned. Ask the user which tools they use (the tools on the `PATH` that the message lists are a hint, not the answer), and add `--tools <names>`.

- `would ask (--yes does not answer it, --switch-repo does)`: the machine follows another repo. Name both. The update runs from the repo the machine follows; add `--switch-repo` only after the user says that the machine should move to this one.
- `no repo recorded on this machine yet, and <repo> is one that others are born from`: ask whether their team has a repo born from it, and use that one if so.

One warning does not stop the update, but goes to the user as it is: `an older version of the stack put its skills in ~/.agents/skills/`. Run the two commands it names (`bash install.sh --uninstall --only skills`, first with `--dry-run`, then the install) only after the user says yes to that.

Report:

- **Files and hooks**: from the dry run, what is new, what changes (with its diff), what is skipped (a symlink), and each `WARNING` that a current version will not be kept. Personal rules that it lists without the flag stay out of the ok: `--yes` does not install them. On native Windows, `install.ps1` prints `would install`, `would overwrite`, `would remove stale` and `skipped personal rule`, and it prints no diff: for each `would overwrite`, show `git diff --no-index <that file> <the file it would get, from the repo or the temp dir>`, and say that the file stays until `-Yes`. Personal rules listed as `skipped personal rule` stay out unless the dry run used `-PersonalRules`.
- **Remote installers**: every `would run (after a yes)` line (agent CLIs, RTK, copier, Matt's skills), with its command. `--yes` runs them all, so each one is part of the ok.
- **Ponytail**: the dry run of `install.sh` only names it. Diff the download against the copy of each chosen tool (`~/.cursor/rules/ponytail.mdc`, `~/.claude/rules/ponytail.md`, `~/.kiro/steering/ponytail.md`); Kiro's differs from it in the frontmatter, which the install swaps.
- **Matt**: `install.sh` copies his whole set into the skills folder of each chosen tool that has no `setup-matt-pocock-skills` in a folder it loads, and never updates it, so the update is the skill's. The clone is the source: a skill is a folder of the clone with a `SKILL.md`, and the stable set is the `skills` array of `.claude-plugin/plugin.json`. Installed = the folders of those names in the skills folder of each chosen tool and in `~/.agents/skills/` (where an older install put them; a link in `~/.claude/skills/` to one of them is that same folder). Three lists: new (in the stable set, not installed for a chosen tool), not in Matt's list (installed, not in the stable set; never removed unless the user asks) and changed (`diff -rq -x '*.bak'` between the clone and each installed folder; paste the `SKILL.md` diff, name the other files, and say when the copies of two tools differ from each other).
- **Broken links**: links in `~/.claude/skills/` whose target is gone (left by a version that linked the skills).
- **Pins**, the latest upstream against `install.sh`. Propose a bump; edit the pin only after the ok.
  - Ponytail: `gh api 'repos/DietrichGebert/ponytail/commits?path=.cursor/rules/ponytail.mdc&per_page=1' --jq '.[0].sha'`. If it differs, show the diff of `ponytail.mdc` between the two commits.
  - Skills CLI: `npm view skills version` against `SKILLS_CLI`.
  - Matt's skills: `git ls-remote https://github.com/mattpocock/skills HEAD` against `MATT_SKILLS`. If it differs, list the skills whose folder changed between the two commits.
  - RTK: `gh api repos/rtk-ai/rtk/releases/latest --jq .tag_name` against `RTK_PIN`. If it differs, list the [changelog](https://github.com/rtk-ai/rtk/blob/master/CHANGELOG.md) entries between the two tags that touch the hook, permission rules or the commands the stack names (`rtk hook`, `rtk proxy`, `rtk gain`), and say so when the range crosses a major (its `BREAKING CHANGES` section there). A bump moves `RTK_PIN` and `RTK_URL` together: `RTK_URL` is the installer at the tag's commit (`git ls-remote https://github.com/rtk-ai/rtk 'refs/tags/<tag>^{}'`, or without `^{}` when the tag is lightweight).

In a repo born from ai-stack the pins are the parent repo's: report a newer one and leave `install.sh` as it is, since an edit there is an Override.

Close with the exact commands the ok runs and what stays out. Nothing to write: say so and stop.

Done when the user has the report and no file was written.

## 3. Write

After the ok, in this order:

1. **Pins** the user confirmed, in `install.sh`.
2. **Matt**, only the names in the ok. When the ok bumps `MATT_SKILLS`, first `git checkout` the new commit in the clone, and count as changed every installed skill that now differs from it. Changed: replace each installed folder of that name with the clone's (`rm -r <folder> && cp -R <clone folder> <folder>`), in every skills folder that has it. New: `cp -R` the clone's folder into the skills folder of each chosen tool, never into `~/.agents/skills/` nor into a tool the plan lists as left alone. No skills CLI here: the install ran it in a temporary `HOME` and copied from there, so no lock file knows these copies, and the clone at the pinned commit is the same source. Remove one only when the user asks (delete its folder). For Cursor on native Windows, `install.ps1` clones the pin and copies Matt's skills; skip the `rm`/`cp` commands of this step there.
3. **Stack**: `bash install.sh --yes` with the flags of step 2. For Cursor on native Windows: `powershell -ExecutionPolicy Bypass -File .\install.ps1 -Yes -Tools cursor`, with `-PersonalRules` when the dry run used it.
4. **Broken links** in the ok: `rm` each one. Only a link, never a real folder.

`--yes` answers every question, so it is not the command for a partial ok. When what stays out is a whole tool or piece, narrow it with `--only`, and show its dry run before the `--yes`: a piece holds more than its name says (`rules` also brings the agents, the rm guard and Ponytail). For a single file or a remote installer, give the user the command to run in their own terminal, `bash install.sh` with the same flags and no `--yes`, which shows each diff and asks one by one.

Stop at the first failing command and say what already reached disk; `these steps failed` at the end of `install.sh` names a remote step, and the rest went in. Delete the temp dir. Do not commit or push.

Done when a new dry run with the same flags (`bash install.sh --dry-run`, or for Cursor on native Windows `powershell -ExecutionPolicy Bypass -File .\install.ps1 -DryRun -Tools cursor`, with `-PersonalRules` when step 3 used it) shows nothing left of the ok, or you stopped at the failure and listed what was written. For Cursor on native Windows, nothing left means the dry run prints no `would install`, `would overwrite`, or `would remove stale` for the files the ok covered.

Close with what changed on the machine, what changed in the repo working tree, and that this chat still has the old rules loaded until a new chat or session starts. The commit is the user's.
