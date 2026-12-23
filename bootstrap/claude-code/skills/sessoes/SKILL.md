---
name: sessoes
description: Claude Code only. Opens, follows and stops other Claude Code sessions in the background on this machine, and sends requests to sessions here or on another machine of the same account through Remote Control. Use when asked to open a session in a folder, check on the other sessions, hand a task to one, or stop one.
---

# Sessions

The main session is the **dispatcher** of the others. Claude Code does the work: `claude --bg`, `claude agents --json --all`, `claude stop`, `claude rm`, `SendMessage` and `ListAgents`. How each works is in `claude --help`, [agent view](https://code.claude.com/docs/en/agent-view) and [cross-session messaging](https://code.claude.com/docs/en/cross-session-messaging); background sessions are a research preview, so check there when a step fails. This skill holds what they leave out: the user's say, and what testing showed (2.1.332 to 2.1.353).

## Open

```bash
cd <folder> && claude --bg --name <name> "<request>"
```

- Open one per task: each spends the subscription's quota on its own.
- The other session does not see this conversation: the request says the goal, the limits, and whether it may push. By default it works in a worktree of its own and commits and pushes that branch without asking; when the repo names branches after an issue key, ask it to rename the branch before that.
- A flag that takes several values goes with `=` (`--disallowedTools=Bash`): with a space it swallows the request, and the session opens idle.
- "Workspace not trusted" means no session was created: follow the next section, then try again.

## Trust a folder

The user decides, folder by folder, in the chat, so it works from the phone too.

1. List what the folder loads without review: `.claude/` (settings, hooks, agents, skills), `.mcp.json`, `CLAUDE.md`, `AGENTS.md`, also in subfolders. Say what exists, or that none does.
2. Ask, with the full path and the risk: Claude Code will read and edit the folder and run what it configures, with the user's credentials (cloud, SSH, issue tracker). Say so when the repo comes from outside the user's team or from an unknown origin.
3. Only after a yes for that folder, record it ([the documented field](https://code.claude.com/docs/en/permissions)) and open the session again. Doubt, silence or a yes for another folder records nothing.

```bash
python3 -I -c '
import json,os,sys
p=os.path.expanduser("~/.claude.json"); d=json.load(open(p))
d.setdefault("projects",{}).setdefault(sys.argv[1],{})["hasTrustDialogAccepted"]=True
t=p+".tmp"; json.dump(d,open(t,"w"),indent=2); os.chmod(t,0o600); os.replace(t,p)
' "$(git -C <folder> rev-parse --show-toplevel 2>/dev/null || realpath <folder>)"
```

For a linked worktree, the path to record is the main checkout's, not the worktree's.

In auto mode the classifier denies this command: tell the user, without retrying or reaching the same write another way. In a session opened from the phone, the cause is a `claude remote-control` server started without the settings that turn auto mode off ([how to](https://github.com/brunoAge/ai-stack/blob/main/docs/claude-code.md#remote-control-server)).

`claude -p` skips the trust question and runs what the folder configures: it needs the same yes for that folder first.

## Follow

- `blocked` waits for the user (`waitingFor` says on what): say which session it is and leave the answer to them.
- To know when one on this machine finishes, use `SendMessage` with `notify_when_idle: true`, once, instead of polling. Ask for the answer in that session's own reply, not by `SendMessage` back: two sessions answering each other loop.
- The notice may bring one line. The whole reply is in `~/.claude/projects/*/<sessionId>.jsonl` (`type: assistant`, `text` blocks).

## Another machine

Only messages reach it: the user opens and stops its sessions there or in the app.

- This session has to be connected to Remote Control before it sends, or the other one cannot answer.
- Leave `notify_when_idle` out: with it the whole call is refused, message included. End the request with: "answer once by `SendMessage` to `<this session's name>`; do not wait for a reply". Send nothing back to that answer.
- `idle` without an answer usually means it waits for its user there: tell the user instead of sending again.
- The user's ok given here does not count there. Say what is read-only, and tell the user that they approve the rest on that side.
- The message stays in both transcripts: keep secrets and personal data out. A file goes by commit and push, only if it holds neither.

## Stop

Look at its `state` first. `working` and `blocked` are work in progress: say what would be interrupted and wait for a yes, even when the user asked to stop it.

```bash
claude stop <id> && sleep 5 && claude rm <id>
```

Without the pause, `rm` fails with "worktree kept" while the process exits. When `rm` refuses because of changes or commits not pushed, show them to the user instead of discarding them. A stopped session stays in the app's list: tell the user which one to archive there (**⋯ > Archive**).

An `interactive` session, opened by hand in a terminal, is the user's to end.
