---
description: rm only inside Claude Code's temp folder goes without the rm guard's question; write the target so the hook can read it
---

# rm in the temp folder

The hook `~/.claude/hooks/rm-fora-do-temp.py` stays out of the way of an `rm` only when it can see that every target is inside Claude Code's temp folder: `/tmp/claude-<uid>/` on Linux (`$CLAUDE_CODE_TMPDIR/claude-<uid>/` when that variable is set), where the scratchpads of the session and of each subagent live, or inside a clean Claude Code worktree. Any other `rm` asks the user, in every permission mode. The hook reads the command text before it runs, so it cannot know a value that only exists at run time.

- Write the path literally, as your scratchpad path reads in the session's instructions (`rm -rf /tmp/claude-<uid>/<...>/scratchpad/x`), or set the variable to a literal value in the same command (`S=/tmp/claude-<uid>/<...>/scratchpad; rm -rf "$S/x"`). An environment variable works too.
- Do not use as a target `$(...)`, backticks, a `for` or `read` variable, or a variable set by an earlier call (the shell keeps no state between calls): the hook cannot resolve them, so it asks the user.
- Deleting outside the temp folder still needs the user's ok in the conversation first.
