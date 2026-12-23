# Template source: do not copy this folder by hand

This folder is the source of the docs template that ai-stack's root [`copier.yml`](../../copier.yml) renders. It is not a docs repo: the placeholders between angle brackets and the `{{ ... }}` of the answers, the `.jinja` and `.tmpl` files, `{{ _copier_conf.answers_file }}.jinja` and the `bootstrap/shared`, `bootstrap/cursor`, `bootstrap/claude-code`, `bootstrap/kiro` and `install.sh` symlinks only make sense after copier runs. Create a repo with the `new-docs-repo` skill or `copier copy --trust`, as the root [README](../../README.md#docs-repos) says; why it works this way: [ADR 0001](../../docs/adr/0001-docs-tree-with-copier.md).

What each special file is for:

- `.jinja` files render when ai-stack makes a repo; `.tmpl` files wait one level, for a Template repo to render into its children (copier renders only its own suffix).
- `{{ _copier_conf.answers_file }}.jinja` and `.copier-answers.yml.tmpl` become the answers file, copier's record of the parent repo, version and answers.
- `LINEAGE.md.jinja` and `LINEAGE.md.tmpl` become `LINEAGE.md`, the same lineage for people, plus `Copied from` and `Never promote`.
- `bootstrap/README.md.jinja` and `bootstrap/README.md.tmpl` become `bootstrap/README.md`; they are twins only so `bootstrap/kiro/` is named when the repo has it (the `drop` answer), and `check.sh` keeps them equal below the first line. A Template repo born without Kiro gets no `.tmpl`: its children inherit its `bootstrap/README.md` as it is.
- A file with the short facts of a Docs repo (`AGENTS.md`, `README.md`, `CONTEXT.md`, `docs/agents/*.md`, `guias/README.md` and five `patterns/*.md`) has its text in `<file>.tmpl` and a one-line `<file>.jinja` beside it that includes it: one copy of the text for both levels. ai-stack renders the `.jinja` with the new repo's answers (a Template repo's answers leave the placeholders as they are); a Template repo keeps the `.tmpl` and renders it for each Docs repo born from it, whose copier asks the same questions. Edit the `.tmpl`. Why answers and not placeholders: a placeholder the team replaced by hand made the file an Override, and each Template update a merge in it.
- `copier.yml` here becomes the Template repo's own questions.

This file stays here: the root `copier.yml` leaves it out of every generated repo.
