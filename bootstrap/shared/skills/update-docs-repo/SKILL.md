---
name: update-docs-repo
description: Brings a docs repo or Template repo up to its parent repo's latest tag with copier, after reviewing the parent repo's diff (a Template update; it only moves down), or with `status` lists each file as inherited, override or team. Use when the user asks to update a docs repo from its template, or which files are inherited.
---

# Update docs repo

Run in the root of the repo to update. Answers file: `.copier-answers.org.yml` in a Template repo, `.copier-answers.yml` in a Docs repo; `_src_path` is the parent repo, `_commit` the version it is at. `--trust` only when the parent repo is ai-stack or a Template repo born from it. Nothing here commits without the owner's ok, and nothing pushes.

## Mode `status`

1. Render the parent repo at the recorded version into a temp folder:

   ```bash
   copier copy --trust --defaults --vcs-ref <_commit> --data-file <answers file> <_src_path> <temp>
   ```

2. Compare every file outside `.git/` (`git diff --no-index --name-status <temp> .` lists the changed and the missing ones). Each file is one of:
   - **inherited, same**: at the same path in `<temp>`, same bytes;
   - **inherited, changed** (an Override): at the same path, different bytes;
   - **inherited, removed by the team**: in `<temp>` only;
   - **team** (Team layer): no file at that path in `<temp>`.
3. Report the counts and the lists (the "same" list only as a count). Delete the temp folder.

Done when every file of the repo is in exactly one list.

## Mode update (default)

1. `git status --porcelain` is empty. Otherwise stop: copier refuses a dirty tree, and the owner commits or stashes first.
2. Pick the new tag: the parent repo's latest `vX.Y.Z`, the first line of

   ```bash
   git -c versionsort.suffix=- ls-remote --tags --sort=-v:refname <_src_path> 'v*' | grep -v '\^{}'
   ```

   (version order, so `v1.10.0` comes before `v1.9.0`; `versionsort.suffix=-` puts a `v2.0.0-rc1` before its `v2.0.0`; the `grep` drops the peeled `^{}` lines of annotated tags). Never `HEAD` or a branch: a tag is a released version, past the tests and the migration check, and its commit becomes the base of the next 3-way merge. Same tag as `_commit`: nothing to do, stop.
3. Check the tag is on the parent repo's main, then review its diff before running it. With a clone of the parent repo: `python3 bootstrap/scripts/tag_na_main.py --clone <clone> --src <_src_path> <new tag>`. It completes a shallow clone, runs `git fetch --force --tags` (without `--force`, a tag moved on the remote makes the fetch fail and the check read the old local tag), compares the clone's tag with `git ls-remote <_src_path>` now, checks `git merge-base --is-ancestor` against `origin/main`, and prints the tag's commit. A non-zero exit stops here: the tag points outside the protected main (a branch nobody reviewed), git hosts often let anyone with write access create or move a tag, and `--trust` would run that commit's code on this machine. A repo older than ai-stack v2.0.0 has no such script: run the same steps by hand, each exit code checked. Then, in the same clone, `git diff <_commit>..<new tag>`, with the owner, reading `copier.yml` (`_tasks`, `_migrations`) and `bootstrap/scripts/` (in ai-stack: `copier.yml` and `templates/docs-repo/`) closely, since `--trust` runs that code on this machine as this user. The parent repo's `CHANGELOG.md` summarizes; only the diff shows the code. Stop if the owner does not ok it.
4. Run, at the commit step 3 printed, not the tag name, so a tag moved after the check changes nothing (Template repo: add `--answers-file .copier-answers.org.yml`):

   ```bash
   copier update --trust --defaults --vcs-ref <commit printed by step 3>
   ```

   copier records the tag's name in `_commit` (its `git describe` of a tagged commit), so the next update starts from the tag as usual (tested with copier 9.19.1).

   It runs the parent repo's `_migrations` for the versions in between. A question the new tag asks and the answers file lacks stops copier (`Question "<name>" is required`, or a validator message): ask the owner each value and run again with `-d <name>='<value>'` per question; copier records it in the answers file. From ai-stack v2.0.0 those are the short facts of a Docs repo (`team`, `owner`, `tracker`, `tracker_project`, `tracker_type`, `publish_to`, `shell`): take each value from what the repo's own files say today, where the team replaced the placeholder, and confirm it with the owner. The same `-d`, with the same tag as `_commit`, changes an answer later. Exit 0 does not mean no conflict: copier writes the conflict into the file and still succeeds ([updating](https://copier.readthedocs.io/en/stable/updating/)).
5. Conflicts: `git grep -n '^<<<<<<< '` and any `*.rej` in `git status --porcelain`.

   First, the files a migration moved: `git show ':1:<file>'` prints nothing, and the old path is in the parent repo's `_migrations` (`D` in `git status`). Copier finds nothing at the new path in the old version, so it merges with an empty base and marks every difference, even in a file the team never edited: there the `before updating` side is only the parent repo's old text, and keeping it loses the new one. Render the old version once (mode `status`, step 1, with the `_commit` that `git show HEAD:<answers file>` prints) and merge each of them again from its old path:

   ```bash
   git show ':2:<file>' > '<file>'
   git show ':3:<file>' > '<temp>/theirs'
   git merge-file '<file>' '<temp>/<old path>' '<temp>/theirs'
   ```

   The team's edits stay and the parent repo's changes come in. Delete the temp folder.

   Then each conflict left is a place where the team and the parent repo changed the same lines of an Override: show both sides and resolve with the owner, keeping the team's intent. A conflict between the `GERADO_INI` and `GERADO_FIM` markers is in a generated index: do not merge it by hand; keep either side, delete the `<<<<<<<`, `=======` and `>>>>>>>` lines, and step 6 rewrites the block. Done when neither search finds anything.
6. Regenerate the indices: `python3 bootstrap/scripts/indices.py`, then `python3 bootstrap/scripts/indices.py --check` exits 0. The parent repo ships the README index empty, so a document that came in is not listed until `indices.py` writes it from the files actually present.
7. Show `git diff --stat` and the diff, with the old and new `_commit`. Commit only after the owner's ok: `chore: update from <parent repo> <old> to <new>`, with the body line `Diff do Parent revisado: <old>..<new>`, so the history shows someone read the code that came in (the same line at every level of the tree; the repo's `bootstrap/README.md`, Atualizar do Parent repo).
8. Template repo: its Docs repos get the change only after its own `release-template` and their own update.
9. When the repo has a `.githooks/` folder, turn its hooks on: `git config core.hooksPath .githooks`, since git never runs a clone's versioned hooks by itself. If `git config --get core.hooksPath` already prints another path (a hooks manager, a global setting), leave it and tell the user: replacing it would switch those hooks off. This covers a clone made before the update brought the folder.

A file the team removed may come back when the parent repo changed it: ask the owner, remove it again if they say so, and note it in the commit.

Done when the commit exists, or the owner said no and `git status` shows the uncommitted update for them to decide.
