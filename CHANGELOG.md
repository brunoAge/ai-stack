# Changelog

Versions of ai-stack as the parent repo of Template repos and Docs repos (tags `vX.Y.Z`; `update-docs-repo` goes to the latest). Written by the `release-template` skill.

## v3.0.1 (2027-01-01)

Patch: nothing to migrate.

- Docs repos on native Windows (no WSL): the pre-commit hook refused every commit, because the self-check of the `rm` guard calls `os.getuid()`, which Windows does not have. There it now checks only that the hook decides nothing, which is all it promises on native Windows.
- `conferir.py` skipped the tests of `bootstrap/scripts/` on Windows without saying so. It now runs them, and they pass there, so a commit takes longer (about 20 s on the machine measured).
- A Windows repo that fixed these files by hand as Overrides can drop them with this update: if one comes back as a conflict, keep the `after updating` side.
- [`docs/windows.md`](docs/windows.md#6-copier-for-docs-repos) has the steps to create a docs repo with copier on native Windows (Developer Mode, `core.symlinks`, uv), measured on Windows 11.

Linux, macOS and WSL: every check of the `rm` guard still runs, and nothing else changes.

## v3.0.0 (2027-01-01)

Major: the rules and skills every tool shares moved to `bootstrap/shared/`, the files a document uses moved to `<shelf>/anexos/<document>/`, and each machine now chooses its tools. Migration below.

Docs repos:

- Creating or updating a repo with a git that has no symlinks (Windows, by default) now stops with an error that says what to turn on. Before, copier exited 0 and delivered a repo without the stack: `install.sh` and the folders of `bootstrap/` came as one-line text files.
- New pattern `patterns/5w2h.md`: a request, a to-do and a decision say what, why and when. Old to-dos stay valid.
- `indices.py --check` (the pre-commit hook runs it) fails on a file that is not a document, loose in `patterns/`, `runbooks/`, `guias/` or `adr/`, and on a folder of `anexos/` whose document is gone.
- The README index ships empty and a task fills it when the repo is born, so a new document of the parent repo no longer conflicts with one of the team.
- The `Verificado em` dates come filled by the parent repo: a new Docs repo goes from 7 placeholders to 2, both in `patterns/time.md`.
- In a Template repo, `conferir.py` fails when `X.md` and `X.md.tmpl` say different things.
- `aviso_sessao.py` also says when the stack on the machine is behind the repo; `install.sh` records the installed commit in the manifest.
- `update-docs-repo` merges a moved file again from its old path. Before, such a file could keep the old text without a warning.
- The template's tests no longer fail for a person who signs commits or tags.

Stack on the machine:

- Cursor, Claude Code and Kiro are each optional, chosen per machine with `--tools` or at the first install's question, and remembered ([decision](docs/adr/0003-tools-chosen-per-machine.md)). A machine already installed answers nothing: the tools it has files of count as chosen.
- Skills go to each chosen tool's own folder, not to `~/.agents/skills/`. The old copies stay and are no longer updated, and the install names the two commands that move them.
- `away-mode`, `sessoes` and the new `gnome-screen` (screenshots and mouse on GNOME) are optional, off on a new machine: `./install.sh --only <piece>`. A machine that has one keeps it. Away mode now starts only on an approval prompt or a `git push`.
- Native Windows: `install.ps1` for Cursor, `install.sh` in Git Bash for Claude Code ([`docs/windows.md`](docs/windows.md)). WSL: [`docs/wsl.md`](docs/wsl.md).
- `rm` guard: a target it cannot read is refused with how to write it, instead of a question; text that only mentions `rm` passes; an `rm` run through `rtk proxy` and the like is seen.
- Permissions: `git -C <dir> push` asks (Claude Code); `git remote set-url` and the like ask, and `--output` is denied (Kiro).
- Rules: say what, why and when in requests, to-dos and decisions; suggest a search before creating a new piece. Cursor uses the latest Grok, not a pinned version.
- RTK pinned at 1.4.0, the Apache-2.0 edition.
- `/update-stack` runs `install.sh` instead of repeating its steps.

### Breaking

- `bootstrap/cursor/rules/{abbreviaturas,horarios,pt-br,shell-zsh,sudo-pkexec}.mdc`: now `bootstrap/shared/rules/<name>.md`. `model-budget.mdc` and `workflow-preferences.mdc` stay in `bootstrap/cursor/rules/`.
- `bootstrap/cursor/skills/<name>/`: now `bootstrap/shared/skills/<name>/`.
- The migration moves these files, the team's edits included. It does not move a repo's own rules and skills, nor the paths in its `bootstrap/org-layer.txt`: until they move, `install.sh` stops before any write and prints each `git mv` and each line to change.
- A file loose in a shelf fails the next commit, until it goes to `<shelf>/anexos/<document>/`.
- A skill or a permission rule that names a script by `~/.agents/skills/<name>/...` breaks: make the path relative to the skill's folder.

### Migration

Follow [this version's `update-docs-repo`](bootstrap/shared/skills/update-docs-repo/SKILL.md), not the one installed on the machine: until the machine takes v3.0.0, that is the old skill, and in a file the migration moved it says to keep the `before updating` side, which loses the new text.

1. **Docs repo born from ai-stack.** Run that skill's steps. In a conflict about a `Verificado em` date in `patterns/`, keep the parent's side; in `systems.md`, the date is the team's. Then run `python3 bootstrap/scripts/indices.py --check` and, for each file it names, `git mv` it and fix the links to it. Paths inside scripts and in `copier.yml` are not checked: search for them.
2. **Template repo.** The same, with `--answers-file .copier-answers.org.yml`, and then its own pieces: run `bash install.sh --dry-run`, do each `git mv` it prints and change the lines of `bootstrap/org-layer.txt`. For each of its own pieces that moved, add a `_migrations` entry with its next version to its `copier.yml`; ai-stack's entry for the inherited ones comes in that file. Then `/release-template` (a major).
3. **Docs repo of a Template repo.** As step 1, with that Template repo's new tag, once step 2 is released.
4. **Each machine.** `bash install.sh` in the repo it follows, then the two commands it names for the old skills, if it names them.

On Windows without symlinks, the update from v2.x fails half way with an `AssertionError` from copier, before the new check exists: in a tree that was clean, undo it with `git reset --hard` and delete the new `patterns/5w2h.md`, which git does not track yet; or update on Linux, macOS or WSL.

Rehearsed on clones of two real repos: 12 conflict hunks in 9 files in a Docs repo, 11 in 6 files in a Template repo. In each, three of the files are moved ones, which step 5 of `update-docs-repo` merges again.

## v2.1.1 (2026-12-21)

Patch: nothing to migrate.

- `install.sh`, run at a terminal, now asks about every file that differs. For the skills, the Claude Code files (rules, agents, hooks, `RTK.md`) and Kiro's agents, steering of its own and permissions, it answered no by itself (`no terminal, answering no`) and kept the old file, in every version so far; only the shared rules, the hook entries and `--yes` worked. A machine upgraded by answering the questions still has those old files: run `install.sh` again.
- README, Claude Code permissions: with the RTK hook, the allowed reads (`cat`, `grep`...) also reach files outside the repo without a prompt. The rules stay opt-in; leave the reads out if you keep secrets in files.

## v2.1.0 (2026-12-21)

Minor: the away mode is new, and `install.sh --yes` now stops where it used to replace another repo's files. No file was renamed or removed, so nothing to migrate.

- Away mode (Claude Code only): the hook `claude-code/hooks/away_mode.py` and the skill `/away-mode`, for a session left running with nobody at the screen. While it is on, a command that would open a permission prompt is denied, so the session goes on instead of waiting, and so are `git push`, any write under `~/.claude` (memory and plans excepted) or to skills, commands and agents, and a skill that runs shell when it loads. Only the person turns it on and off. `install.sh` copies the hook with the `rules` piece and the skill with `skills`, and adds two entries to `~/.claude/settings.json` (`PreToolUse` and `PermissionRequest`), which the uninstall takes out. It needs `python3` 3.9 or later, and starts it on every tool call, also when off. It is a guard against carelessness, not a sandbox (README, Away mode).
- `claude-code/permissions.json`: the read-only commands are allowed in the form Claude writes (`git log`), which the RTK hook has honoured since 0.33.1, and `git push` asks, and `--output` and `--pre` are denied, in both forms, because an ask or deny rule in the plain form misses the command RTK rewrote ([rtk-ai/rtk#4644](https://github.com/rtk-ai/rtk/issues/4644), open). Still opt-in: run `install.sh --claude-permissions` again to get them. `install.sh` does not upgrade an RTK already on the machine, and one older than 0.33.1 needs the upgrade first. The older `rtk` rules it added stay until the uninstall and do no harm. A `Bash(rtk *)` of your own does: it lets `rtk proxy <any command>` through, so take it out.
- `install.sh`: `--yes` no longer moves a machine to another repo. When the manifest says the machine follows another repo of the tree, it stops, exits 1 and changes nothing, whether or not a file differs; the new `--switch-repo` is the deliberate yes, and moves the whole machine. A script that relied on `--yes` for that needs the new option once, and so does the same repo at a new checkout path, because the manifest knows a repo by its path. The manifest now also notes the repo of a file it found identical. On a machine with no repo recorded yet, an install from ai-stack or a Template repo says that a team with a repo born from it installs from there. `/update-stack` checks the same before it writes.
- `install.sh` leaves a skill's `__pycache__` out of the copy.
- `/update-stack` reports a newer RTK release against the pin (`RTK_PIN`), with the changelog entries that touch the hook and the permission rules.
- Docs: the Claude Code measurements redone on 2.1.354 and Opus 5.6.

## v2.0.1 (2026-12-21)

Patch: two checks that let a defect through now stop it; nothing to migrate beyond v2.0.0's Migration, which a repo still on v1.x follows straight to this tag.

- `conferir.py --hook` (the pre-commit hook) fails on an added line that is a conflict marker: it starts with `<<<<<<< ` or `>>>>>>> `, or is exactly `=======`, what a half-resolved Template update leaves. Only the lines the commit adds, so an old file that shows a marker passes; not `git diff --cached --check`, which also fails trailing spaces (a Markdown line break). A Markdown heading underlined with exactly `=======` (setext) fails too: write it with `#`, as the template does.
- `nao_sobe.py --excecoes`: a line without a pattern name, or with a glob that matches every file (`*`, `**`), exits 2 with its file and line, instead of switching the scan off without a word. A file whose every line names its patterns, as the format says, is unchanged.
- ai-stack's own guard (not in the repos born from it): `.githooks/pre-push` no longer copies the named list into the repo secret `NAO_SOBE` (`gh secret set`, `~/.config/ai-stack/nao-sobe-repos.txt`, `nao-sobe.sha256`, both unused now and safe to delete), and the `nao-sobe.yml` workflow runs the format patterns only, with no secret. The names stay in the local hook, which still fails closed. Why: the guard is for the carelessness of whoever commits, not bad faith (README, Leak guard), and the secret only covered a push made without the hook.

## v2.0.0 (2026-12-21)

Major: new required questions stop `copier update --defaults` until answered, inherited files moved (`X` to `X.tmpl` plus `X.jinja`), the README's model section and `patterns/time.md` change what a team edits, and a Docs repo loses two scripts. One release for all of it, so the trees pay the merge once. When v1.4.0 was not tagged first, this tag carries its changes too.

- A Docs repo's short facts are copier questions (`team`, `owner`, `tracker`, `tracker_project`, `tracker_type` default `Task`, `publish_to`, `shell`), rendered into the inherited files instead of placeholders a team replaced by hand: a new Docs repo goes from 44 placeholders to 7 (the `Verificado em` dates and the two of `patterns/time.md`). Each such file (`AGENTS.md`, `README.md`, `CONTEXT.md`, `docs/agents/*.md`, `guias/README.md`, `patterns/agentes.md`, `documentacao.md`, `indices.md`, `revisao-cega.md`, `skills-matt.md`) has its text in `X.tmpl` and a one-line `X.jinja` that includes it, one copy for both levels. ai-stack asks them only for `kind: docs`; a Template repo keeps the placeholders and asks them of its children.
- `patterns/time.md`, seeded once and never updated (`_skip_if_exists`), holds the team's Git rule and the optional parts it turns on; `AGENTS.md` and `patterns/documentacao.md` point to it.
- `AGENTS.md` and the top of `README.md` are rendered by `Kind`: a Template repo says what it is and that its placeholders stay; a Docs repo gets the stop rule, now on `patterns/time.md`.
- `AGENTS.md`, `CONTEXT.md` and `README.md` end with two marked blocks, `ORG_INI`/`ORG_FIM` (the Template repo's) and `TIME_INI`/`TIME_FIM` (the Docs repo's), which no parent writes in; the markers are short and never change (`release-template` says so), so a release does not conflict with every child's block; `AGENTS.md`, O que é herdado e o que é do time, says why.
- The README's model section stays after the first commit (deleting it made every README an Override).
- A Docs repo no longer gets `sem_migracao.py`, `obrigatorias.py` and their tests; a migration removes them from a Docs repo born from ai-stack. `sem_migracao.py --ate <tree>` checks a tree other than `HEAD`.
- `bootstrap/scripts/conferir.py` runs every deterministic, offline check in one command, by `Kind`: `indices.py --check`, the tests of `bootstrap/scripts/` (one process per file, side by side) and of each other `bootstrap/` folder with `test_*.py`, `--selftest` of the hooks that take it, in a Template repo `sem_migracao.py` (against the index), `obrigatorias.py` and `diretorio.py --check` where they exist, and the `required` pieces of `bootstrap/org-layer.txt`. The inherited `.githooks/pre-commit` calls it with `--hook`, which checks a copy of the index (what goes in the commit, not the working tree); each check stops after 120 s with a message. Measured: about 2.5 to 3 s a commit, up to 5 s on the first run. No CI file comes with the template; `bootstrap/README.md` says why and gives the one pipeline step.
- `update-docs-repo` stops unless the new tag is an ancestor of the parent repo's `origin/main`, since a tag elsewhere would run unreviewed code under `--trust`: `bootstrap/scripts/tag_na_main.py` unshallows a shallow clone, runs `git fetch --force --tags` (checking its exit code, so a moved tag is not checked at its old commit), compares the tag's commit with the one `_src_path` has (`git ls-remote`, peeled), runs `git merge-base --is-ancestor` and prints that commit, and the update runs by that commit (`--vcs-ref <sha>`; copier still records the tag name in `_commit`); it also says how to answer a new question (`-d`).
- `.claude/settings.json` runs `bootstrap/scripts/aviso_sessao.py` at session start (Claude Code `SessionStart` hook): it says when `main` is behind origin and when the parent repo has a newer tag, with only a `git fetch` and a `git ls-remote --tags`, 4 s each, silent and never prompting. The template's `.gitignore` leaves out `.claude/worktrees/` and `.claude/settings.local.json`.

### Breaking

- `AGENTS.md`, `README.md`, `CONTEXT.md`, `docs/agents/domain.md`, `docs/agents/issue-tracker.md`, `docs/agents/triage-labels.md`, `guias/README.md`, `patterns/agentes.md`, `patterns/documentacao.md`, `patterns/indices.md`, `patterns/revisao-cega.md`, `patterns/skills-matt.md`: same path in every child; in a Template repo, the text its children get is now `X.tmpl`. A Template repo's Override of one of them meant for its children moves to `X.tmpl` (into its `ORG_INI` block when it is an addition); its own `X` stays its own.
- `bootstrap/scripts/sem_migracao.py`, `obrigatorias.py`, `test_sem_migracao.py`, `test_obrigatorias.py`: removed from Docs repos, also when the team changed and committed one (an Override). To keep that edit, get it back from the history after the update and commit it as Team layer: `git checkout HEAD -- bootstrap/scripts/<file>` before the update's commit, `git checkout <commit before the update> -- bootstrap/scripts/<file>` after it. A copy with changes not yet committed is left in place.
- `README.md`: the model section is no longer deleted; a team that deleted it gets it back as a conflict once.

### Migration

1. **Docs repo born from ai-stack.** Go straight to the newest tag (v2.0.1 carries v2.0.0). First check it and get its commit, as `update-docs-repo` does (the `tag_na_main.py` line above); the repo has no `tag_na_main.py` before v2.0.0, so run the parent clone's copy: `python3 <clone>/templates/docs-repo/bootstrap/scripts/tag_na_main.py --clone <clone> --src <_src_path> v2.0.1`. Then `copier update --trust --defaults --vcs-ref <the commit it printed> -d team='...' -d owner='...' -d tracker='...' -d tracker_project='...' -d tracker_type='...' -d publish_to='...' -d shell=...`, by the commit and not the tag name, so a tag moved between the check and copier does not change the code `--trust` runs; each value as the repo's files already say it where the placeholder was. Then resolve: where the conflict is only a placeholder the team filled, keep the parent's side; move the team's additions into the `TIME_INI` block of `AGENTS.md`, `CONTEXT.md` and `README.md` (a term written there wins over the one above), and its Git rule and optional parts into `patterns/time.md`. `python3 bootstrap/scripts/indices.py`, `git config core.hooksPath .githooks`, commit. Rehearsed on a filled Docs repo with team terms and a section of its own: 6 conflict hunks in 4 files, all of this kind; the next update merged with none.
2. **Template repo.** Update with `--answers-file .copier-answers.org.yml` (no new answers: the questions are not asked of it). Expect conflicts where it has its own `.githooks/pre-commit` (keep the inherited one: `conferir.py` runs what it ran) and in its `AGENTS.md` and `README.md` Overrides. Copy each Override meant for its children into the `ORG_INI` block of the matching `.tmpl`, or the children lose it; take `.githooks` out of its `_exclude` if it was there, so its children get the hook. Add to its own `copier.yml` a `_migrations` entry with its next version that removes the four scripts from its children, the same command as ai-stack's v2.0.0 entry (ai-stack's versions are not its versions). Its `.tmpl` files are Jinja now: a literal `{{` or `{%` in them needs `{% raw %}`. Then `release-template` (a major).
3. **Docs repo of a Template repo.** As step 1, with that Template repo's new tag, once step 2 is released. The four scripts leave it only through the `_migrations` entry of step 2: copier runs the migrations of the template a repo updates from, so ai-stack's v2.0.0 entry never runs here, and without step 2's entry they stay as files no parent updates. Rehearsed on a clone of a real Docs repo with about 20 Overrides: 19 conflict hunks in 9 files on the migration, inherited files different from the parent down from 19 to 14 (of those, 7 are its by design: `LINEAGE.md`, the Etiquetas list, the generated indices, `patterns/time.md`, `.gitignore`, an agent Override); a later parent change in five files merged with one conflict, in a README line the team had rewritten in place.

## v1.4.0 (2026-12-21)

Minor, not patch: `--padroes`, `--excecoes`, a repeatable `--lineage` with `--arvore`, the hook's config files, the Claude Code rm guard, `permissions.json` and the `sessoes` skill are new, backward-compatible features; the new format patterns, the scan of commit objects, ref names and of every blob as text can fail a tree scan that passed before, and the `LICENSE` owner passes only with `--licenca REV`.

- `nao_sobe.py`, Promotion mode: an added line that starts with `++ ` no longer switches off the check for the rest of its file. The diff fails closed: it sets its own prefixes (`diff.noprefix` and the like no longer empty it), reads every file as text, unquotes paths with a tab or quote, checks the path of a new or renamed file (an empty one too), and exits 2 on a header it cannot read. It splits only on newline (not on a lone `\r`, `\f`, `\x85` or U+2028, after which a line was not checked), and reads a line that is not UTF-8 also as cp1252.
- `nao_sobe.py --arvore` format patterns: `e-mail`; `chave-aws` (AWS access key and unique IDs by prefix: `AKIA`, `ASIA`, `AIDA`, `AROA`...); `token`, by prefix and minimum length, also right after `_` or a URL escape (GitHub; Slack, `xoxe-` included; Atlassian `ATATT` and Bitbucket `ATBB`; GitLab; Google; Anthropic `sk-ant-`; OpenAI `sk-proj-`, `sk-svcacct-`, `sk-admin-` and the old key with its `T3BlbkFJ` marker); `chave-privada` (PEM and PGP headers). Passing as known examples: the `noreply@anthropic.com` trailer, GitHub's `users.noreply.github.com` commit address, RFC 2606 example domains, Claude Code's `@file.md` imports, `git@` of GitHub, GitLab and Bitbucket, AWS's `...EXAMPLE` keys and keys or tokens of only `X`. Measured on every blob of the three repos' histories: in ai-stack, one match, a sample e-mail in a test up to `v1.3.2`, which is why the fallbacks start there.
- `nao_sobe.py --arvore` scans more: every blob as text, from the git object (a `binary` or `-diff` attribute, also in `.git/info/attributes`, a NUL byte, read both dropped and as a space, Latin-1 or cp1252, also in a commit message with `encoding ISO-8859-1`, UTF-16 and a symlink's target no longer take a file out); the commit object (author, committer, message, and a signed tag that a merge embeds in it) and an annotated tag's (name, tagger, message); `--ref NAME`, a branch or tag name; text and named patterns after NFKC and without zero-width characters; git with `GIT_NO_REPLACE_OBJECTS=1`. With `--licenca REV`, the copyright holder of the root `LICENSE` at REV (a fixed, public rev; ai-stack passes `v1.3.2`) passes where it appears whole, so the owner's commits need no exception; a missing REV exits 2. The `nao-sobe: ok` marker frees only a match that is exactly a format pattern's, never a name, not even inside an e-mail, and not on a path. Python 3.8 or later. Blob findings are cached across commits (the whole history of ai-stack in about 8 s instead of 21).
- `nao_sobe.py --arvore` takes `--lineage` (repeatable, also in the Promotion mode), summing every item of each `Never promote` list, named `<folder>/LINEAGE.md:<line>` in the output; each item is a regex. A `LINEAGE.md` that is missing, unreadable or has an empty list exits 2, and so does a list that would lose items (a line without indent in the middle, an item without its regex in backticks). `--padroes` prints the named list, one regex per line (one starting with `#` as `\#`, so the patterns file does not read it as a comment). `--excecoes <file>`, for a private repo that runs the scan in its pipeline: a versioned file of path globs, each followed by the pattern names it exempts.
- ai-stack's `.githooks/pre-push` builds the named list from the `LINEAGE.md` paths in `~/.config/ai-stack/nao-sobe-lineages.txt`, plus `~/.config/ai-stack/nao-sobe-extra.txt` when present, and refuses the push when one is missing (or the extra file is a broken link; `NAO_SOBE_SO_FORMATO=1` runs the format layer only); without the paths file it reads `~/.config/ai-stack/nao-sobe.txt` as before. It leaves out only the commits already on the remote being pushed to (not on any remote; none when the remote's `pushurl` differs from its `url`) and those in `v1.3.2`, so a push to a new remote or to a URL passes, and scans a pushed annotated tag and the ref names. After a clean scan, when the list changed, it updates the secret `NAO_SOBE` with `gh secret set -R github.com/<owner/repo>` (list on stdin, without `GH_REPO` or `GH_HOST`), only on a repo listed in `~/.config/ai-stack/nao-sobe-repos.txt`; the URL is parsed with users, ports, case and query strings, and an unread URL or unlisted repo warns without printing the URL. The hash is recorded, mode 600, only after gh succeeds; a gh failure warns and the push goes on.
- CI (`nao-sobe.yml`) scans tag pushes and ref names too, and its fallback for a new branch, a tag or a force push scans the commits after `v1.3.2`.
- New workflow `tests.yml`: the template scripts' tests, the pre-push hook's test (real pushes to bare repos, a fake `gh`) and `check.sh` on every branch push and pull request, read-only, no secret. `check.sh` asks shellcheck for warnings only and also checks the hook; a pipefail race in `install.sh` (`grep -q` at the end of a pipe) is fixed.
- `install.sh` (for the repo it lives in, not the working directory), `new-docs-repo` (after `git init`) and `update-docs-repo` (at the end) run `git config core.hooksPath .githooks` in a repo with `.githooks/`, and leave another `core.hooksPath` as it is, with a warning.
- Claude Code gets the rm guard: the hook `claude-code/hooks/rm-fora-do-temp.py` (`PreToolUse` on `Bash`) answers `ask` to an `rm` whose targets are not all inside Claude Code's temp folder (`$CLAUDE_CODE_TMPDIR`, else the system temp folder, plus `claude-<uid>/`) or a clean Claude Code worktree, in every permission mode, and the rule `rm-temp.md` says how to write an `rm` it can read. `install.sh` copies both with the `rules` piece and adds the `settings.json` entry when `python3` is on the `PATH`; an entry that already runs a file of that name counts as present. Self-check: `--selftest`, also run by `check.sh`.
- `claude-code/permissions.json`: the `rtk` forms of read-only `git` commands for `permissions.allow`, and an ask rule for their `--output=<file>`, which writes; the twin of Kiro's `permissions.yaml`, without `Bash(rtk *)` (the RTK hook turns `git push` into `rtk git push`, and Claude Code checks the rewritten command). Opt-in: `--claude-permissions`, or yes to the question; `--yes` alone leaves them out. Only the rules `settings.json` lacks are added, each recorded in the manifest, and `--uninstall` takes out only those.
- The `sessoes` skill (Claude Code only, in `claude-code/skills/`): the main session opens, follows, messages and stops background sessions (`claude --bg`, `claude agents`, `SendMessage`). It is copied into `~/.claude/skills/` as a folder, never into `~/.agents/skills/`. A repo with a skill of the same name in its Team layer (`bootstrap/cursor/skills/sessoes/`) installs both into the same `~/.claude/skills/sessoes/`: move yours to `bootstrap/claude-code/skills/sessoes/`, where it becomes an Override of this one, or remove it. If `~/.claude/skills/sessoes` is already a link, `install.sh` leaves it and warns.
- `add_hook` and `remove_hook` in `install.sh` take a label and a manifest key, so one config file holds more than one stack hook. A hook config the stack creates is recorded as `made` and never backed up, so the uninstall leaves no stale `.bak` whatever the order the entries came in. `check_json` checks `~/.claude/settings.json` for the `rules` piece too.
- Docs: `docs/claude-code.md`, the Claude Code setup the install leaves to you (settings, permission modes, Remote Control and a Remote Control server, screen capture on GNOME); in the README, an example of the model, effort (`modelSettings`), subagent model and permission mode settings the Claude Code rule assumes, and a table of what each tool gets.

## v1.3.2 (2026-12-20)

- `release-template`: when the default branch only takes pull requests and one pull request is the whole release, the CHANGELOG entry goes in that pull request and the tag follows the merge; several pull requests in one release keep a CHANGELOG pull request of their own.

## v1.3.1 (2026-12-20)

- `sem_migracao.py` skips a path that a literal `_exclude` entry covers: copier never sends nor deletes it, so a migration would have nothing to do. Entries with Jinja still count.
- `update-docs-repo`, the Atualizar do Parent repo steps in `bootstrap/README.md` and the root README: a conflict between `GERADO_INI` and `GERADO_FIM` is in a generated index and is not merged by hand (keep either side); after the merge, `indices.py` regenerates the indices and `indices.py --check` exits 0 before the commit.

## v1.3.0 (2026-12-20)

- `nao_sobe.py --arvore [REV ...]` scans the whole tree of each commit (`-` reads the commits from stdin), not a diff, for a public repo: format patterns in the script (Slack ID with a U, C, D, G, W, T, B, S, F or E prefix and at least one digit, Jira key, 12-digit AWS account, `.local` and `.internal` hosts, private IPv4) and, with `--padroes-arquivo`, named patterns kept out of the repo (one regex per line). Known examples pass (technical names such as `SHA-256` and `CVE-2024-1234` included), a line ending with `nao-sobe: ok` is skipped, and the output never repeats the matched content or a named pattern; a match in a file path prints the path. Binary files are not read, only their paths. git output is read as bytes, so a lone carriage return no longer breaks the scan. The Promotion mode (`--lineage ... main..HEAD`) is unchanged.
- ai-stack runs that scan on every pushed commit, not only the tip: before each push (`.githooks/pre-push`, turned on with `git config core.hooksPath .githooks`, reading `~/.config/ai-stack/nao-sobe.txt`) and in CI on branch push and pull request (`.github/workflows/nao-sobe.yml`, full clone, reading the `NAO_SOBE` secret). Both fail closed without the named patterns: the hook refuses the push unless `NAO_SOBE_SO_FORMATO=1`, and a push fails in CI without the secret; a pull request from a fork, which gets no secret, runs the format layer with a warning. Neither reaches a child repo.
- `install.sh` pins RTK: the installer at the commit of tag `v0.45.0`, run with `RTK_VERSION=v0.45.0`, which checks the binary's SHA-256 against the release's `checksums.txt`. `run_installer` takes the installer's environment as extra `VAR=value` arguments.
- Template updates go to a tag (`copier update --vcs-ref vX.Y.Z`, the latest from `git ls-remote --tags --sort=-v:refname`), never `HEAD`, after reading the parent repo's `git diff <current tag>..<new tag>` (`copier.yml`, `_tasks`, `_migrations`, `bootstrap/scripts/`: `--trust` runs that code), with `Diff do Parent revisado: vA..vB` in the commit body. In `bootstrap/README.md` (Atualizar do Parent repo) and the `update-docs-repo` skill.
- The template's `.gitattributes` sets `* text=auto eol=lf` and `*.ps1 text eol=crlf`, and ai-stack's root gets `* text=auto eol=lf`. A repo with files already committed in CRLF: `git add --renormalize .` once after the update. `bootstrap/README.md` has a WSL section (clone under `~/git/`, not `/mnt/c`); Windows is not tested yet, only Linux.
- The Org layer example in `bootstrap/README.md` names a generic optional guide (`painel-interno.md`).

## v1.2.0 (2026-12-20)

- `bootstrap/README.md` names the `bootstrap/kiro/` folder only when the repo has Kiro (the `drop` answer). A Template repo born without Kiro passes its own `bootstrap/README.md` to its children as it is.
- `obrigatorias.py` exits 0 in a Docs repo (no `copier.yml`) instead of failing; `sem_migracao.py` no longer asks for a migration when a file `X` becomes `X.jinja`, since the child gets it at the same path.
- `install.sh` warns when `--kiro` (or `--only kiro`) runs in a repo without `kiro/`: only the Kiro CLI is installed.
- `new-docs-repo` runs `indices.py` when the `drop` left out an indexed Document; `LINEAGE.md` says a `Never promote` item must not match another item's text.
- A team with an Override of `bootstrap/README.md` gets the new text as a merge, as with any inherited file.

## v1.1.0 (2026-12-19)

- A Template repo can declare its Org layer in `bootstrap/org-layer.txt`, one `required <path>` or `optional <path>` per line: `install.sh` installs those rules for everyone, without the personal rules question, and warns when a required one is missing. Rules of the Org layer go in `bootstrap/cursor/rules/`. Why a plain text file: `docs/adr/0002-org-layer-file.md`.
- New `drop` choice `personal-rules`: a repo born from ai-stack can leave out the owner's personal rules.
- `obrigatorias.py`, run by `release-template` in a Template repo, fails when a `required` piece is also an `_exclude` line of `copier.yml`. A Template repo that requires one of the personal rules must Override its `copier.yml` to remove that line.
- Matt Pocock's skills are pinned to a commit and the skills CLI to 1.9.0; `/update-stack` reports a newer commit and updates with `add` at that commit.

## v1.0.0 (2026-12-19)

- The docs template is a copier template: `copier copy` from ai-stack makes a Template repo (`kind: template`) or a Docs repo (`kind: docs`), asking name, purpose, Document language and the pieces to leave out; `LINEAGE.md` records the parent repo.
- Every generated repo carries the stack under `bootstrap/` and `install.sh` at its root; `install.sh` finds the tool folders by convention and its manifest records which repo each file came from.
- Skills `new-docs-repo`, `update-docs-repo` (with `status`) and `release-template`; scripts `nao_sobe.py` (Promotion guard) and `sem_migracao.py` (rename check).
- `install.sh` offers copier 9.19.1 (`uv tool install`, or `pipx`).
