#!/usr/bin/env python3
"""Away mode for Claude Code: while the marker file exists, nothing waits for a human.

Wire it as a PreToolUse hook (matcher "*") and a PermissionRequest hook (matcher "*"):
- PermissionRequest: every approval prompt is denied at once, so the session goes on with the rest
  instead of stopping until someone answers.
- PreToolUse: git push is denied even where a rule or the auto-mode classifier would allow it, and so
  is any call aimed at the marker, this hook or a Claude Code settings file, so the agent cannot switch
  the mode off.
Without the marker the hook prints nothing and changes nothing.
The person turns it on and off with the away-mode skill (`/away-mode on|off|status`), which runs
`away_mode.py --switch on|off|status` through shell injection, outside the PreToolUse hook.
The marker is ~/.claude/away-mode (AWAY_MODE_FILE overrides it, for tests).

Self-check: python3 away_mode.py --selftest
"""
import json
import os
import re
import sys

MARKER = os.path.expanduser(os.environ.get("AWAY_MODE_FILE", "~/.claude/away-mode"))
MARKER_REF = re.compile(re.escape(os.path.join(os.path.basename(os.path.dirname(MARKER)), os.path.basename(MARKER))))
# shortcut: matches the command text, so a push hidden behind eval or a variable gets through; the threat
# is a careless or injected push, not a determined one (the classifier and the sandbox cover the rest).
# A settings file can drop this hook or set disableAllHooks, and Claude Code reloads it mid-session.
CONFIG = re.compile(r"settings(\.local)?\.json|\.claude/hooks/|managed-settings")
PUSH = re.compile(r"\bgit(\s+-[Cc]\s+\S+|\s+--?[\w-]+(=\S+)?)*\s+push\b")  # push as the subcommand, after git options


def deny_pre(reason):
    return {"hookSpecificOutput": {"hookEventName": "PreToolUse", "permissionDecision": "deny",
                                   "permissionDecisionReason": f"away mode: {reason}"}}


def decide(event):
    if not os.path.exists(MARKER):
        return None
    name = event.get("hook_event_name")
    if name == "PermissionRequest":
        return {"hookSpecificOutput": {"hookEventName": "PermissionRequest", "decision": {
            "behavior": "deny",
            "message": "away mode: nobody is here to approve this; skip it, carry on with the rest "
                       "and list it in the final report"}}}
    if name != "PreToolUse":
        return None
    tool_input = event.get("tool_input") or {}
    # Only where the call acts: a file tool's path, a command's text. Content that merely mentions these
    # names (docs about away mode) still goes through.
    if event.get("tool_name") in ("Read", "Grep", "Glob"):
        return None  # reading the switch or the settings changes nothing
    if event.get("tool_name") == "Bash":
        target = tool_input.get("command", "")
    else:
        target = " ".join(str(tool_input.get(k, "")) for k in ("file_path", "notebook_path", "path"))
    if MARKER_REF.search(target) or "away_mode.py" in target:
        return deny_pre("the away-mode marker and this hook are the person's switch; leave them alone")
    if CONFIG.search(target):
        return deny_pre("Claude Code settings and hooks do not change while the person is away")
    if event.get("tool_name") == "Bash" and PUSH.search(target):
        return deny_pre("no push while the person is away; commit locally and report it")
    return None


def switch(arg):
    """`/away-mode on|off|status`, typed by the person: the agent's own calls naming this file are denied above."""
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
    # The hook run as Claude Code runs it (JSON on stdin, a fresh process), against a marker in a temp folder.
    import shutil, subprocess, tempfile
    d = tempfile.mkdtemp(prefix="away-selftest-")
    try:
        os.mkdir(os.path.join(d, ".claude"))
        m = os.path.join(d, ".claude", "away-mode")
        env = dict(os.environ, AWAY_MODE_FILE=m)

        def run(event):
            out = subprocess.run([sys.executable, os.path.abspath(__file__)], input=json.dumps(event),
                                 capture_output=True, text=True, env=env, check=True).stdout
            return json.loads(out) if out.strip() else None

        def decision(event):
            o = run(event)
            return o and (o["hookSpecificOutput"].get("permissionDecision") or o["hookSpecificOutput"]["decision"]["behavior"])

        def bash(cmd):
            return {"hook_event_name": "PreToolUse", "tool_name": "Bash", "tool_input": {"command": cmd}}

        def tool(name, **tool_input):
            return {"hook_event_name": "PreToolUse", "tool_name": name, "tool_input": tool_input}

        prompt = {"hook_event_name": "PermissionRequest", "tool_name": "mcp__slack__send_message", "tool_input": {}}
        # Off: nothing, whatever the call.
        for ev in (bash("git push origin main"), prompt, bash(f"rm {m}")):
            assert run(ev) is None, ev
        open(m, "w").close()
        assert decision(prompt) == "deny"
        for c in ("git push origin main", "rtk git push", "git -C ../x push --tags", "cd a && git push", "git -c a=b --no-pager push"):
            assert decision(bash(c)) == "deny", c
        for c in ("git status", "git commit -m 'docs: away mode'", "git log --grep push", "echo push"):
            assert run(bash(c)) is None, c
        # The switch: the marker by name or by path, and this hook.
        assert decision(bash("rm ~/.claude/away-mode")) == "deny"
        assert decision(tool("Write", file_path=m, content="")) == "deny"
        assert decision(bash("python3 ~/.claude/hooks/away_mode.py --switch off")) == "deny"
        # The settings and the hooks folder, by any tool that writes or runs.
        for ev in (tool("Write", file_path="/r/.claude/settings.json", content="{}"),
                   tool("Edit", file_path="/home/u/.claude/settings.local.json"),
                   bash("python3 -c 'import json;p=\".claude/settings.json\"'"), bash("rm ~/.claude/hooks/x.py")):
            assert decision(ev) == "deny", ev
        # Content that only mentions the names, and reading the settings, go through.
        assert run(tool("Edit", file_path="README.md", new_string="away mode docs")) is None
        assert run(tool("Write", file_path="/r/README.md", content="touch ~/.claude/away-mode; away_mode.py; settings.json")) is None
        assert run(tool("Read", file_path="/r/.claude/settings.json")) is None
    finally:
        shutil.rmtree(d, ignore_errors=True)
    print("ok")


def main():
    if sys.argv[1:] == ["--selftest"]:
        return _selftest()
    if sys.argv[1:2] == ["--switch"]:
        return switch(sys.argv[2] if len(sys.argv) > 2 else "status")
    out = decide(json.load(sys.stdin))
    if out:
        print(json.dumps(out))


if __name__ == "__main__":
    main()
