---
description: rm only inside Claude Code's temp folder goes without the rm guard's question; write the target so the hook can read it
---

# rm in the temp folder

The hook `~/.claude/hooks/rm-fora-do-temp.py` stays out of the way of an `rm` only when it can see that every target is inside Claude Code's temp folder: `/tmp/claude-<uid>/` on Linux (`$CLAUDE_CODE_TMPDIR/claude-<uid>/` when that variable is set), where the scratchpads of the session and of each subagent live, or inside a clean Claude Code worktree. Any other `rm` asks the user, in every permission mode. The hook reads the command text before it runs, so it cannot know a value that only exists at run time: an `rm` with such a target is refused, nothing in the command runs, and the reason says how to write it.

- Write the path literally, as your scratchpad path reads in the session's instructions (`rm -rf /tmp/claude-<uid>/<...>/scratchpad/x`), or set the variable to a literal value without spaces in the same command (`S=/tmp/claude-<uid>/<...>/scratchpad; rm -rf "$S/x"`). An environment variable works too.
- Refused as a target: `$(...)`, backticks, `{a,b}`, a relative path after a `cd` in the same command, a `for` or `read` variable, a variable set from another variable, or one set by an earlier call (the shell keeps no state between calls). For a loop or `xargs`, list the paths first, then name them to `rm`.
- After a refusal, send the same `rm` with the paths written out, so the hook can check it. If a path cannot be written so (a `$` in the name), tell the user what to delete.
- A script or a text that mentions `rm` goes to a file with the Write tool or `cat > file <<'EOF'`. The hook does not read a script that runs: what it deletes outside the temp folder needs the user's ok like any other.
- Deleting outside the temp folder still needs the user's ok in the conversation first.
