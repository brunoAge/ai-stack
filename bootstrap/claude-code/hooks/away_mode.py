#!/usr/bin/env python3
"""Away mode for Claude Code: while the marker file exists, nothing waits for a human.

install.sh wires it in ~/.claude/settings.json on two events:
- PermissionRequest (matcher "*"): every approval prompt is denied at once, so the session goes on with
  the rest instead of stopping until someone answers.
- PreToolUse, only for a git push (the entry's `if` filter): denied even where a rule or auto mode allows
  it, since a push publishes the work before the person has seen it.
Without the marker the hook prints nothing and changes nothing. The person turns it on and off with the
away-mode skill (`/away-mode on|off|status`), which runs `away_mode.py --switch on|off|status`.

Self-check: python3 away_mode.py --selftest
"""
import json
import os
import re
import sys

MARKER = os.path.expanduser(os.environ.get("AWAY_MODE_FILE", "~/.claude/away-mode"))
# The `if` filter is coarse (any command with "git" and, later, "push"), so the push is looked for here, with
# each quoted text cut out first: a commit message about a push is not a push, and a quoted path has spaces.
# shortcut: a push inside quotes (`sh -c '...'`), behind a variable, an alias or a script file gets through;
# it guards against a careless call, and branch protection on the remote is what stops a determined one.
QUOTED = re.compile(r"'[^']*'|\"[^\"]*\"")
PUSH = re.compile(r"\bgit(\s+-[Cc]\s+\S+|\s+--?[\w-]+(=\S+)?)*\s+push(?![\w-])")


def decide(event):
    if not os.path.exists(MARKER):
        return None
    if event.get("hook_event_name") == "PermissionRequest":
        return {"hookSpecificOutput": {"hookEventName": "PermissionRequest", "decision": {
            "behavior": "deny",
            "message": "away mode: nobody is here to approve this; skip it, carry on with the rest "
                       "and list it in the final report"}}}
    if PUSH.search(QUOTED.sub("Q", str((event.get("tool_input") or {}).get("command", "")))):
        return {"hookSpecificOutput": {
            "hookEventName": "PreToolUse", "permissionDecision": "deny",
            "permissionDecisionReason": "away mode: no push while the person is away; commit locally and report it"}}
    return None


def switch(arg):
    if arg == "on":
        os.makedirs(os.path.dirname(MARKER), exist_ok=True)
        open(MARKER, "a").close()
    elif arg == "off" and os.path.exists(MARKER):
        os.remove(MARKER)
    elif arg not in ("off", "status"):
        sys.exit(f"usage: away_mode.py --switch on|off|status (got {arg!r})")
    print(f"away mode: {'ON' if os.path.exists(MARKER) else 'off'} ({MARKER})")
    git_dir = os.popen("git rev-parse --git-dir 2>/dev/null").read().strip()
    print(f"worktree: {'yes' if '/worktrees/' in git_dir else 'no' if git_dir else 'not a git repo'}")


def _selftest():
    global MARKER
    import tempfile
    with tempfile.TemporaryDirectory() as tmp:
        MARKER = os.path.join(tmp, "away-mode")
        prompt = {"hook_event_name": "PermissionRequest", "tool_name": "Bash", "tool_input": {"command": "ls"}}

        def bash(command):
            return decide({"hook_event_name": "PreToolUse", "tool_name": "Bash", "tool_input": {"command": command}})

        assert decide(prompt) is None and bash("git push") is None
        switch("on")
        assert decide(prompt)["hookSpecificOutput"]["decision"]["behavior"] == "deny"
        for command in ("git push", "git add . && git push origin main", "git -C /x push", "rtk git -c a=b push",
                        "git --no-pager push --force", "sudo /usr/bin/git push", "git -C \"/my dir\" push"):
            assert bash(command)["hookSpecificOutput"]["permissionDecision"] == "deny", command
        for command in ("git status", "git -C /x commit -m 'fix git push'", "git stash push", "git push-notes"):
            assert bash(command) is None, command
        switch("off")
        assert decide(prompt) is None and bash("git push") is None
    print("away_mode: selftest OK")


def main():
    if sys.argv[1:2] == ["--selftest"]:
        _selftest()
    elif sys.argv[1:2] == ["--switch"]:
        switch(sys.argv[2] if len(sys.argv) > 2 else "status")
    else:
        out = decide(json.load(sys.stdin))
        if out:
            print(json.dumps(out))


if __name__ == "__main__":
    main()
