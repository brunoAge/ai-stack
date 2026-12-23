# Docs repos form a tree of parent repos, kept in step by copier

## Context

The docs template used to be copied once (`cp -a`), after which the new repo never heard from ai-stack again. Fixes and new pieces (skills, scripts, rules) did not reach the repos already born, and an organization (a company template between ai-stack and its teams' repos) had no place for what all its teams share. Each repo also needs to keep what its team changed, and nothing private may travel back up.

## Decision

- A tree: ai-stack is the root; it gives birth to Template repos and to Docs repos; a Template repo gives birth to Docs repos. Each repo has exactly one Parent repo; a Docs repo is never one. Terms in [GLOSSARY.md](../../GLOSSARY.md#docs-repos).
- [copier](https://copier.readthedocs.io) 9.19.1, pinned, does the birth (`copier copy`) and the Template update (`copier update`, a 3-way merge that stops only where the team and the parent repo changed the same lines). Its answers file is the source of truth of the lineage; `LINEAGE.md` repeats it for people and holds `Copied from` and `Never promote`.
- Layout: the root `copier.yml` renders `templates/docs-repo/` (`.jinja` files) and asks `kind`. `kind: template` ships the template's own `copier.yml` and `.tmpl` files, which render one level down; `kind: docs` leaves them out and renders their `.jinja` twins now. The stack reaches every repo as `bootstrap/shared/`, `bootstrap/cursor/`, `bootstrap/claude-code/`, `bootstrap/kiro/` and `install.sh` through in-repo symlinks. ai-stack keeps those folders under `bootstrap/` too, not at its root as it first did: the repos below already had that name, so one path is right in every repo of the tree, in a text, in `org-layer.txt` and in `install.sh`, which no longer looks for the folder in two places.
- Updates go to the parent repo's latest `vX.Y.Z` tag. A rename or removal needs a `_migrations` entry (Python, for Windows) before the tag; `sem_migracao.py` enforces it and `release-template` runs it. Promotion is a pull request in the parent repo, checked by `nao_sobe.py`.

## Trade-offs

- copier becomes a prerequisite (Python, `uv`), and its exit code says nothing about conflicts: the skills look for `<<<<<<<` and `*.rej`, refuse a dirty tree and do the commits and tags copier does not.
- A rename in a parent repo costs a migration in each `copier.yml` on the way down, and a team's edit to a renamed file comes back as a conflict to resolve.
- The symlinks need git with symlink support where copier clones ai-stack (Windows: Developer Mode and `core.symlinks`), and the generated `install.sh` loses its executable bit (run it with `bash`).

## Alternatives rejected

- **Our own 3-way merge with `git apply`**: rebuilds what copier already does (old render, new render, merge, conflicts, migrations), with more code to test and no Windows story.
- **actions-template-sync** (a GitHub Action that opens pull requests from a template repo): GitHub only (a template hosted on Bitbucket is out), whole-repo sync without per-file 3-way merge or answers, and nothing for personal repos without CI.
- **cruft** (cookiecutter with update): one level of templates and cookiecutter's model; no conditional exclusion by answer, no migrations, and a template that is also a project (a Template repo) is awkward.
