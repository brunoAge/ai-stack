# Native Windows: the full setup

How to set up the stack on Windows without WSL, step by step: what to install, in which order, what works today and what does not. In WSL, follow the Linux steps in the [README](../README.md#quick-start) instead.

Measured on 2026-12-23 on one machine: Windows 11 Pro 10.0.26300, Windows PowerShell 5.1, Git for Windows 2.56, RTK 1.4.0, Node.js 26.15.1, jq 1.8.2, Python 3.15.3, Claude Code 2.1.357. A step that nobody ran is marked **not tested**.

## What works today

| Part | How | State |
|---|---|---|
| Cursor: rules, skills, Ponytail, RTK hook | `install.ps1` | Works |
| Claude Code itself | Official installer | Works, after a `PATH` fix ([step 4](#4-claude-code)) |
| The stack for Claude Code | `install.sh` in Git Bash | Works, also next to a Cursor install ([step 5](#5-the-stack-for-claude-code)) |
| `rm` guard hook | Its file goes in with the rules, not turned on | No protection on native Windows, by design |
| copier, for docs repos | uv, Developer Mode and `core.symlinks` ([step 6](#6-copier-for-docs-repos)) | Works: a Docs repo was created |
| Kiro | By hand ([README](../README.md#windows-powershell)) | Not tested |

## 1. Prerequisites

In PowerShell, not as administrator:

```powershell
winget install --id Git.Git --exact
winget install --id rtk-ai.rtk --exact
winget install --id jqlang.jq --exact --scope user
winget install --id OpenJS.NodeJS.LTS --exact
```

| Program | Needed for | Notes |
|---|---|---|
| Git for Windows | Everything | Also gives Claude Code its Bash tool |
| RTK | The RTK hook | Optional. Install it before step 3: without `rtk` on the `PATH`, `install.ps1` leaves the hook out |
| jq | `install.sh` | Not needed for Cursor only |
| Node.js (`npx`) | Matt's skills through `install.sh` | Not needed for Cursor only: `install.ps1` clones the repo with Git |
| Python 3.9 or later, as `python3` | The leak guard before a push and the scripts of the docs repos | Optional: Cursor and Claude Code do not need it. See below |

Only the jq and Python commands were run in this test; the other programs were already there, and their winget IDs were checked. The Node.js installer may ask for administrator rights.

Then **open a new terminal**: a program that was already running, an agent included, keeps the old `PATH`. Check each one:

```powershell
git --version; rtk --version; jq --version; node --version; npx.cmd --version
```

**RTK and `ls`.** In PowerShell, `rtk ls` and `rtk tree` fail ([Known problems](#known-problems)), and the RTK hook sends the agent to them. To make the hook leave both alone, open the file that the first line of `rtk config` names (`rtk config --create` creates it) and, under its `[hooks]`, set `exclude_commands = ["ls", "tree"]`. It holds for your whole user: in Git Bash, where `rtk ls` works, `ls` is no longer shortened either.

**`python3` may be fake.** Without Python, Windows still has a `python3` in `...\Microsoft\WindowsApps` that only points to the Microsoft Store: it prints `Python was not found` and exits 49. There is nothing to uninstall: install Python and the same command starts to work. The [Python docs](https://docs.python.org/3/using/windows.html) recommend the Python Install Manager; the older `.exe` installer is deprecated since 3.14.

```powershell
winget install --id Python.PythonInstallManager --exact
```

Then, in a new terminal:

```powershell
py install default
python3 --version
```

If the Store message is still there, open "Manage app execution aliases" in Windows, turn off `python` and `python3` of **App Installer** and keep the **Python (default)** ones on (this was not needed in the test). Do not take `WindowsApps` off the `PATH`: the commands of the Install Manager are there. Its warning about `%LOCALAPPDATA%\Python\bin` can be ignored: that folder is only for versioned names such as `python3.15`.

## 2. Clone

```powershell
git clone https://github.com/brunoAge/ai-stack.git
cd ai-stack
```

Keep the clone where it is: the manifest knows the repo by its path. `.gitattributes` keeps LF in the shell scripts, whatever `core.autocrlf` says.

## 3. Cursor

Windows blocks scripts by default, so each command passes `-ExecutionPolicy Bypass`, for that process only. Do not change the policy of the machine.

Before the first install, copy `~\.cursor` and `~\.agents` somewhere: `install.ps1` has no uninstall.

```powershell
powershell -ExecutionPolicy Bypass -File .\install.ps1 -DryRun -Tools cursor
powershell -ExecutionPolicy Bypass -File .\install.ps1 -Yes -Tools cursor
powershell -ExecutionPolicy Bypass -File .\check.ps1
```

1. Read the plan of the dry run: `would install`, `would overwrite` and `would remove stale`.
2. Install. A file it overwrites is kept as `.bak`. Add `-PersonalRules` only if you want the [personal rules](../README.md#personal-and-core-rules).
3. The check must end with `fail=0`. The skips for bash, shellcheck, `install.sh` and `check.sh` are expected.
4. Open a new chat in the Cursor app, in the clone. Ask which rules it has loaded: `workflow-preferences` must be one. Ask it to run exactly `git status`: with the RTK hook, a clean clone answers `clean — nothing to commit`. Type `/update-stack`: the skill must be in the list; the agent does not name it by itself, because only a person can start it.

To update: `git pull`, then the same three commands.

## 4. Claude Code

```powershell
irm https://claude.ai/install.ps1 | iex
```

The installer puts `claude.exe` in `%USERPROFILE%\.local\bin` and, in this test, only warned that the folder was not on the `PATH`. If a new terminal does not find `claude`, open "Edit environment variables for your account" in Windows and add `%USERPROFILE%\.local\bin` to `Path` (the test made the same change with a command).

In a new terminal, run `claude --version` and `claude doctor`, then `claude` once to log in. The settings the stack leaves to you are in [`claude-code.md`](claude-code.md).

## 5. The stack for Claude Code

`install.ps1` does not configure Claude Code: `install.sh` does, in Git Bash. In PowerShell, plain `bash` can be the one of WSL, so open Git Bash itself, from the Start menu, and go to the clone:

```bash
export AGENTS_HOME="$HOME/.agents-claude"
bash install.sh --dry-run --tools claude --only rules,skills,rtk
bash install.sh --yes --tools claude --only rules,skills,rtk
```

1. **`AGENTS_HOME` gives Claude Code a manifest of its own.** The one of `install.ps1`, for Cursor, says `C:\...`, and Git Bash sees the same clone as `/c/...`. Set the variable in every later run too, updates and the uninstall included: without it, `install.sh` finds Cursor's manifest, stops and changes nothing.
2. Read the plan of the dry run before the second command. Add `--claude-permissions` or `--personal-rules` only if you want them. Without `rtk` on the `PATH`, take `,rtk` out: that piece adds the RTK hook, and with no RTK there it would run RTK's own install script, which nobody tested on Windows.
3. Open a new `claude` session: `/memory` must show `workflow-preferences`, `ponytail` and `rm-temp`, and `/agents` the 5 agents.

Measured in scratch folders: exit 0, 3 rules, 5 agents, 1 hook file, 44 skill folders and, with `rtk`, `CLAUDE.md`, `RTK.md` and the RTK hook in `settings.json`; a second run changes nothing; the uninstall leaves only Matt's 39 skills, as on Linux, and gives back a `CLAUDE.md` and a `settings.json` that were there before. In one scratch home with both tools, neither install changed the files of the other, and the uninstall of Claude Code left Cursor as it was. On a real profile with Cursor: the same counts, a second run changed nothing, Cursor's files stayed as they were, and a new Claude Code session had the rules, the 5 agents and `git status` running as `rtk git status` (seen with `claude -p`, not on the `/memory` and `/agents` screens). `--claude-permissions`, on the same profile, added its 31 allow, 8 ask and 10 deny rules: `git status` ran without a question and `git push --dry-run` asked. **Not tested**: a command that a deny rule blocks, the uninstall on a real profile, and the `cli` piece beyond a dry run.

To update: in Git Bash, `git pull`, then the same three commands. Or `/update-stack`, which updates this part and Cursor, each with its own plan and ok (tested in scratch folders).

**The PowerShell tool.** On Windows with Git Bash, Claude Code also has a [PowerShell tool](https://code.claude.com/docs/en/tools-reference#powershell-tool), on by default for claude.ai and Console accounts, and prefers it to Bash. The RTK hook and the stack's permission rules match only Bash: a command that runs in PowerShell does not go through RTK, and a `git push` there does not meet the rule that asks first.

- With `--claude-permissions` there is nothing to do: [a Bash deny rule turns the PowerShell tool off](https://code.claude.com/docs/en/tools-reference#bash-deny-rules-also-turn-off-the-powershell-tool), and the stack brings ten. On the test machine, a session with these rules did not have the tool.
- Without it, to send every command through Bash and RTK, set `"CLAUDE_CODE_USE_POWERSHELL_TOOL": "0"` in the `env` block of `~/.claude/settings.json` (from the documentation, not tested here).
- Do not set it to `1` along with these rules: that turns the tool back on, and they do not cover it.

**The `rm` guard.** On native Windows this hook does nothing, so `install.sh` in Git Bash copies its file and does not turn it on: nothing guards against `rm` here. The same goes for the hooks of the optional `away-mode`. Why not turn them on anyway: other agents run the hooks of `~/.claude/settings.json` too, and there the Git Bash path of the file fails and blocks every command (measured with grok 2.0.25).

A clone from before this guide was added has none of the Windows fixes in `install.sh`: there, Matt's skills go to the real `~\.claude\skills` whatever `CLAUDE_HOME` says, and the `rules` piece stops half way. Update it first.

To undo: `AGENTS_HOME="$HOME/.agents-claude" bash install.sh --uninstall`.

## 6. copier, for docs repos

Only to create or update a [docs repo](../README.md#docs-repos). Measured on 2027-01-01 on Windows 11 build 26300, with uv 0.14.0, copier 9.19.1 and Python 3.15.3.

1. **Turn on Developer Mode**, which lets a normal user create symbolic links: Settings > System > Advanced > For developers > **Developer Mode** (before Windows 11 25H2, the page is called "For developers"). It asks for an administrator ([Microsoft](https://learn.microsoft.com/en-us/windows/advanced-settings/developer-mode)). Leave Device Portal and Device discovery off: copier does not need them.
2. In PowerShell, make Git create the links, and install uv and copier:

   ```powershell
   git config --global core.symlinks true
   powershell -ExecutionPolicy ByPass -c "irm https://astral.sh/uv/install.ps1 | iex"
   ```

   Then, in a new terminal:

   ```powershell
   uv tool install copier==9.19.1
   copier --version
   ```

3. A clone of ai-stack made before this keeps `core.symlinks=false` in its own configuration, and its links are text files. Use the GitHub URL as the parent repo, or clone again.
4. Create the repo with `/new-docs-repo`. Its pre-commit hook runs `conferir.py`, which passes on native Windows.

## Known problems

| Symptom | Cause | What to do |
|---|---|---|
| In PowerShell, `rtk ls` fails (`Binary 'ls' not found on PATH`) and `rtk tree` prints an error and exits 0 | Windows has no `ls` program, and its `tree` does not take the Unix options RTK passes. The RTK hook turns the agent's `ls` and `tree` into those commands ([rtk-ai/rtk#1248](https://github.com/rtk-ai/rtk/issues/1248) and [#3434](https://github.com/rtk-ai/rtk/issues/3434), open in December 2026) | Tell the RTK hook to leave `ls` and `tree` alone ([step 1](#1-prerequisites)). [Pull request #3301](https://github.com/rtk-ai/rtk/pull/3301), still open, gives RTK its own `ls` and `tree` on Windows: with a version that has it, take the setting out |
| The RTK hook does nothing in `agent`, and `agent --version` says grok | That program (2.0.25 in the test) leaves the hooks of `~/.cursor/hooks.json` off by default; `agent inspect` says so | Install the `rtk` piece for Claude Code ([step 5](#5-the-stack-for-claude-code)): grok runs that hook too. Without it, set the environment variable `GROK_CURSOR_HOOK_ENTRIES=1`, which turns on every hook of the Cursor file |
| grok loads `ponytail` and `workflow-preferences` twice | It reads both `~/.cursor/rules` and `~/.claude/rules`, each with its tool's version | Nothing to do: it costs some context |
| The Cursor CLI, started from Git Bash, blocks every command | It can import the hooks of Claude Code and run them in the wrong shell, when there is no `~/.cursor/hooks.json` ([report](https://forum.cursor.com/t/168129), August 2026; not tested here) | Start it from PowerShell, and install RTK before step 3, so that `install.ps1` writes that file |
| `install.sh` in Git Bash leaves `~/.claude/settings.json` with CRLF line endings, and the diff it shows can mark every line of a file that used LF | The Windows jq writes CRLF | Nothing: the JSON is valid and the uninstall works |
| `check.sh` stops at a test about a skill that is a link | `ln -s` in Git Bash makes a copy by default | Use `check.ps1`. `MSYS=winsymlinks:lnk bash check.sh` goes further, up to a test that replaces a file with a link (`ln -sf`), which Git Bash does not do; the full check needs Linux, macOS or WSL |
| The leak guard does not run on `git push` | Cursor can point `core.hooksPath` of the clone at `~\.cursor\agent-hooks\...`, a folder without `pre-push` | Before a push, see `git config core.hooksPath`; it must be `.githooks` ([Leak guard](../README.md#leak-guard)). The guard itself runs on Windows with the Python of step 1 |
| The leak guard refuses a commit for an e-mail you did not write | The commit hooks in that Cursor folder can add a `Co-authored-by` line with your name and e-mail | Take the line out of the commit message before the push |

## Undo

For the Claude Code part, see the end of step 5. There is no uninstall for the Cursor part: [Uninstall](../README.md#uninstall) says what to remove by hand, and your copy from step 3 has the files from before. Remove the programs with `winget uninstall --id <ID>`.
