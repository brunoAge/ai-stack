# Changelog

Versions of ai-stack as the parent repo of Template repos and Docs repos (tags `vX.Y.Z`; `update-docs-repo` goes to the latest). Written by the `release-template` skill.

## v1.4.0 (2026-12-21)

Minor, not patch: `--padroes`, a repeatable `--lineage` with `--arvore` and the hook's paths file are new, backward-compatible features; the e-mail format can fail a tree scan that passed before.

- `nao_sobe.py`: an added line that starts with `++ ` (shown as `+++ ` in the diff) no longer switches off the Promotion check for the rest of its file; `+++ ` is a file header only before a file's first hunk.
- `nao_sobe.py --arvore` has an `e-mail` format pattern. Passing: the `noreply@anthropic.com` trailer, addresses at the domains RFC 2606 reserves for examples (`example.com`, `.invalid`, `.test`...), Claude Code's `@file.md` imports and the SSH user `git@` of GitHub, GitLab and Bitbucket.
- `nao_sobe.py --arvore` has three more format patterns: `chave-aws` (AWS access key and unique IDs by prefix: `AKIA`, `ASIA`, `AIDA`, `AROA`...; AWS's `...EXAMPLE` keys pass), `token` (GitHub, Slack, Atlassian and Bitbucket, GitLab, Google, Anthropic and OpenAI tokens, by prefix and minimum length, so a prefix quoted in text passes) and `chave-privada` (a `-----BEGIN ... PRIVATE KEY-----` header). On by default, measured on the whole history of this repo and of the two private repos that promote into it: no match here; there, only test fixtures and an incident record. `--excecoes <file>`, for a private repo that runs the same scan in its pipeline: a versioned file of path globs, each followed by the pattern names it exempts (none: all).
- `nao_sobe.py --arvore` takes `--lineage` (repeatable, also in the Promotion mode), summing every item of each `Never promote` list, named `<folder>/LINEAGE.md:<line>` in the output; each item is a regex, as in the Promotion mode. A `LINEAGE.md` that is missing, unreadable or has an empty list exits 2. `--padroes` prints the named list of `--lineage` and `--padroes-arquivo`, one regex per line.
- ai-stack's `.githooks/pre-push` builds the named list from the `LINEAGE.md` paths in `~/.config/ai-stack/nao-sobe-lineages.txt`, plus `~/.config/ai-stack/nao-sobe-extra.txt` when present, and refuses the push when one is missing (`NAO_SOBE_SO_FORMATO=1` runs the format layer only). Without the paths file it reads `~/.config/ai-stack/nao-sobe.txt` as before. After a clean scan, when the list changed, it updates the repo secret `NAO_SOBE` with `gh secret set` (list on stdin) and records its hash only after gh succeeds; a gh failure warns and the push goes on. CI's fallback for a new branch or a force push scans the commits after `v1.3.2`, and the `LICENSE` copyright line carries the `nao-sobe: ok` marker.
- New workflow `tests.yml`: the template scripts' tests, the pre-push hook's test and `check.sh` on every branch push and pull request, read-only, no secret. `check.sh` asks shellcheck for warnings only and also checks the hook; a pipefail race in `install.sh` (`grep -q` at the end of a pipe) is fixed.
- `install.sh`, `new-docs-repo` (after `git init`) and `update-docs-repo` (at the end) run `git config core.hooksPath .githooks` in a repo with `.githooks/`, and leave another `core.hooksPath` as it is, with a warning.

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
