# Changelog

Versions of ai-stack as the parent repo of Template repos and Docs repos (tags `vX.Y.Z`; `update-docs-repo` goes to the latest). Written by the `release-template` skill.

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
