---
name: new-docs-repo
description: Creates a new docs repo with copier from its parent repo (ai-stack or a Template repo), or as a Sibling of an existing docs repo, and records its lineage. Use when the user asks to create, start or copy a docs repo or a Template repo.
---

# New docs repo

Terms (Parent repo, Template repo, Docs repo, Sibling, Team layer, Document language) are in ai-stack's `GLOSSARY.md` and in the repo's `CONTEXT.md`. Everything stays on this machine: create a remote or push only when the user asks for it in so many words (where the repo lives, and who sees it, is the owner's call). Why copier and the tree: ai-stack's `docs/adr/0001-docs-tree-with-copier.md`.

## 1. Ask

One question at a time, in the user's language:

1. "Child of which template, or Sibling of which repo?" A child takes a parent repo: ai-stack (`https://github.com/brunoAge/ai-stack.git` or a local checkout) or a Template repo (URL or path). A Sibling takes the path of an existing docs repo: its parent repo is the `_src_path` of its `.copier-answers.yml`, and its answers are the Sibling's answers.
2. Only when the parent repo is ai-stack: kind, `template` (a Template repo, parent repo of other repos) or `docs` (a Docs repo).
3. Repo name, purpose (one sentence), Document language (`pt-BR`, `en`, `es`...; a Sibling keeps the other's unless the user says otherwise).
4. Docs repo only (a Template repo keeps these as placeholders for its children): the team that owns it, its owner (a name as it reads in a sentence), the issue tracker, the tracker's default project, the default card type (`Task` if the user has no preference), where the Publicação goes (or `nenhum`), and the shell (`bash` or `zsh`). They are the parent repo's questions `team`, `owner`, `tracker`, `tracker_project`, `tracker_type`, `publish_to` and `shell`, rendered into the inherited files, so those files stay equal to the parent repo's and take its updates without a merge.
5. Pieces to leave out: the choices of `drop` in the parent repo's `copier.yml` (with `_subdirectory`, the root one). None is a fine answer. When the parent repo has a `bootstrap/org-layer.txt`, say which of its Org layer pieces are `required` (they stay; no choice) and which `optional`.
6. Destination folder: missing or empty.

Done when every answer is known and the destination is missing or empty.

## 2. Copy

1. `copier --version` prints 9.19.1. Missing or another version: the parent repo's `install.sh` installs the pinned one (`uv tool install copier==9.19.1`).
2. Run, adding `-d kind=<kind>` only for ai-stack, and `--trust` only when the parent repo is ai-stack or a Template repo born from it (its root has a `LINEAGE.md`, or it is ai-stack): `--trust` lets the template run its `_migrations` code on this machine ([copier security](https://copier.readthedocs.io/en/stable/configuring/#unsafe)), so it goes only to code from the tree:

   ```bash
   copier copy --trust --defaults -d project_name='<name>' -d purpose='<purpose>' -d language=<language> -d 'drop=[<pieces>]' <the Docs repo answers of step 1.4, each as -d key='value'> <parent repo> <destination>
   ```

   copier takes the parent repo's latest `v*` tag. A parent repo older than ai-stack v2.0.0 does not ask the step 1.4 questions: copier ignores those `-d`, and the values go in by hand at step 4. A parent repo without tags: stop and say it needs `release-template` first.
3. In the destination: `git init -b main`, `git add -A`, commit 1 as the pure copy, nothing else in it: `chore: copy <parent repo> <_commit from the answers file>`. A pure first commit makes every later diff show exactly what the team changed. When the repo has a `.githooks/` folder, turn its hooks on: `git config core.hooksPath .githooks`, since git never runs a clone's versioned hooks by itself. If `git config --get core.hooksPath` already prints another path (a hooks manager, a global setting), leave it and tell the user: replacing it would switch those hooks off.

Done when commit 1 exists and `git status` is clean.

## 3. Sibling only

1. Team layer of the other repo: render its parent repo with its answers into a temp folder (`copier copy --trust --defaults --vcs-ref <its _commit> --data-file <its answers file> <parent repo> <temp>`), then every file of the other repo, outside `.git/`, with no file at that path in the temp folder.
2. Copy those files once. In `LINEAGE.md`, set `Copied from` to the other repo (name and remote). Commit: `chore: copy the team layer of <other repo>`.

Done when the listed files are in and committed. Siblings never update each other after this.

## 4. Fill

- Template repo: skip this step. Its placeholders stay for the Docs repos born from it; the next step for it is `release-template` (tag `v1.0.0`).
- Docs repo: follow "Como usar este modelo" in its `README.md`. Ask the user each value `python3 bootstrap/scripts/indices.py --placeholders` lists; replace them; run the checks of "Como validar" in `AGENTS.md`. When `drop` left out a Document the parent's index lists (an optional piece of the Org layer), `indices.py --check` fails until `python3 bootstrap/scripts/indices.py` rewrites the index: run it before the checks. Commit with the user's ok: `docs: fill the template placeholders`.

## Close

Report the path, the parent repo and tag, the pieces left out, the commits, and the next steps: `bash install.sh` in the new repo to install its stack on this machine (on a machine that never chose its tools, it asks which ones; with no terminal it needs `--tools`), and a remote when the user wants one.
