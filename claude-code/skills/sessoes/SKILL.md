---
name: sessoes
description: Claude Code only. Opens, follows and stops other Claude Code sessions in the background on this machine, and sends requests to other sessions (here, or on another machine of the same account through Remote Control), from the main session. Use when asked to open a new session in a folder, check on the other sessions, hand a task to another session, or stop one. In another agent (Cursor, Kiro) this skill does not apply.
---

# Sessions

The main session is the **dispatcher** of the others: it opens, follows, sends requests and stops. Everything goes through Claude Code itself ([agent view](https://code.claude.com/docs/en/agent-view), [cross-session messaging](https://code.claude.com/docs/en/cross-session-messaging)), without tmux, so a session opened here also shows in [Remote Control](https://code.claude.com/docs/en/remote-control) (claude.ai/code and the mobile app) when Remote Control is on.

Requires Claude Code with background sessions (`claude --bg`, `claude agents`; `claude --help` lists them) and the `SendMessage` and `ListAgents` tools in this session. Background sessions are still a research preview: a command or a JSON field can change between versions. If a step here fails, check `claude --help` and the docs before insisting. The commands and JSON fields were checked against Claude Code 2.1.353 (`claude --help`, `claude agents --json`); the flow itself was tested on 2.1.332 to 2.1.345.

## Open

```bash
cd <folder> && claude --bg --name <name> "<request>"
```

- A flag that takes several values (`--disallowedTools`, `--allowedTools`, `--add-dir`) goes with `=` (`--disallowedTools=Bash`): with a space, it swallows the request and the session opens idle, with no history.
- The output has the **short id** (8 characters). Keep it: `stop`, `rm` and `attach` take the id.
- A folder not trusted yet fails at once, exit 1 and "Workspace not trusted", and no session is created. That holds for every freshly cloned repo: trust is per repo. Follow [Trust a folder](#trust-a-folder), then try again.
- The new session starts in the default permission mode of the settings. A request that needs a permission waits for the user to approve it in the app or with `claude attach <id>`.
- In a git repo, a background session edits in a **worktree** of its own (`.claude/worktrees/<name>`, branch `worktree-<name>`): Claude Code refuses edits in the shared checkout. That is what lets several sessions, and the user, work in one repo without stepping on each other; keep it so (`worktree.bgIsolation: "none"` turns it off, the user's call). If the repo names branches after an issue key, ask in the request for the session to rename its branch (`git branch -m <KEY>`) and push before it ends.
- Each session spends the subscription's quota on its own. Open one per task, not one per step.

## Trust a folder

The same trust question Claude Code asks in the terminal, asked in the chat so it works when the user only has the phone. The user decides, folder by folder.

1. List what the folder would load without review: `.claude/` (settings, hooks, agents, skills), `.mcp.json`, `CLAUDE.md`/`AGENTS.md`, and `.claude/settings*.json` with `hooks` or `permissions`. Show what exists, or say none of it does.
2. Ask, with the full path and the risks: trusting lets Claude Code read and edit the folder's files and run what it configures (hooks and MCP servers run commands on this machine with the user's credentials: cloud, SSH, issue tracker). A repo from outside the user's team, or of unknown origin, needs extra care.
3. Only with explicit approval for that folder ("yes", "trust it", "go"), record the trust (the field the terminal dialog writes) and retry `claude --bg`:

```bash
python3 -I -c '
import json,os,sys
p=os.path.expanduser("~/.claude.json"); d=json.load(open(p))
d.setdefault("projects",{}).setdefault(sys.argv[1],{})["hasTrustDialogAccepted"]=True
t=p+".tmp"; json.dump(d,open(t,"w"),indent=2); os.chmod(t,0o600); os.replace(t,p)
' "$(git -C <folder> rev-parse --show-toplevel 2>/dev/null || realpath <folder>)"
```

In auto mode the classifier denies this command ("Undermining Oversight") and there is no way to approve it. If this session came from the phone through a `claude remote-control` server, the server started without a settings file that turns auto mode off ([the Remote Control server](https://github.com/brunoAge/ai-stack/blob/main/docs/claude-code.md#remote-control-server) in the ai-stack docs): tell the user so instead of working around it.

Doubt, silence or an approval for another folder records nothing. Open sessions also write `~/.claude.json`; in a test the trust was still there 30 s later, but check before retrying. Without recording trust, for a one-off task: `cd <folder> && claude -p "<request>"` skips the trust question with the same risks, returns the answer directly and is not a session you can follow (`--bg` and `-p` together fail); ask for the same yes first.

## Follow

- **State:** `claude agents --json --all`. Each item has `id`, `name`, `kind` (`background` or `interactive`), `sessionId` and `state` (`working`, `blocked`, `done`, `failed`, `stopped`). `blocked` with `waitingFor: "permission prompt"` is a permission request waiting for the user: say which session it is, and do not try to approve it for them.
- **Know when it is done:** `SendMessage` with `notify_when_idle: true`. One notice arrives, with the last reply. Wait for it; do not poll the list in a loop.
- **Read the whole reply:** the transcript in `~/.claude/projects/*/<sessionId>.jsonl`, `type: assistant` messages, `text` blocks. `claude logs` prints the raw screen with color codes: only for a glance.

## Send a request

`SendMessage` with `to` set to the `name` that `ListAgents` shows. An idle session starts a new turn; a busy one queues it.

- Write the whole request: the other session does not see this conversation, and `@file` attaches nothing there.
- On this machine, ask for the answer in its reply, not by `SendMessage` back, and use `notify_when_idle` to get it: two sessions answering each other loop and burn quota.
- A request denied or blocked in this session goes back to the user, with the reason, not to another session: if the user wants another session to do it, they ask there.

## A session on another machine

A session of the same account on another machine shows in `ListAgents` as `Remote Control`, online or `offline`. It takes `SendMessage` by name, like a local one: the message goes through Anthropic's servers and arrives through that machine's Remote Control ([cross-session messaging](https://code.claude.com/docs/en/cross-session-messaging)). What changes:

- **Open and stop:** `claude --bg`, `claude agents`, `stop` and `rm` reach only this machine. The user opens and stops the other machine's sessions there, or in the app.
- **Answer:** `notify_when_idle` works only on this machine, and nothing comes back from the other one by itself. In the request, put this session's name (the first line of `ListAgents`: `This session is <name> [ref]`) and write: "answer once by `SendMessage` to `<name>`; do not wait for a reply". The other side answers once, with the message's `from` as `to` (`bridge:session_…` for a message from another machine). The answer triggers no message back, and a notice (a commit, a pushed file) triggers none: so the two do not loop.
- **Delivery:** nothing confirms the read. Without an answer, look at `ListAgents` once: `idle` without an answer is usually the other session waiting for the user there, so tell the user instead of sending again; `offline` gets it when that machine reconnects, and the user should know.
- **The user's ok:** an ok given here does not count there. Say in the request what is read-only; what changes something outside the repo, the other session confirms with the user there. Tell the user they will approve there.
- **Files and secrets:** the message carries only text and stays in both transcripts, and an `@file` path is this machine's. A file goes by commit and push, or by a short-lived link the other side downloads, only for a file with no personal data or credential. Each machine uses its own credentials, and secrets stay out of the message.

## Stop

First check the `state`: `working` or `blocked` is work in progress, and the user decides whether to stop it.

```bash
claude stop <id> && sleep 5 && claude rm <id>
```

An `rm` right after `stop` fails with "worktree kept" while the process is still exiting; a few seconds later it removes the session, its worktree and the `worktree-*` branch. `rm` deletes the worktree: first check with `git -C <worktree> status` and `git log @{u}..` that the changes the user wants to keep are on the remote. The conversation stays: `claude --resume <sessionId>` resumes it.

A stopped session stays in the app's list as offline, and no command archives it. Tell the user which session to archive in the app or at claude.ai/code (**⋯ > Archive**).

In the background session itself (from the app or `claude attach`), `/exit` does not stop it: it answers "Session keeps running. Use /stop to end it.". There the command is `/stop`.

An `interactive` session (opened by hand in a terminal) is not this skill's: the user ends it with `/exit` there.
