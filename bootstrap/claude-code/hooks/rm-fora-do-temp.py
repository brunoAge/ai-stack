#!/usr/bin/env python3
"""Claude Code PreToolUse hook (Bash): asks before an `rm` outside Claude Code's temp folder.

An `rm` whose every target is inside Claude Code's temp folder (where the session and subagent
scratchpads live) gets no decision from this hook, so Claude Code's own permission check applies as
usual; any other `rm`, or a target the hook cannot resolve, gets "ask", in every permission mode
(auto mode included). The hook never approves anything.

The temp folder is the one Claude Code uses: `$CLAUDE_CODE_TMPDIR/claude-<uid>/` when that variable
is set, else `/tmp/claude-<uid>/` on macOS and `<os.tmpdir()>/claude-<uid>/` on Linux (TMPDIR, TMP,
TEMP, else /tmp), as https://code.claude.com/docs/en/env-vars says for CLAUDE_CODE_TMPDIR. The hook
runs with Claude Code's environment, so it sees the same variables.

The hook reads the command text before it runs, so it knows only what the text says. A variable in
a target resolves when the same command sets it first to a literal value (`S=/tmp/claude-1000/x;
rm -rf "$S"`, `export S=...`) or when it is in the environment; a value with `$`, a command
substitution, a loop variable (`for f in`) or whitespace (the shell may split it into several
targets) still asks. A command word that is a variable resolves the same way (`RM=rm; $RM x`). The
script of `bash -c`, `sh -c`, `zsh -c` and `eval`, and a command in backticks, are read as commands too.

A Claude Code worktree (`<repo>/.claude/worktrees/<name>`) also passes, only when its `git status`
is empty (nothing uncommitted, no untracked file) and it is not locked (`git worktree lock`): its
commits stay on its branch, so only uncommitted work could be lost. A dirty or locked worktree, or a
folder that is not a worktree, asks.

A relative target is read from the session's working folder (`cwd` in the hook input); after a
`cd`, `pushd` or `popd` earlier in the same command, the folder is unknown, so a relative target asks.

Paths are compared as the system will resolve them: the folder a target sits in goes through its
symlinks (`T/link/x`, with `T/link` pointing outside, asks), and so does the whole target when it
ends in `/` or has a glob (`T/link/`, `T/link/*`); removing the link itself (`T/link`) passes. A
target with brace expansion (`T/{a,../etc}`) asks, and so does a glob right in the temp folder
(`T/*`, every session's scratchpad).

A command run through a wrapper is read as the command it runs: the shell keywords (`then`, `do`,
`!`, `{`...), `sudo`, `doas`, `pkexec`, `env`, `command`, `builtin`, `exec`, `nohup`, `setsid`, `time`,
`nice`, `ionice`, `timeout`, `stdbuf`, `noglob`, `xargs`, `busybox` and `rtk`, with their own options
and option arguments (`sudo -u root rm`, `timeout 5 rm`, `xargs -I{} rm {}`) skipped. `xargs rm` is
read as an rm without a target, so it asks.

Not covered: an rm that another program starts (`find -exec rm`, a script file, a shell function or
alias), a command word the hook cannot resolve (`$(echo rm) x`, a variable from an earlier call), and
other ways to delete (`find -delete`, `git clean`, `truncate`, `unlink`).

Linux, macOS and WSL. Self-check: python3 rm-fora-do-temp.py --selftest
"""
import json
import os
import re
import shlex
import subprocess
import sys


def temp_dir() -> str:
    base = os.environ.get("CLAUDE_CODE_TMPDIR")
    if not base:
        # Node's os.tmpdir() on Linux; Claude Code uses /tmp on macOS whatever TMPDIR says.
        env = os.environ.get("TMPDIR") or os.environ.get("TMP") or os.environ.get("TEMP")
        base = "/tmp" if sys.platform == "darwin" or not env else env
    return os.path.join(os.path.normpath(base), f"claude-{os.getuid()}") + "/"


TEMP = temp_dir() if os.name != "nt" else ""
TEMP_REAL = os.path.realpath(TEMP) + "/" if TEMP else ""  # macOS: /tmp is a link to /private/tmp
WORKTREE = re.compile(r"^(/.+/\.claude/worktrees/[^/*?\[]+)(?:/.*)?$")
SEP = re.compile(r"\|\||&&|[;|&\n()]")
ASSIGN = re.compile(r"^[A-Za-z_][A-Za-z0-9_]*=")
VAR = re.compile(r"\$(?:\{([A-Za-z_][A-Za-z0-9_]*)\}|([A-Za-z_][A-Za-z0-9_]*))")
REDIR = re.compile(r"^\d*(?:>>?|<|>&|&>)")
KEYWORDS = {"do", "then", "else", "elif", "if", "while", "until", "{", "!"}
# Wrapper: its options that take the next word as their argument. The wrappers Claude Code strips
# before matching a rule (timeout, nice, stdbuf, noglob...; https://code.claude.com/docs/en/permissions)
# plus the ones that run a command as another user or in place of the shell.
WRAPPERS = {
    "sudo": {"-u", "-g", "-h", "-p", "-C", "-D", "-r", "-t", "-U", "-T", "--user", "--group", "--host", "--prompt",
             "--close-from", "--chdir", "--role", "--type", "--other-user", "--command-timeout"},
    "doas": {"-u", "-C"},
    "pkexec": {"--user"},
    "env": {"-u", "-C", "-S", "--unset", "--chdir", "--split-string"},
    "command": set(), "builtin": set(), "nohup": set(), "setsid": set(), "noglob": set(), "busybox": set(), "rtk": set(),
    "exec": {"-a"},
    "time": {"-f", "-o", "--format", "--output"},
    "nice": {"-n", "--adjustment"},
    "ionice": {"-c", "-n", "-p", "-P", "-u", "--class", "--classdata"},
    "timeout": {"-s", "-k", "--signal", "--kill-after"},
    "stdbuf": {"-i", "-o", "-e", "--input", "--output", "--error"},
    "xargs": {"-a", "-d", "-E", "-I", "-L", "-n", "-P", "-s", "--arg-file", "--delimiter", "--eof", "--replace",
              "--max-lines", "--max-args", "--max-procs", "--max-chars", "--process-slot-var"},
}
POSITIONAL = {"timeout": 1}  # timeout DURATION COMMAND
SHELLS = {"bash", "sh", "zsh", "dash", "ksh"}


def strip_wrappers(words: list) -> list:
    """The words of the command a wrapper or keyword runs: `sudo -u root rm x` gives `rm x`."""
    while words:
        name = os.path.basename(words[0])
        if words[0] in KEYWORDS or "=" in words[0].split("/")[0]:
            words = words[1:]
            continue
        if name not in WRAPPERS:
            return words
        i, takes, left = 1, WRAPPERS[name], POSITIONAL.get(name, 0)
        while i < len(words):
            w = words[i]
            if w == "--":
                i += 1
                break
            if w.startswith("-") and len(w) > 1:
                i += 2 if w in takes else 1
            elif "=" in w and name == "env":  # env VAR=value
                i += 1
            elif left:
                left, i = left - 1, i + 1
            else:
                break
        words = words[i:]
    return words


def clean_worktree(path: str) -> bool:
    m = WORKTREE.match(path)
    if not m:
        return False
    root = m.group(1)
    if not os.path.lexists(root):
        return True  # nothing to lose
    if not os.path.isfile(os.path.join(root, ".git")):
        return False  # a folder that is not (or no longer) a worktree: unknown content
    try:
        st = subprocess.run(["git", "-C", root, "status", "--porcelain", "--untracked-files=all"],
                            capture_output=True, text=True, timeout=10)
        wl = subprocess.run(["git", "-C", root, "worktree", "list", "--porcelain"],
                            capture_output=True, text=True, timeout=10)
    except (OSError, subprocess.TimeoutExpired):
        return False
    if st.returncode or st.stdout.strip() or wl.returncode:
        return False
    for block in wl.stdout.split("\n\n"):
        lines = block.splitlines()
        if lines and os.path.realpath(lines[0].removeprefix("worktree ")) == os.path.realpath(root):
            return not any(line.startswith("locked") for line in lines)
    return False


def segments(command: str) -> list:
    """The simple commands in the text; `;`, `&&`, `|` and newlines inside quotes do not split."""
    lex = shlex.shlex(command, posix=True, punctuation_chars=";&|()\n")
    lex.whitespace, lex.whitespace_split = " \t\r", True
    try:
        tokens = list(lex)
    except ValueError:  # unbalanced quotes: the raw split asks more, never less
        return [seg.split() for seg in SEP.split(command)]
    segs, current = [], []
    for tk in tokens:
        if tk and all(c in ";&|()\n" for c in tk):
            segs.append(current)
            current = []
        else:
            current.append(tk)
    return segs + [current]


def targets_outside(command: str, cwd: str, moved: bool = False) -> list:
    # A command in backticks runs too; $(...) is split into its own segment by segments().
    outside = [x for inner in re.findall(r"`([^`]*)`", command) for x in targets_outside(inner, cwd, moved)]
    # shortcut: the hook sees Claude Code's environment; an export in the shell's rc file that changes a variable is not seen here
    env = {**os.environ, "HOME": os.path.expanduser("~"), "PWD": cwd}
    for words in segments(command):
        if words and words[0] in ("export", "local", "declare", "readonly"):
            words = words[1:]
        assigns = [w for w in words if ASSIGN.match(w)]
        if words and len(assigns) == len(words):  # assignments only: they hold for the segments after
            for w in assigns:
                name, value = w.split("=", 1)
                # shortcut: shlex already removed the quotes, so a literal '$x' looks like "$x"; when in doubt, ask
                if any(c in value for c in "$`") or value.startswith("~") or any(c.isspace() for c in value):
                    env.pop(name, None)
                else:
                    env[name] = value
            continue
        words = strip_wrappers(words)
        if words and "$" in words[0]:  # RM=rm; $RM x
            words = [VAR.sub(lambda m: env.get(m.group(1) or m.group(2), m.group(0)), words[0])] + words[1:]
        if words and os.path.basename(words[0]) in SHELLS:
            for i, w in enumerate(words[1:-1], 1):
                if w.startswith("-") and not w.startswith("--") and "c" in w:
                    outside += targets_outside(words[i + 1], cwd, moved)
                    break
            continue
        if words and words[0] == "eval":
            outside += targets_outside(" ".join(words[1:]), cwd, moved)
            continue
        if words and words[0] in ("cd", "pushd", "popd"):
            moved = True  # shortcut: the new folder is not followed, so relative targets ask from here on
            continue
        if not words or os.path.basename(words[0]) != "rm":
            continue
        args, skip = [], False
        for a in words[1:]:
            if skip or a.startswith("-"):
                skip = False
                continue
            if REDIR.match(a):  # 2>/dev/null, > log: a redirection, not a target
                skip = REDIR.fullmatch(a) is not None
                continue
            args.append(a)
        if not args:
            outside.append("(rm without a target)")
        for a in args:
            # A value with whitespace stays unresolved: unquoted, the shell splits it into several targets.
            a = VAR.sub(lambda m: next((v for v in [env.get(m.group(1) or m.group(2))] if v is not None and not any(c.isspace() for c in v)), m.group(0)), a)
            if any(c in a for c in "$`") or a.startswith("~"):
                outside.append(a)
                continue
            if "{" in a and ("," in a or ".." in a):  # brace expansion: the words it makes are not in the text
                outside.append(a)
                continue
            if moved and not a.startswith("/"):
                outside.append(a)
                continue
            raw = os.path.join(cwd, a)  # not normpath: `link/..` goes up from where the link points
            glob = any(c in a for c in "*?[")
            # rm follows the links in the folders above a target, and in the target when it ends in / or a glob expands it.
            if glob or a.endswith("/"):
                real = os.path.realpath(raw)
            else:
                real = os.path.normpath(os.path.join(os.path.realpath(os.path.dirname(raw)), os.path.basename(raw)))
            if (real + "/").startswith(TEMP_REAL) and real + "/" != TEMP_REAL and not (glob and os.path.dirname(real) + "/" == TEMP_REAL):
                continue
            if not clean_worktree(real):
                outside.append(a)
    return outside


def main() -> None:
    if not TEMP:
        return  # native Windows: no uid, and the paths are not POSIX
    data = json.load(sys.stdin)
    command = data.get("tool_input", {}).get("command", "")
    # A cheap filter on the raw text, with the quotes and backslashes the shell drops (`\rm`, `"rm"`, `r''m`)
    # taken out first; segments() does the real parsing.
    if "rm" not in re.sub(r"[\\'\"]", "", command):
        return
    outside = targets_outside(command, data.get("cwd") or os.getcwd())
    if outside:
        print(json.dumps({"hookSpecificOutput": {
            "hookEventName": "PreToolUse",
            "permissionDecision": "ask",
            "permissionDecisionReason": "rm outside " + TEMP + ": " + ", ".join(outside[:5]),
        }}))


def _selftest() -> None:
    # Its own temp folder, fresh: with the real one, a HOME inside it (a sandboxed run) made $HOME/x count as inside.
    import shutil, tempfile
    global TEMP, TEMP_REAL
    base = tempfile.mkdtemp(prefix="rm-selftest-")
    try:
        os.environ["CLAUDE_CODE_TMPDIR"] = base
        TEMP = temp_dir()
        TEMP_REAL = os.path.realpath(TEMP) + "/"
        _checks()
    finally:
        shutil.rmtree(base, ignore_errors=True)
    print("ok")


def _checks() -> None:
    t, c, home = TEMP, "/home/someone", os.path.expanduser("~")
    assert targets_outside(f"rm -rf {t}s/x/proto", c) == []
    assert targets_outside(f"cd /tmp && rm -f {t}a.txt", c) == []
    assert targets_outside(f"rm -rf {t}", c) == [t]
    assert targets_outside("rm x.txt", c) == ["x.txt"]
    assert targets_outside("rm x.txt", t + "s") == []
    assert targets_outside(f"rm {t}../etc/x", c) == [f"{t}../etc/x"]
    assert targets_outside('rm -rf "$D"', c) == ["$D"]
    assert targets_outside("ls && sudo rm /etc/hosts", c) == ["/etc/hosts"]
    assert targets_outside("git rm file", c) == []
    assert targets_outside("""echo '{"cmd":"S=/x; rm -rf /etc"}' | python3 h.py""", c) == []
    assert targets_outside(f"rm -f {t}a 2>/dev/null", c) == []
    assert targets_outside(f"rm -f {t}a > /tmp/log", c) == []
    assert targets_outside(f"rm -rf {t}a\nrm /etc/x", c) == ["/etc/x"]
    assert targets_outside(f'rm "{t}a', c) == [f'"{t}a']
    assert targets_outside(f'S={t}s/x; rm -rf "$S/proto" ${{S}}/y', c) == []
    assert targets_outside(f'export S={t}s && rm -f "$S"/a.txt', c) == []
    assert targets_outside('S=/etc; rm -rf "$S/x"', c) == ["/etc/x"]
    assert targets_outside(f'S={t}s; S=$(pwd); rm -rf "$S"', c) == ["$S"]
    assert targets_outside(f'rm -rf "$T" && T={t}x', c) == ["$T"]
    assert targets_outside("rm -v $HOME/x", c) == [home + "/x"]
    os.environ["_RM_SELFTEST"] = t + "s"
    assert targets_outside('rm -rf "$_RM_SELFTEST/x"', c) == []
    assert targets_outside('_RM_SELFTEST=$(pwd); rm -rf "$_RM_SELFTEST"', c) == ["$_RM_SELFTEST"]
    assert targets_outside('for f in a b; do rm "$f"; done', c) == ["$f"]
    assert targets_outside(f'D={t}a/../../../etc; rm -rf "$D"', c) == [f"{t}a/../../../etc"]
    assert targets_outside("echo rm", c) == []
    for nested in ("bash -c 'rm -rf /etc/x'", 'sh -c "rm -rf /etc/x"', "bash -lc 'ls; rm /etc/x'", "eval 'rm -rf /etc/x'",
                   "echo `rm -rf /etc/x`", "RM=rm; $RM -rf /etc/x"):
        assert targets_outside(nested, c) == ["/etc/x"], nested
    assert targets_outside(f'S="{t}a /etc"; rm -rf $S', c) == ["$S"]
    assert targets_outside(f"bash -c 'rm -rf {t}a'", c) == [] and targets_outside("bash script.sh", c) == []
    assert targets_outside(f"cd {t}s && rm -rf ../../../etc", c) == ["../../../etc"]
    assert targets_outside("pushd /etc && rm -rf x; popd", t + "s") == ["x"]
    assert targets_outside(f"cd /etc && rm -f {t}a", c) == []
    for wrapped in ("find . | xargs -0 rm", "xargs -r rm -f", "xargs -I{} rm {}", "env -i rm /etc/x"):
        assert targets_outside(wrapped, c) != [], wrapped
    for wrapped in ("sudo -u root rm -rf /etc/x", "nice rm /etc/x", "nice -n 5 rm /etc/x", "timeout 5 rm /etc/x",
                    "timeout -s KILL 5 rm /etc/x", "exec rm /etc/x", "doas rm /etc/x", "doas -u root rm /etc/x",
                    "busybox rm /etc/x", "stdbuf -oL rm /etc/x", "noglob rm /etc/x", "sudo -- rm /etc/x",
                    "env A=1 -u B rm /etc/x", "if rm /etc/x; then :; fi", "sudo nice -n 1 rm /etc/x"):
        assert targets_outside(wrapped, c) == ["/etc/x"], wrapped
    assert targets_outside(f"timeout 5 rm {t}a", c) == [] and targets_outside("sudo -l", c) == []
    for quoted in (r"\rm -rf /etc/x", '"rm" -rf /etc/x', "'rm' -rf /etc/x", "r''m -rf /etc/x"):
        assert targets_outside(quoted, c) == ["/etc/x"], quoted
    import tempfile
    os.makedirs(t, exist_ok=True)
    with tempfile.TemporaryDirectory(dir=t) as d:
        def g(*a):
            subprocess.run(["git", "-C", d, "-c", "user.name=t", "-c", "user.email=t", "-c", "commit.gpgsign=false", *a],
                           capture_output=True, check=True)
        g("init", "-q"); g("commit", "-q", "--allow-empty", "-m", "x")
        g("worktree", "add", "-q", ".claude/worktrees/clean"); g("worktree", "add", "-q", ".claude/worktrees/dirty")
        g("worktree", "add", "-q", ".claude/worktrees/locked"); g("worktree", "lock", ".claude/worktrees/locked")
        open(f"{d}/.claude/worktrees/dirty/new.txt", "w").close()
        w = f"{d}/.claude/worktrees"
        assert clean_worktree(f"{w}/clean") and clean_worktree(f"{w}/clean/sub/x")
        assert not clean_worktree(f"{w}/dirty") and not clean_worktree(f"{w}/locked")
        assert clean_worktree(f"{w}/gone") and not clean_worktree(w) and not clean_worktree(f"{w}/*")
        os.makedirs(f"{w}/loose")
        assert not clean_worktree(f"{w}/loose")
        os.symlink("/etc", f"{d}/link")
        for via in (f"{d}/link/", f"{d}/link/*", f"{d}/link/x", f"{d}/link/../x"):
            assert targets_outside(f"rm -rf {via}", c) == [via], via
        assert targets_outside(f"rm {d}/link", c) == []  # the link itself, not what it points to
        assert targets_outside(f"rm -rf {t}{{a,../etc}} {t}x/{{1..3}}", c) == [f"{t}{{a,../etc}}", f"{t}x/{{1..3}}"]
        assert targets_outside(f"rm -rf {t}*", c) == [f"{t}*"] and targets_outside(f"rm -rf {d}/*", c) == []
        g("worktree", "unlock", ".claude/worktrees/locked")


if __name__ == "__main__":
    _selftest() if sys.argv[1:] == ["--selftest"] else main()
