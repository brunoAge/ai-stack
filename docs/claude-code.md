# Claude Code: what to set up besides the install

What `install.sh` does not do for [Claude Code](https://code.claude.com/docs/en/overview), because it belongs to each person and machine: the login, your own `~/.claude/settings.json`, the permission mode a session starts in, and Remote Control. What the install does put in `~/.claude/`: [What changes in your HOME](../README.md#what-changes-in-your-home).

Installers, flags and settings change between versions. Where this guide and the official docs differ, follow the docs; the version each part was checked on is noted.

## Install and log in

1. The official procedure, [setup](https://code.claude.com/docs/en/setup) (`install.sh` runs it after a yes when `claude` is missing): `curl -fsSL https://claude.ai/install.sh | bash`.
2. Run `claude` once and log in. Remote Control and background sessions need a claude.ai account with a subscription, not an API key or a cloud provider.

## Settings

Your file is `~/.claude/settings.json` ([settings](https://code.claude.com/docs/en/settings)); `install.sh` only adds its hook entries and, on request, the [permission rules](../README.md#claude-code-permissions). The model and effort keys the workflow rule assumes are in the README ([Claude Code notes](../README.md#claude-code)). Two more that this guide relies on, and one that protects the machine:

| Key | Value | Why |
|---|---|---|
| `permissions.defaultMode` | `"default"` | Every session starts in manual mode ([Permission modes](#permission-modes)) |
| `remoteControlAtStartup` | `true` | Every interactive session connects to [Remote Control](https://code.claude.com/docs/en/remote-control) at start, so you can follow it and answer from the phone or claude.ai/code without typing `/remote-control` ([setting](https://code.claude.com/docs/en/settings-reference#remotecontrolatstartup)) |
| `env.CLAUDE_CODE_MAX_CONCURRENT_SUBAGENTS` | `"4"` | At most 4 subagents run at once in a session ([Subagents at once](#subagents-at-once)) |

An allow list is personal: add only the commands you run, and do not copy someone else's. Without RTK, file reads, `ls`, `grep` and the read-only forms of `git` already run without a prompt in your working directories ([read-only commands](https://code.claude.com/docs/en/permissions#read-only-commands)), with checks for flags that write (`git log --output=<file>`). With the RTK hook they become `rtk ...` commands, outside that set, so the stack's rules allow them in the plain form, which RTK reads, and deny the flags that write or run something in both forms ([why](../README.md#claude-code-permissions)). A `Bash(git log *)` of your own skips the built-in checks too: add it only with those deny rules. Do not add `Bash(rtk *)`: it allows `rtk git push` and `rtk proxy <any command>`. An ask rule for a command RTK rewrites goes in both forms (`Bash(git push *)` and `Bash(rtk git push *)`), since the plain form alone misses the rewrite ([rtk-ai/rtk#4644](https://github.com/rtk-ai/rtk/issues/4644)).

## Subagents at once

```json
{ "env": { "CLAUDE_CODE_MAX_CONCURRENT_SUBAGENTS": "4" } }
```

- **Why.** Since v2.1.349 a session may run 64 subagents at once, or 32 with 4 GB of memory or less ([limit](https://code.claude.com/docs/en/sub-agents#concurrent-subagent-limit)). Each one can start builds and tests of its own, so the machine can run out of memory or CPU well below that limit.
- **Why 4.** The docs give no number for subagents. For agent teams, a similar feature, they say to [start with 3 to 5](https://code.claude.com/docs/en/agent-teams#choose-an-appropriate-team-size). Pick yours by the memory and CPU your builds and tests take.
- **What happens at the limit.** The Agent tool refuses the next subagent (`Concurrent subagent limit reached`) until one ends.
- **Not covered.** Ultracode sessions are exempt, resumed subagents and `/subtask` forks count but are not blocked, and agent team teammates and workflow agents do not count. The limit is per session: two sessions open can run 8. Each workflow run has its own limit, [`CLAUDE_CODE_WORKFLOW_MAX_CONCURRENT_AGENTS`](https://code.claude.com/docs/en/env-vars) (16 by default, fewer with few CPUs).
- **It limits agents, not what they run.** One session with no subagent can still stall the machine by starting several container-based test runs at once. Cap that in the test script: take a lock (`flock`), count the copies already up and wait until yours fit.

Read from the docs and the changelog on 2.1.358; not measured here.

## Permission modes

**Shift+Tab** cycles the mode in a session ([permission modes](https://code.claude.com/docs/en/permission-modes)).

Recommended: start every session in manual mode and switch only for the task that needs another one. An agent that can reach your cloud accounts, clusters or production tools should not run an edit or a command outside your allow list without you seeing it.

Since v2.1.283 an interactive session without `permissions.defaultMode` starts in **auto mode** (the footer says `auto mode on`). `"defaultMode": "default"` in `~/.claude/settings.json` starts it in manual mode instead ([which mode a session starts in](https://code.claude.com/docs/en/permission-modes#which-mode-a-session-starts-in)).

| Mode (`defaultMode` value) | When |
|---|---|
| Manual (`default`), recommended | The starting mode, and the only one for actions on production: asks before an edit and before a command outside the allow list |
| Accept edits (`acceptEdits`) | Editing docs or code you review in `git diff`: edits and common file commands (`mkdir`, `mv`, `cp`) run without asking, other commands still ask |
| Plan (`plan`) | Investigating and agreeing on the approach before changing anything: reads and proposes |
| Auto (`auto`) | A long task with many steps: a background classifier approves what looks safe and blocks the rest |

- **Auto mode and RTK.** The classifier reviews the command Claude wrote, not the one the RTK hook returns, so it can deny the rewritten call (`... | grep` that became `... | rtk grep`; [`updatedInput` in auto mode](https://code.claude.com/docs/en/hooks#pretooluse-updatedinput-in-auto-mode)). When that happens, leave auto mode and approve by hand.
- **Auto mode and `rm`.** The stack's [rm guard](../README.md#rm-guard) asks before an `rm` outside Claude Code's temp folder in every mode, auto included.
- **Turning auto mode off for good**: `"disableAutoMode": "disable"` takes it out of the Shift+Tab cycle ([setting](https://code.claude.com/docs/en/settings-reference#disableautomode)); the [Remote Control server](#remote-control-server) below uses it.

## Away mode

An [optional piece](../README.md#optional-pieces): add it once with `./install.sh --only away-mode`.

To leave a session working while you are away: the stack's [away mode](../README.md#away-mode) (what it denies, why, what it does not cover, what was measured). Without it, the first approval prompt stops the session until you come back, in auto mode too, since an `ask` rule prompts there as well.

1. Open the session in a git worktree (`claude --worktree <name>`, [worktrees](https://code.claude.com/docs/en/worktrees)), so its commits stay on their own branch.
2. Switch it to auto mode (Shift+Tab). In manual mode every command outside your allow rules would prompt, so away mode would refuse all of them, `git commit` included.
3. Type `/away-mode on`. The reply says `away mode: ON` and whether the session is in a worktree.
4. When you are back, type `/away-mode off`, read the session's report (each step it was refused is listed there), review the branch, and push it yourself.

`/away-mode status` shows the state. The switch is a file, `~/.claude/away-mode`, so it holds for every session on the machine while it exists, not only the one you typed it in. Only you run the skill (`disable-model-invocation`). If you know at the start that you will leave, Claude Code's own setting does it without this piece ([command](../README.md#away-mode)).

## Remote Control

With `remoteControlAtStartup`, every session you open shows in claude.ai/code and in the Claude app ([Remote Control](https://code.claude.com/docs/en/remote-control)). Seen on 2.1.332:

- `/resume` does not work through Remote Control: to resume an old session, run `claude --resume <id>` in a terminal on the machine (`/status` shows the id). Do not add `--remote-control` to `--resume`: the resumed session comes back with Remote Control through `remoteControlAtStartup`; if it does not show, run `/remote-control` in it.
- A session opened by hand in a terminal ends with `/exit` there: through Remote Control `/exit` answers "/exit isn't available in this environment", and a message to an offline session only waits in the queue.

To open and steer other sessions while away from the machine, ask the main session: the [`sessoes`](../bootstrap/claude-code/skills/sessoes/SKILL.md) skill (an [optional piece](../README.md#optional-pieces): `./install.sh --only sessoes`) opens them with `claude --bg`, follows them with `claude agents --json`, sends requests with `SendMessage` and stops them with `claude stop`. These are Claude Code's own background sessions ([agent view](https://code.claude.com/docs/en/agent-view)), without tmux: a new session shows in the app at once, and the notice that it finished reaches the main session. Third-party tools (claude-squad, ccmanager, Tmux-Orchestrator) were looked at and left out: they are screens for a person, not for a main session to drive, or they are no longer maintained.

### Remote Control server

To open a new session from the phone while no terminal is open on the machine, run the Remote Control server (`claude remote-control`) as a systemd user service. It starts at login, keeps the machine online under **Devices** in the app, and opens each **New session** in an empty folder, `~/claude-rc`, so a session does not start by reading all of `~/git`.

1. Create the folder, run `claude` in it once to accept the trust question (without that the service exits with status 1), and put a `CLAUDE.md` in it saying there is no project there and that work in a repo is opened with the `sessoes` skill (optional, above).
2. Write a settings file that turns auto mode off, where the sessions cannot change it. Without it the server opens phone sessions in auto mode, where the classifier blocks the trust step of the `sessoes` skill; neither `--permission-mode` nor `defaultMode` in `~/.claude/settings.json` changed that on 2.1.332. `--settings` is read once, at start, and Claude Code's help says to keep it where sessions cannot write (`claude remote-control --help`):

   ```zsh
   echo '{"disableAutoMode":"disable","permissions":{"defaultMode":"default"}}' |
     sudo install -D -m 644 -o root -g root /dev/stdin /etc/claude-rc/settings.json
   ```

3. Write `~/.config/systemd/user/claude-rc.service` and run `systemctl --user enable --now claude-rc`:

   ```ini
   [Unit]
   Description=Claude Code Remote Control server
   After=network-online.target

   [Service]
   WorkingDirectory=%h/claude-rc
   # systemd does not read your shell's PATH: add the folders your MCP servers need (nvm's node for npx, say)
   Environment=PATH=%h/.local/bin:/usr/local/bin:/usr/bin:/bin
   # --settings: phone sessions in manual mode even with Auto picked in the app (step 2); read only at start
   ExecStart=%h/.local/bin/claude remote-control --spawn same-dir --no-create-session-in-dir --permission-mode default --settings /etc/claude-rc/settings.json
   # the rc screen redraws every second: keep it out of the journal, only the errors stay
   StandardOutput=null
   # without this, stderr inherits the null and the cause of a crash is lost
   StandardError=journal
   Restart=on-failure
   RestartSec=10

   [Install]
   WantedBy=default.target
   ```

- `--spawn same-dir`: the sessions opened from the phone all run in `~/claude-rc`, which holds nothing to fight over. `worktree` only works inside a git repo, and work in a repo already gets its own worktree through the `sessoes` skill.
- `--no-create-session-in-dir`: without it the server opens an empty session at every start, and each one stays in the app's list. The docs say that with it the server archives its sessions when it stops, but stopped by systemd (`restart`) the session stayed in the list (2.1.332).
- Each start gives the machine a new environment in the app's **New session** screen; the ones of earlier servers stay there as disconnected (a server that crashed can stay online, holding a ghost session, until the next restart). Pick the `claude-rc` one that is online and has no session.
- Ending a session (`/exit` in an interactive one, `/stop` or `claude stop` in a background one, stopping the service) only makes it offline in the app's list. To remove it from there, archive it in the app or at claude.ai/code (**⋯ > Archive**); the transcript stays on the machine for `claude --resume`.
- WSL: systemd user services need systemd on in the distribution (`[boot] systemd=true` in `/etc/wsl.conf`, [WSL systemd](https://learn.microsoft.com/en-us/windows/wsl/systemd)); without it, run `claude remote-control` in a terminal you keep open. Not tested here.

## Screenshots, mouse and keyboard (GNOME only)

An [optional piece](../README.md#optional-pieces): `./install.sh --only gnome-screen`. On GNOME with Wayland a program cannot take a screenshot by itself: it asks the [capture portal](https://flatpak.github.io/xdg-desktop-portal/docs/doc-org.freedesktop.portal.Screenshot.html), and GNOME asks you once. The skill [`gnome-screen`](../bootstrap/claude-code/skills/gnome-screen/SKILL.md) says what your answer stores, how to undo it, and how the mouse and the keyboard work.

Checked on GNOME 46 with xdg-desktop-portal 1.18.4 (2026-12-23), in a headless session with a virtual monitor: Allow, Deny and no answer to the question, the whole screen, the selector, and a top bar menu opened with a click and closed with `esc`.

## Ready when

- `claude --version` answers and a session opens logged in.
- `~/.claude/settings.json` has `model`, `permissions.defaultMode`, `remoteControlAtStartup` and your allow list, and a new session opens without `auto mode on` in the footer.
- A new session shows in claude.ai/code without running `/remote-control`.
- With the server: after a reboot, `systemctl --user is-active claude-rc` answers `active` and the machine shows online in the app with no terminal open.
- In a new session, `git status` comes back in RTK's compact output, and an `rm` outside Claude Code's temp folder asks (the rm guard).
- With the optional piece `away-mode`: `/away-mode status` answers `away mode: off`.
