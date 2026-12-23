# A Template repo declares its Org layer in a plain text file

## Context

A Template repo (one per organization, say) adds an Org layer to the stack: skills and rules every team of that organization uses. Some pieces a team must keep (a rule about the organization's time zone); others a team may leave out when its repo is born. `install.sh` has to know which rules are the organization's, so it installs them without the personal rules question (an organization's `horarios` is not the ai-stack owner's habit, even with the same name), and it should warn when a piece every team must keep has gone missing. `install.sh` is an Inherited file: every Template update merges into it ([0001](0001-docs-tree-with-copier.md)).

## Decision

- The Template repo lists its Org layer in `bootstrap/org-layer.txt`, one piece per line, `required <path>` or `optional <path>`, the path under `bootstrap/`; `#` starts a comment.
- `required`: the team cannot leave it out. It has no `drop` choice in the Template repo's `copier.yml`, and `install.sh` warns when it is missing. `optional`: the team chooses at birth, through a `drop` choice and an `_exclude` line in that `copier.yml`.
- A rule in the Org layer lives in `shared/rules/`, the one place `install.sh` copies rules from to every tool ([0003](0003-tools-chosen-per-machine.md)). A line that still names `cursor/rules/` or `cursor/skills/`, their place before, stops the run with the new path.
- Plain text, read line by line in bash: `install.sh` needs only bash, `curl` and `jq` (README, Quick start), so no YAML parser.
- `obrigatorias.py`, run by `release-template`, fails when a `required` path is also an `_exclude` line, such as one of the `drop` `personal-rules` lines every Template repo inherits.

## Consequences

- An organization adds a piece by adding a line, with no Override of `install.sh`, so Template updates of `install.sh` keep merging cleanly.
- A line `install.sh` cannot read stops the run before any write: a typo must not turn an organization's rule into a personal one.
- A Template repo that marks `required` a path ai-stack's `copier.yml` lets a team drop (one of the personal rules, say) must Override its `copier.yml` to remove that choice and line; the release check says so.
- The file is not a Document: `indices.py` does not index it.

## Alternatives rejected

- **Override `install.sh`** in each Template repo: every change to `install.sh` in ai-stack would come back as a conflict in every organization.
- **YAML or Markdown**: bash has no YAML parser, and `install.sh` must not need one. A `.md` under `bootstrap/` would be listed by `indices.py` in the README index as a Bootstrap Documento and checked like one (Etiqueta, placeholders).
- **copier questions only** (the `drop` answers): they say what a repo left out, not what is the organization's, and `install.sh` does not read the answers file; a `required` piece has no question at all.
