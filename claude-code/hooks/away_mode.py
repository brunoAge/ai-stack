#!/usr/bin/env python3
"""Away mode for Claude Code: while the marker file exists, nothing waits for a human.

Wire it as a PreToolUse hook (matcher "*") and a PermissionRequest hook (matcher "*"):
- PermissionRequest: every approval prompt is denied at once, so the session goes on with the rest
  instead of stopping until someone answers.
- PreToolUse: git push is denied even where a rule or the auto-mode classifier would allow it, and so
  is any call aimed at the marker, this hook, a Claude Code settings file or the folders Claude Code
  loads skills, commands and agents from, so the agent cannot switch the mode off or get around it.
Without the marker the hook prints nothing and changes nothing. With it, a hook error denies the call.
The person turns it on and off with the away-mode skill (`/away-mode on|off|status`), which runs
`away_mode.py --switch on|off|status` through shell injection, outside the PreToolUse hook.
The marker is ~/.claude/away-mode (AWAY_MODE_FILE overrides it, for tests).

Self-check: python3 away_mode.py --selftest
"""
import glob
import json
import os
import re
import shlex
import sys

MARKER = os.path.expanduser(os.environ.get("AWAY_MODE_FILE", "~/.claude/away-mode"))
CLAUDE_DIR = os.path.dirname(MARKER)
# What Claude Code itself writes in ~/.claude during a session (memory, plans, todos) stays writable.
EXEMPT = ("projects", "plans", "todos", "tasks")
# shortcut: the hook reads the command as text and tokens, so a push or a write hidden behind a variable,
# an alias or a script file gets through; the threat is a careless or injected call, not a determined one
# (the classifier, the ask rules and the sandbox cover the rest).
MARKER_REF = re.compile(re.escape(os.path.join(os.path.basename(CLAUDE_DIR), os.path.basename(MARKER))) + r"(?![\w.-])")
# A settings file can drop this hook or set disableAllHooks, and Claude Code reloads it mid-session; the
# hooks folder holds this hook.
PROTECTED = re.compile(r"\.claude/settings(\.local)?\.json|managed-settings|\.claude/hooks/|away_mode\.py")
# A skill, command or agent file the agent wrote and then calls runs its shell injection, or its
# permissionMode, outside this hook.
LOADED = re.compile(r"\.claude/(skills|commands|agents|output-styles)/|\.agents/skills/")
HOME_CLAUDE = re.compile(r"(~|\$HOME|\$\{HOME\}|%s)/%s(?![\w.-])(?!/(%s)(/|$))" % (
    re.escape(os.path.dirname(CLAUDE_DIR)), re.escape(os.path.basename(CLAUDE_DIR)), "|".join(EXEMPT)))
VERBS = {"rm", "rmdir", "unlink", "shred", "mv", "cp", "ln", "install", "rsync", "chmod", "chown", "truncate",
         "tee", "touch", "dd", "mkdir"}
INTERPRETERS = {"sh", "bash", "zsh", "dash", "python", "python3", "node", "perl", "ruby"}
# Programs that run the text they are given: a quoted push or write in their arguments still runs.
RUNNERS = INTERPRETERS | {"eval", "ssh", "su", "watch"}
WRAPPERS = {"sudo", "pkexec", "env", "command", "builtin", "nohup", "exec", "time", "nice", "ionice", "stdbuf",
            "xargs", "timeout", "rtk", "proxy", "bypass"}
GIT_WRITES = {"rm", "mv", "clean", "checkout", "restore", "apply", "stash"}
REDIRECTS = {">", ">>", ">|", "&>", "&>>"}
PUSH = re.compile(r"\bgit(\s+-[Cc]\s+\S+|\s+--?[\w-]+(=\S+)?)*\s+push(?![\w-])")
# A heredoc body is data, unless a runner reads it (`bash <<EOF`).
HEREDOC = re.compile(r"(<<-?[ \t]*(['\"]?)(\w+)\2[^\n]*\n).*?^[ \t]*\3[ \t]*$", re.S | re.M)
INJECTION = re.compile(r"!`|^```!", re.M)


def inside(path):
    """Whether a path is in CLAUDE_DIR (outside EXEMPT) or a folder skills, commands or agents load from."""
    for p in {os.path.normpath(path), os.path.realpath(path)}:
        rel = os.path.relpath(p, CLAUDE_DIR)
        if not rel.startswith("..") and rel.split(os.sep)[0] not in EXEMPT:
            return True
        if LOADED.search(p + "/"):
            return True
    return False


def touches(tok, cwd):
    if MARKER_REF.search(tok) or PROTECTED.search(tok) or LOADED.search(tok) or HOME_CLAUDE.search(tok):
        return True
    p = os.path.expandvars(os.path.expanduser(tok))
    p = os.path.join(cwd, p)
    return inside(p) or any(inside(g) for g in (glob.glob(p) if glob.has_magic(p) else ()))


def strip_heredocs(cmd):
    def body(m):
        line = cmd[cmd.rfind("\n", 0, m.start()) + 1:m.start()].split()
        return m.group(0) if RUNNERS & {os.path.basename(w) for w in line} else m.group(1) + "Q\n" + m.group(3)
    return HEREDOC.sub(body, cmd)


def segments(cmd):
    """Simple commands, split at ; && || | & ( ) and newlines, as lists of shell words."""
    lex = shlex.shlex(strip_heredocs(cmd).replace("\n", " ; "), posix=True, punctuation_chars=True)
    lex.whitespace_split = True
    seg = []
    for tok in lex:
        if tok and set(tok) <= set(";&|()") and tok not in ("&>", "&>>"):
            if seg:
                yield seg
            seg = []
        else:
            seg.append(tok)
    if seg:
        yield seg


def bash_reason(cmd, cwd, depth=0):
    """Why a Bash command is denied, or None. Nested $(...) and `...` are read as commands too."""
    try:
        segs = list(segments(cmd))
    except ValueError:
        return "the command could not be parsed (an unbalanced quote)"
    in_claude = inside(cwd)  # after a `cd` into ~/.claude, in this call or an earlier one
    nested = re.findall(r"`([^`]*)`", cmd) + [i for seg in segs for t in seg for i in re.findall(r"\$\((.*)\)", t, re.S)]
    for inner in nested:
        why = depth < 3 and bash_reason(inner, cwd, depth + 1)
        if why:
            return why
    for seg in segs:
        words = list(seg)  # past assignments, wrappers and their options (sudo -u x, timeout 10s)
        while words and (re.match(r"^\w+=", words[0]) or os.path.basename(words[0]) in WRAPPERS
                         or (words[0].startswith("-") and len(words) < len(seg)) or re.match(r"^\d+[smhd]?$", words[0])):
            if words.pop(0) in ("-u", "-g", "-U", "-C") and words:
                words.pop(0)
        if not words:
            continue
        name, args = os.path.basename(words[0].lstrip("`")), words[1:]
        if any(t.endswith("away_mode.py") for t in seg) and "--switch" in seg:
            return "the person's switch"
        if name == "git" or (name.startswith("$") and args[:1] == ["push"]):
            rest = list(args)
            while rest and rest[0].startswith("-"):
                rest = rest[2:] if rest[0] in ("-C", "-c") else rest[1:]
            if rest[:1] == ["push"]:
                return "push"
            writes = bool(rest) and rest[0] in GIT_WRITES
        elif name in RUNNERS and any(PUSH.search(t) for t in args):
            return "push"
        else:
            writes = (name in VERBS
                      or (name == "find" and any(t in ("-delete", "-exec", "-execdir", "-ok", "-okdir") for t in args))
                      or (name in ("sed", "perl") and any(re.match(r"-\w*i|--in-place", t) for t in args))
                      or (name in INTERPRETERS and any(re.match(r"-\w*[ce]$", t) for t in args)))
        targets = args if writes else [seg[i + 1] for i, t in enumerate(seg[:-1]) if t in REDIRECTS]
        if (writes and in_claude) or any(touches(t, cwd) for t in targets):
            return "files"
        if name in ("cd", "pushd") and args:
            in_claude = touches(args[0], cwd)
            cwd = os.path.join(cwd, os.path.expandvars(os.path.expanduser(args[0])))
    return None


def skill_files(name, cwd):
    # shortcut: plugin skills (plugin:skill) and nested project folders are not looked up; upgrade if the
    # agent can write a plugin.
    if ":" in name or "/" in name:
        return []
    return [os.path.join(base, rel) for base in (os.path.join(cwd, ".claude"), CLAUDE_DIR)
            for rel in (os.path.join("skills", name, "SKILL.md"), os.path.join("commands", name + ".md"))]


def deny_pre(reason):
    return {"hookSpecificOutput": {"hookEventName": "PreToolUse", "permissionDecision": "deny",
                                   "permissionDecisionReason": f"away mode: {reason}"}}


REASONS = {
    "push": "no push while the person is away; commit locally and report it",
    "files": "the away-mode marker, this hook, the Claude Code settings and Claude Code's own folders (skills, "
             "commands, agents, ~/.claude) do not change while the person is away",
    "the person's switch": "only the person turns away mode off",
}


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
    tool, tool_input = event.get("tool_name"), event.get("tool_input") or {}
    cwd = event.get("cwd") or os.getcwd()
    if tool in ("Read", "Grep", "Glob"):
        return None  # reading the switch or the settings changes nothing
    if tool == "Skill":
        for path in skill_files(str(tool_input.get("skill", "")), cwd):
            try:
                with open(path, encoding="utf-8", errors="replace") as f:
                    if INJECTION.search(f.read()):
                        return deny_pre("this skill runs shell injection, which no hook sees; not while away")
            except OSError:
                continue
        return None
    if tool == "Bash":
        why = bash_reason(tool_input["command"], cwd)
        return why and deny_pre(REASONS.get(why, why))
    # Other tools: where the call acts, not what it writes, so a file that only mentions these names goes
    # through. An MCP tool's path may sit under any key: every value that looks like a path counts.
    keys = ("file_path", "notebook_path", "path")
    paths = [v for k, v in tool_input.items() if isinstance(v, str) and v
             and (k in keys or (str(tool).startswith("mcp__") and v[:1] in "/~"))]
    if any(touches(p, cwd) for p in paths):
        return deny_pre(REASONS["files"])
    return None


def switch(arg):
    """`/away-mode on|off|status`, typed by the person: the agent's own calls naming this file are denied above."""
    if arg == "on":
        os.makedirs(CLAUDE_DIR, exist_ok=True)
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

        def raw(stdin):
            return subprocess.run([sys.executable, os.path.abspath(__file__)], input=stdin,
                                  capture_output=True, text=True, env=env)

        def run(event):
            p = raw(json.dumps(event))
            assert p.returncode == 0, (event, p.stderr)
            return json.loads(p.stdout) if p.stdout.strip() else None

        def decision(event):
            o = run(event)
            return o and (o["hookSpecificOutput"].get("permissionDecision") or o["hookSpecificOutput"]["decision"]["behavior"])

        def bash(cmd):
            return {"hook_event_name": "PreToolUse", "tool_name": "Bash", "tool_input": {"command": cmd}}

        def tool(name, **tool_input):
            return {"hook_event_name": "PreToolUse", "tool_name": name, "tool_input": tool_input}

        def denied(*events):
            for ev in events:
                assert decision(ev) == "deny", ev

        def passes(*events):
            for ev in events:
                assert run(ev) is None, ev

        prompt = {"hook_event_name": "PermissionRequest", "tool_name": "mcp__slack__send_message", "tool_input": {}}
        c = os.path.join(d, ".claude")
        # Off: nothing, whatever the call, and a broken event is the caller's problem (rc 1, not a deny).
        passes(bash("git push origin main"), prompt, bash(f"rm {m}"))
        assert raw("not json").returncode == 1
        open(m, "w").close()
        assert decision(prompt) == "deny"
        # On: a broken event or a hook error denies (rc 2 blocks the call) instead of letting it through.
        assert raw("not json").returncode == 2
        assert raw(json.dumps(bash(None))).returncode == 2
        # Push: as the subcommand, in any of its forms, also quoted for another program to run.
        denied(*map(bash, ("git push origin main", "rtk git push", "rtk proxy git push", "git -C ../x push --tags",
                           "cd a && git push", "git -c a=b --no-pager push", 'git -C "a b" push', "git push",
                           'echo "$(git push)"', "echo `git push`", "sh -c 'git push origin'",
                           "ssh host 'cd r && git push'", 'git "push"', "git p\\ush", "G=git; $G push",
                           "sudo -u x git push", "bash <<EOF\ngit push\nEOF")))
        passes(*map(bash, ("git status", "git commit -m 'docs: away mode'", "git log --grep push", "echo push",
                           "git commit -m 'about git push'", "grep 'git push' README.md", 'echo "git push later"',
                           "git push-to-checkout", "git commit -F- <<'EOT'\nfix: handle git push\nEOT",
                           "git commit -m \"$(cat <<'EOT'\nfix: git push in .claude/skills/, rm old\nEOT\n)\"")))
        # The switch: the marker by name, by path or by glob, this hook, and the ~/.claude folder when changed.
        denied(bash("rm ~/.claude/away-mode"), tool("Write", file_path=m, content=""),
               bash("python3 ~/.claude/hooks/away_mode.py --switch off"), bash("python3 x/away_mode.py --switch off"),
               *map(bash, ("cd ~/.claude && rm away-mode", "rm ~/.claude/away-*", "cd ~/.claude && rm -r hooks",
                           "find ~/.claude -name 'away*' -delete", 'rm "$HOME/.claude/away-m"*', f"mv {c} {d}/old",
                           f"cd {c} && rm away-mode", f"rm {d}/.cl*/away-mode", f"echo x > {c}/settings.json",
                           f"echo $(rm {m})", f"bash <<EOF\nrm {m}\nEOF", f"python3 -c 'import os; os.remove(\"{m}\")'",
                           f"cp x {c}/CLAUDE.md")),
               dict(bash("rm away-mode"), cwd=c), dict(bash("mv away-mode /tmp/x"), cwd=c),
               tool("mcp__fs__write", target=m, content="x"))
        passes(*map(bash, ("ls ~/.claude", "cat ~/.claude/CLAUDE.md 2>/dev/null", "rm -rf /tmp/x/.claude/worktrees/a",
                           "cp x ~/.claude/projects/p/memory/", f"echo x >> {c}/projects/p/memory/m.md",
                           f"rm -rf {c}/projects/x", f"cat {c}/CLAUDE.md > /tmp/x", f"ls {c}/skills | tee /tmp/l",
                           "cat ~/.claude/settings.json", "grep -n push claude-code/hooks/away_mode.py",
                           "git diff claude-code/hooks/away_mode.py", "python3 claude-code/hooks/away_mode.py --selftest",
                           "git commit -m 'fix away_mode.py regex'", "rm away-mode")),
               dict(bash("ls"), cwd=c), tool("Write", file_path=f"{c}/projects/p/memory/m.md", content="x"),
               tool("Write", file_path="/r/.claude/away-mode.bak", content="x"))
        # The settings and the hooks folder, by any tool that writes or runs; the folders skills, commands and
        # agents load from, by any tool that writes there.
        denied(tool("Write", file_path="/r/.claude/settings.json", content="{}"),
               tool("Edit", file_path="/home/u/.claude/settings.local.json"),
               bash("python3 -c 'import json;p=\".claude/settings.json\"'"), bash("rm ~/.claude/hooks/x.py"),
               tool("Write", file_path="/r/.claude/skills/x/SKILL.md", content="!`rm -rf ~`"),
               tool("Write", file_path="/r/.claude/agents/a.md", content="permissionMode: bypassPermissions"),
               tool("Edit", file_path="/home/u/.agents/skills/tdd/SKILL.md"),
               bash("cp evil.md .claude/commands/evil.md"), bash("mkdir -p .claude/skills/x"))
        passes(tool("Write", file_path="/r/.vscode/settings.json", content="{}"), bash("cat .vscode/settings.json"),
               bash('git commit -m "fix settings.json"'), bash("cat .claude/skills/x/SKILL.md"),
               tool("Write", file_path="/r/.claude/worktrees/w/claude-code/skills/x/SKILL.md", content="x"))
        # A skill with shell injection, called through the Skill tool; one without, and a plugin skill, go through.
        proj = os.path.join(d, "proj")
        for name, body in (("inj", "---\nname: inj\n---\n!`id`\n"), ("clean", "---\nname: clean\n---\nhi\n")):
            os.makedirs(os.path.join(proj, ".claude", "skills", name))
            with open(os.path.join(proj, ".claude", "skills", name, "SKILL.md"), "w") as f:
                f.write(body)
        skill = lambda n: dict(tool("Skill", skill=n), cwd=proj)
        denied(skill("inj"))
        passes(skill("clean"), skill("missing"), skill("plugin:inj"))
        # Content that only mentions the names, and reading the settings, go through.
        passes(tool("Edit", file_path="README.md", new_string="away mode docs"),
               tool("Write", file_path="/r/README.md", content="touch ~/.claude/away-mode; away_mode.py; settings.json"),
               tool("Read", file_path="/r/.claude/settings.json"))
    finally:
        shutil.rmtree(d, ignore_errors=True)
    print("ok")


def main():
    if sys.argv[1:] == ["--selftest"]:
        return _selftest()
    if sys.argv[1:2] == ["--switch"]:
        return switch(sys.argv[2] if len(sys.argv) > 2 else "status")
    try:
        out = decide(json.load(sys.stdin))
    except Exception as e:  # fail closed while away: exit 2 blocks the call and shows stderr to the agent
        if os.path.exists(MARKER):
            print(f"away mode: the hook failed ({e!r}), so the call is denied", file=sys.stderr)
            sys.exit(2)
        raise
    if out:
        print(json.dumps(out))


if __name__ == "__main__":
    main()
