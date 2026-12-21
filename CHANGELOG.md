# Changelog

Versions of ai-stack as the parent repo of Template repos and Docs repos (tags `vX.Y.Z`; `update-docs-repo` goes to the latest). Written by the `release-template` skill.

## v1.4.0 (2026-12-21)

Minor, not patch: `--padroes`, `--excecoes`, a repeatable `--lineage` with `--arvore` and the hook's config files are new, backward-compatible features; the new format patterns, the scan of commit objects and of every blob as text can fail a tree scan that passed before.

- `nao_sobe.py`, Promotion mode: an added line that starts with `++ ` no longer switches off the check for the rest of its file. The diff fails closed: it sets its own prefixes (`diff.noprefix` and the like no longer empty it), reads every file as text, unquotes paths with a tab or quote, checks the path of a new or renamed file, and exits 2 on a header it cannot read.
- `nao_sobe.py --arvore` format patterns: `e-mail`; `chave-aws` (AWS access key and unique IDs by prefix: `AKIA`, `ASIA`, `AIDA`, `AROA`...); `token`, by prefix and minimum length, also right after `_` or a URL escape (GitHub; Slack, `xoxe-` included; Atlassian `ATATT` and Bitbucket `ATBB`; GitLab; Google; Anthropic `sk-ant-`; OpenAI `sk-proj-`, `sk-svcacct-`, `sk-admin-` and the old key with its `T3BlbkFJ` marker); `chave-privada` (PEM and PGP headers). Passing as known examples: the `noreply@anthropic.com` trailer, GitHub's `users.noreply.github.com` commit address, RFC 2606 example domains, Claude Code's `@file.md` imports, `git@` of GitHub, GitLab and Bitbucket, AWS's `...EXAMPLE` keys and keys or tokens of only `X`. Measured on every blob of the three repos' histories: no match in ai-stack.
- `nao_sobe.py --arvore` scans more: every blob as text, from the git object (a `binary` or `-diff` attribute, also in `.git/info/attributes`, a NUL byte, read as a space, UTF-16 and a symlink's target no longer take a file out); the commit object (author, committer, message) and an annotated tag's (name, tagger, message); text after NFKC and without zero-width characters. The copyright holder of the root `LICENSE` passes where it appears whole, so the owner's commits need no exception. The `nao-sobe: ok` marker frees only what a format pattern finds, never a name. Blob findings are cached across commits (the whole history in about 4 s instead of 21).
- `nao_sobe.py --arvore` takes `--lineage` (repeatable, also in the Promotion mode), summing every item of each `Never promote` list, named `<folder>/LINEAGE.md:<line>` in the output; each item is a regex. A `LINEAGE.md` that is missing, unreadable or has an empty list exits 2, and so does a list that would lose items (a line without indent in the middle, an item without its regex in backticks). `--padroes` prints the named list, one regex per line. `--excecoes <file>`, for a private repo that runs the scan in its pipeline: a versioned file of path globs, each followed by the pattern names it exempts (none: all).
- ai-stack's `.githooks/pre-push` builds the named list from the `LINEAGE.md` paths in `~/.config/ai-stack/nao-sobe-lineages.txt`, plus `~/.config/ai-stack/nao-sobe-extra.txt` when present, and refuses the push when one is missing (`NAO_SOBE_SO_FORMATO=1` runs the format layer only); without the paths file it reads `~/.config/ai-stack/nao-sobe.txt` as before. It leaves out only the commits already on the remote being pushed to (not on any remote), and scans a pushed annotated tag. After a clean scan, when the list changed, it updates the secret `NAO_SOBE` with `gh secret set -R github.com/<owner/repo>` (list on stdin, without `GH_REPO` or `GH_HOST`), only on a repo listed in `~/.config/ai-stack/nao-sobe-repos.txt`; the URL is parsed with users, ports, case and query strings, and an unread URL or unlisted repo warns without printing the URL. The hash is recorded, mode 600, only after gh succeeds; a gh failure warns and the push goes on.
- CI (`nao-sobe.yml`) scans tag pushes too, and its fallback for a new branch, a tag or a force push scans the commits after `v1.3.2`.
- New workflow `tests.yml`: the template scripts' tests, the pre-push hook's test (real pushes to bare repos, a fake `gh`) and `check.sh` on every branch push and pull request, read-only, no secret. `check.sh` asks shellcheck for warnings only and also checks the hook; a pipefail race in `install.sh` (`grep -q` at the end of a pipe) is fixed.
- `install.sh` (for the repo it lives in, not the working directory), `new-docs-repo` (after `git init`) and `update-docs-repo` (at the end) run `git config core.hooksPath .githooks` in a repo with `.githooks/`, and leave another `core.hooksPath` as it is, with a warning.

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
