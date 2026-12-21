---
name: release-template
description: Releases a new version of a template (ai-stack or a Template repo) — checks, rename check, CHANGELOG.md and the vX.Y.Z tag — so the repos born from it can update to it.
disable-model-invocation: true
---

# Release template

Run in the root of ai-stack or of a Template repo (it has a `copier.yml` at the root). Scripts: `bootstrap/scripts/` in a Template repo, `templates/docs-repo/bootstrap/scripts/` in ai-stack (below, `<scripts>`). Tag and commit only after the owner's ok; push only when asked. The tag is the release: `update-docs-repo` takes the parent repo's latest `vX.Y.Z`, so nothing reaches a child before this skill runs.

1. **Clean.** `git status --porcelain` is empty, and HEAD is the commit to release.
2. **Checks.** In a Template repo, `python3 bootstrap/scripts/conferir.py` (what its pre-commit hook runs: the tests, `sem_migracao.py`, `obrigatorias.py` and the rest); in ai-stack, `python3 -m unittest discover -s <scripts>` and `bash check.sh`. `obrigatorias.py` fails when a `required` piece of `bootstrap/org-layer.txt` is in an `_exclude` line of `copier.yml` (a `drop` choice would still remove it at a child's birth): Override `copier.yml` to remove that choice and line. Done when all pass.
3. **Rename check.** `python3 <scripts>/sem_migracao.py`. For each file it lists, add a `_migrations` entry (the format is in the comment above `_migrations` in `copier.yml`) to each `copier.yml` it names, with the new version as `version`, commit (`fix: add the migration for <old path>`), and run it again. Done when it exits 0.
4. **Version.** Last tag: `git describe --tags --abbrev=0 --match 'v*'` (none: `v1.0.0`). Propose the next one: major when step 3 added a migration or a file was removed, minor when files were added, patch otherwise. The owner decides.
5. **CHANGELOG.md.** Create it when missing (`# Changelog`). Below the title, add `## vX.Y.Z (YYYY-MM-DD)` with one line per change from `git log --oneline <last tag>..HEAD`, written for the owners of the repos born from this one. When files were renamed or removed, or migrations added, add `### Breaking` with each old path, its new path or "removed", and what a team with an Override of it must do: those are the changes that come back as conflicts in the children. Show it; commit after the ok: `docs(changelog): vX.Y.Z`.
6. **Tag.** `git tag -a vX.Y.Z -m "vX.Y.Z"` after the ok.

In every release:

- The block markers at the end of `AGENTS.md`, `CONTEXT.md` and `README.md` (`<!-- ORG_INI -->`, `<!-- ORG_FIM -->`, `<!-- TIME_INI -->`, `<!-- TIME_FIM -->`, in ai-stack and in each `.tmpl` of a Template repo) are frozen: never reword, move or rename them, and keep any explanation on a line of its own outside them. A child's block lives between them, so a changed marker line conflicts with every child's block on the next update.
- When this repo removes or renames a file its children have, or the parent's CHANGELOG Migration step for Template repos asks for a `_migrations` entry, put the entry in this repo's `copier.yml` in this release: copier runs only the migrations of the template a repo updates from, so a parent's entry never reaches this repo's children.

When the default branch only takes pull requests and one pull request is the whole release, run steps 2 to 5 on its branch, so the CHANGELOG entry goes in that same pull request, and step 6 on the default branch after the merge, on the merge commit. When several pull requests make one release, run the whole skill on the default branch after the last merge, with the CHANGELOG in a pull request of its own. Why: otherwise every release needs a second pull request only for the CHANGELOG, and the version and the list of changes are known only when every change is in.

Close with the tag, its CHANGELOG entry, and the next step for each child: `update-docs-repo` in it, once this tag is where its `_src_path` points (pushed, when that is a remote).
