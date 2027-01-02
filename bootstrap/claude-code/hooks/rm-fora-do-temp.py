#!/usr/bin/env python3
"""Claude Code PreToolUse hook (Bash): asks before an `rm` outside Claude Code's temp folder.

An `rm` whose every target is inside Claude Code's temp folder (where the session and subagent
scratchpads live) gets no decision from this hook, so Claude Code's own permission check applies as
usual; any other `rm` gets "ask", in every permission mode (auto mode included). A target the hook
cannot resolve gets "deny" with how to write it: Claude reads the reason and sends the command again
with a path the hook can see, so the person is asked only about a real deletion, and sees its path.
The hook never approves anything.

The temp folder is the one Claude Code uses: `$CLAUDE_CODE_TMPDIR/claude-<uid>/` when that variable
is set, else `/tmp/claude-<uid>/` on macOS and `<os.tmpdir()>/claude-<uid>/` on Linux (TMPDIR, TMP,
TEMP, else /tmp), as https://code.claude.com/docs/en/env-vars says for CLAUDE_CODE_TMPDIR. The hook
runs with Claude Code's environment, so it sees the same variables.

The hook reads the command text before it runs, so it knows only what the text says. A variable in
a target resolves when the same command sets it first to a literal value (`S=/tmp/claude-1000/x;
rm -rf "$S"`, `export S=...`) or when it is in the environment; a value with `$`, a command
substitution, a loop variable (`for f in`) or whitespace (the shell may split it into several
targets) stays unresolved. A command word that is a variable resolves the same way (`RM=rm; $RM x`). The
script of `bash -c`, `sh -c`, `zsh -c` and `eval`, and a command in backticks, are read as commands too.

A Claude Code worktree (`<repo>/.claude/worktrees/<name>`) also passes, only when its `git status`
is empty (nothing uncommitted, no untracked file) and it is not locked (`git worktree lock`): its
commits stay on its branch, so only uncommitted work could be lost. A dirty or locked worktree, or a
folder that is not a worktree, asks.

A relative target is read from the session's working folder (`cwd` in the hook input); after a
`cd`, `pushd` or `popd` earlier in the same command, the folder is unknown, so a relative target is
unresolved.

Paths are compared as the system will resolve them: the folder a target sits in goes through its
symlinks (`T/link/x`, with `T/link` pointing outside, asks), and so does the whole target when it
ends in `/` or has a glob (`T/link/`, `T/link/*`); removing the link itself (`T/link`) passes. A
target with brace expansion (`T/{a,../etc}`) is unresolved, and a glob right in the temp folder
(`T/*`, every session's scratchpad) asks.

A command run through a wrapper is read as the command it runs: the shell keywords (`then`, `do`,
`!`, `{`...), `sudo`, `doas`, `pkexec`, `env`, `command`, `builtin`, `exec`, `nohup`, `setsid`, `time`,
`nice`, `ionice`, `timeout`, `stdbuf`, `noglob`, `xargs`, `busybox` and `rtk`, with their own options
and option arguments (`sudo -u root rm`, `timeout 5 rm`, `xargs -I{} rm {}`) skipped. So are the RTK
subcommands that run a command (`rtk proxy rm`, `rtk run -c 'rm x'`). `xargs rm` is read as an rm
without a target, so it is unresolved.

The body of a heredoc with a quoted delimiter (`<<'EOF'`) is text, not commands, in the forms where
nothing can run it on the way: `cat` or `tee` with its output in a file (`cat > x <<'EOF'`), `python`, `git` and `gh`
(`git commit -F - <<'EOF'`). Any other heredoc is read as commands, and so is every one after it.

Not covered: an rm that another program starts (`find -exec rm`, a script file, also one the same
command writes and runs, a shell function or alias), a command word the hook cannot resolve (`$(echo rm) x`, a variable from an earlier call), and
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
    "command": set(), "builtin": set(), "nohup": set(), "setsid": set(), "noglob": set(), "busybox": set(), "rtk": {"--shell"},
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
RTK_RUNS = {"proxy", "bypass", "run", "err", "test", "summary"}  # rtk proxy COMMAND
SHELLS = {"bash", "sh", "zsh", "dash", "ksh"}
HEREDOC = re.compile(r"(?<!<)<<(?P<dash>-?)[ \t]*(?P<q>['\"])(?P<end>\w+)(?P=q)(?![^\s;&|<>()])(?P<tail>[^\n]*)\n")
TO_FILE = re.compile(r"(?:^|\s)1?>[>|]?\s*(?![>|&\s]|/dev/(?!null\b))\S")
# Kept: quoted text, an escaped character, a # inside a word. Dropped: a joined line, a comment.
TIDY = re.compile(r"""('[^']*'|"(?:\\.|[^"\\])*"|\\[^\n]|(?<=[^\s;&|(])\#)|\\\n|\#[^\n]*""", re.S)


class Unseen(str):
    """A target the hook cannot resolve from the text: Claude can write it so the hook can."""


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
            if name == "rtk" and w.startswith("--command="):
                return ["eval", w[len("--command="):]]
            if w.startswith("-") and len(w) > 1:
                i += 2 if w in takes else 1
            elif "=" in w and name == "env" or w in RTK_RUNS and name == "rtk":  # env VAR=value
                i += 1
            elif left:
                left, i = left - 1, i + 1
            else:
                break
        words = words[i:]
        if name == "rtk" and words and any(map(str.isspace, words[0])):  # rtk run -c 'rm x'
            return ["eval", *words]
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


def tokens(command: str) -> list:
    """The words and separators in the text; raises ValueError on unbalanced quotes."""
    lex = shlex.shlex(TIDY.sub(lambda m: m[1] or "", command), posix=True, punctuation_chars=";&|()\n")
    lex.whitespace, lex.whitespace_split, lex.commenters = " \t\r", True, ""
    return list(lex)


def segments(command: str) -> list:
    """The simple commands in the text; `;`, `&&`, `|` and newlines inside quotes do not split."""
    try:
        words = tokens(command)
    except ValueError:  # unbalanced quotes: the raw split asks more, never less
        return [seg.split() for seg in SEP.split(TIDY.sub(lambda m: m[1] or "", command))]
    segs, current = [], []
    for tk in words:
        if tk and all(c in ";&|()\n" for c in tk):
            segs.append(current)
            current = []
        else:
            current.append(tk)
    return segs + [current]


def only_text(head: str, tail: str) -> bool:
    """True when the heredoc opened between `head` and `tail` goes to a file, to python, git or gh."""
    if "<<" in head + tail or any(c in tail for c in "|(`"):
        return False
    try:
        words, _ = tokens(head + " <<"), tokens(tail)
    except ValueError:
        return False  # inside a quoted string, or a quote or a \ after it moves the start of the body
    if words[-1:] != ["<<"]:
        return False  # inside a comment
    start = max((i + 1 for i, w in enumerate(words) if w and all(c in ";&|()\n" for c in w)), default=0)
    if start and words[start - 1][-1] in "()":
        return False
    words = strip_wrappers(words[start:])
    name = os.path.basename(words[0]) if words else ""
    if name in ("cat", "tee"):  # to a file: on the screen, a pipe or a $(...) around it could run it
        return bool(TO_FILE.search(" ".join(words[1:]) + " " + re.split("[;&]", tail)[0]))
    return name in ("git", "gh", "python", "python3")


def drop_text(command: str) -> str:
    """The command without the bodies of its heredocs that are only text, up to the first one that may not be."""
    out = ""
    while m := HEREDOC.search(command):
        end = re.compile(rf"^{chr(9) + '*' if m['dash'] else ''}{m['end']}$", re.M).search(command, m.end())
        if not end or not only_text(out + command[:m.start()], m["tail"]):
            break
        out, command = out + command[:m.start()] + m["tail"], command[end.end():]
    return out + command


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
            outside.append(Unseen("(rm without a target)"))
        for a in args:
            # A value with whitespace stays unresolved: unquoted, the shell splits it into several targets.
            a = VAR.sub(lambda m: next((v for v in [env.get(m.group(1) or m.group(2))] if v is not None and not any(c.isspace() for c in v)), m.group(0)), a)
            if any(c in a for c in "$`"):
                outside.append(Unseen(a))
                continue
            if "{" in a and ("," in a or ".." in a):  # brace expansion: the words it makes are not in the text
                outside.append(Unseen(a))
                continue
            if a.startswith("~"):
                outside.append(a)
                continue
            if moved and not a.startswith("/"):
                outside.append(Unseen(a))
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
    # A cheap filter on the raw text, with the quotes and backslashes the shell drops (`\rm`, `"rm"`, `r''m`, a joined line)
    # taken out first; segments() does the real parsing.
    if "rm" not in re.sub(r"\\\n|[\\'\"]", "", command):
        return
    outside = targets_outside(drop_text(command), data.get("cwd") or os.getcwd())
    unseen = [t for t in outside if isinstance(t, Unseen)]
    if outside:
        print(json.dumps({"hookSpecificOutput": {
            "hookEventName": "PreToolUse",
            "permissionDecision": "deny" if unseen else "ask",
            "permissionDecisionReason": (
                "rm guard: nothing ran, because the hook cannot see what this rm deletes: " + ", ".join(unseen[:5])
                + ". Send the command again with each target as a literal absolute path, or with the variable set to a"
                f" literal path earlier in the same command without spaces (S={TEMP}<...>; rm -rf \"$S/x\"). For a loop or xargs, list"
                " the paths first, then name them to rm. If the text only mentions rm, write it to a file with the Write"
                " tool. Keep the deletion in an rm the hook can read; outside the temp folder it asks the user."
                " If the path cannot be written so, tell the user what to delete."
                if unseen else "rm outside " + TEMP + ": " + ", ".join(outside[:5])),
        }}))


def _selftest() -> None:
    # Its own temp folder, fresh: with the real one, a HOME inside it (a sandboxed run) made $HOME/x count as inside.
    import contextlib, io, shutil, tempfile
    global TEMP, TEMP_REAL
    if not TEMP:  # native Windows: _checks() needs POSIX paths, and all the hook promises there is no decision
        with contextlib.redirect_stdout(io.StringIO()) as out:
            main()
        assert out.getvalue() == ""
        print("ok (native Windows: the hook decides nothing)")
        return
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
    for rtk in ("rtk rm /etc/x", "rtk proxy rm /etc/x", "rtk bypass --skip-env rm /etc/x", "rtk run rm /etc/x", "rtk err rm /etc/x", "rtk test rm /etc/x",
                "rtk summary rm /etc/x", "rtk proxy sudo rm /etc/x", "sudo rtk proxy rm /etc/x", "rtk proxy bash -c 'rm /etc/x'", "rtk run -c 'ls; rm /etc/x'",
                "rtk run --shell zsh -c 'rm /etc/x'", "rtk err --shell sh 'rm /etc/x'", "rtk err 'rm -rf' /etc/x",
                "rtk run -c 'A=1 rm /etc/x'", "rtk err 'S=/etc; rm $S/x'", "rtk run --command='rm /etc/x'", "rtk run --command 'rm /etc/x'"):
        assert targets_outside(rtk, c) == ["/etc/x"], rtk
    assert targets_outside("rtk run -c 'rm /home/x/env'", c) == ["/home/x/env"]  # not the wrapper env
    for rtk in (f"rtk proxy rm -rf '{t}a b'", "rtk proxy grep 'x; rm y' f", "rtk proxy git commit -m 'rm y'", "rtk grep proxy rm", "rtk test cargo test", "sudo test -f rm", "proxy rm x", "sudo 'x; rm y'"):
        assert targets_outside(rtk, c) == [], rtk
    for joined in ("sudo \\\n  rm /etc/x", "bash -c \\\n 'rm /etc/x'", "r\\\nm /etc/x"):
        assert targets_outside(joined, c) == ["/etc/x"], joined
    for quoted in (r"\rm -rf /etc/x", '"rm" -rf /etc/x', "'rm' -rf /etc/x", "r''m -rf /etc/x"):
        assert targets_outside(quoted, c) == ["/etc/x"], quoted
    E, R = "<<'EOF'", "rm -rf /etc/x"
    for text in (f"cat > x.sh {E}\n{R}\nEOF", 'tee -a x.sh <<"EOF" >/dev/null\nrm "$X"\n\nEOF\nls', f"python3 - {E}\nrm $x\nEOF", f"cat {E} >x && bash x\n{R}\nEOF",
                 "cd /x && cat >>a.md <<-'EOF'\n\tit's `rm x`\n\tEOF", f'git commit -m "$(cat {E}\nfix: {R}\nEOF\n)"', f"cat >x {E}\nEOF",
                 f"gh pr create -F - {E}\n{R}\nEOF", f"git commit -F - {E}\n{R}\nEOF", f"# don't\nA=$(pwd); cat >x {E}\n{R}\nEOF\ncat >y {E}\n{R}\nEOF"):
        assert targets_outside(drop_text(text), c) == [], text
    # What a shell would run, however the heredoc gets to it, and the rm after a body that is text.
    for run in (f"bash {E}\n{R}\nEOF", f"ssh host {E}\n{R}\nEOF", f"cat {E} | bash\n{R}\nEOF", f"sudo -s {E}\n{R}\nEOF", f"cat {E} | ./run.sh h\n{R}\nEOF",
                f'bash -c "$(cat {E}\n{R}\nEOF\n)"', f'bash -c \\\n "$(cat {E}\n{R}\nEOF\n)"', f"source <(cat {E}\n{R}\nEOF\n)", f". <(cat {E}\n{R}\nEOF\n)",
                f"./run.sh h {E}\n{R}\nEOF", f"cat <<EOF\n$({R})\nEOF", f"cat >a <<<'EOF'\n{R}\nEOF", f"cat >a {E}\nrm b\nEOF\n{R}",
                f"cat >a {E}\na\nEOF\n{R}\ncat >b {E}\nb\nEOF", f"{{ cat {E}\n{R}\nEOF\n}} | bash", f"( cat {E}\n{R}\nEOF\n) | sh", f'bash -c "$(\ncat {E}\n{R}\nEOF\n)"',
                f'bash -c "true && $(cat {E}\n{R}\nEOF\n)"', f'eval "true; $(cat {E}\n{R}\nEOF\n)"', f"bash <<A; cat >b {E}\n{R}\nA\nEOF", f"$(cat {E}\n{R}\nEOF\n)",
                f'./run.sh "$(git rev-parse HEAD)" {E}\n{R}\nEOF', f"docker exec -i $(cat id) /bin/ash {E}\n{R}\nEOF", f"./run.sh $(id) python3 {E}\n{R}\nEOF",
                f"cat {E} \\\n| bash\n{R}\nEOF", f"cat >a {E} \\\n| bash\n{R}\nEOF", f'git commit -m "about {E}"\n{R}\nEOF', f'echo "; cat >a {E}"\n{R}\nEOF', f"# cat >a {E}\n{R}\nEOF",
                f"cat > >(bash) {E}\n{R}\nEOF", f"{{ cat >&1 {E}\n{R}\nEOF\n}} | sh", f"{{ cat >/dev/stdout {E}\n{R}\nEOF\n}} | sh",
                f"{{ cat {E}; echo >b\n{R}\nEOF\n}} | sh", f"cat >a {E}\nx\n EOF\nEOF\n{R}", f"cat >a {E}\n{R}",
                f"cat {E} | ./run.sh > log\n{R}\nEOF", f"cat >a {E} \\\n&& {R}\nb\nEOF", f"cat >a {E}; y=$(\n{R}\n)\nb\nEOF", f"cat >a {E}; y=`\n{R}\n`\nb\nEOF",
                f'cat >a {E}; echo "\n"; {R}\nb\nEOF', f"cat >a {E}\n EOF\nit's\nEOF\n{R}\necho it's",
                f"{{ cat >>/dev/stdout {E}\n{R}\nEOF\n}} | sh", f"cat >a {E}x\nb\nEOFx\n{R}\nEOF", f"git status # then {E}\n{R}\nEOF"):
        assert "/etc/x" in " ".join(targets_outside(drop_text(run), c)), run
    # A comment ends at its line, a # inside a word starts none, and an escaped backslash joins nothing.
    for line in (f"git status # note\n{R}", f"echo a\\\\\n{R}", f"# x \\\n{R}", f"echo ${{x#y}}; {R}", f"curl h/#a && {R}", f"ls # don't\n{R}", f"echo $(date)#; {R}"):
        assert targets_outside(line, c) == ["/etc/x"], line
    assert targets_outside(f"ls # {R}\n# {R}", c) == []
    for unseen in ('rm "$D"', "rm `pwd`", "for f in a; do rm $f; done", "ls | xargs rm", "cd /x && rm y", f"rm {t}{{a,b}}"):
        assert all(isinstance(x, Unseen) for x in targets_outside(unseen, c)), unseen
    for seen in ("rm /etc/x", "rm ~/x", "rm x.txt", f"rm -rf {t}", f"rm -rf {t}*"):
        assert not any(isinstance(x, Unseen) for x in targets_outside(seen, c)), seen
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
