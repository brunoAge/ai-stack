# Changelog

Versions of ai-stack as the parent repo of Template repos and Docs repos (tags `vX.Y.Z`; `update-docs-repo` goes to the latest). Written by the `release-template` skill.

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
