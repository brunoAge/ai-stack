# Native Windows: the full setup

How to set up the stack on Windows without WSL, step by step: what to install, in which order, what works today and what does not. In WSL, follow the Linux steps in the [README](../README.md#quick-start) instead.

Measured on 2026-12-23 on one machine: Windows 11 Pro 10.0.26300, Windows PowerShell 5.1, Git for Windows 2.56, RTK 1.4.0, Node.js 26.15.1, jq 1.8.2, Python 3.15.3, Claude Code 2.1.357. A step that nobody ran is marked **not tested**.

## What works today

| Part | How | State |
|---|---|---|
| Cursor: rules, skills, Ponytail, RTK hook | `install.ps1` | Works |
| Claude Code itself | Official installer | Works, after a `PATH` fix ([step 4](#4-claude-code)) |
| The stack for Claude Code | `install.sh` in Git Bash | Works in scratch folders; not tested on a real profile ([step 5](#5-the-stack-for-claude-code)) |
| `rm` guard hook | Its file goes in with the rules | No protection on native Windows, by design |
| Kiro, copier | By hand ([README](../README.md#windows-powershell)) | Not tested |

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
| Python 3.9 or later, as `python3` | The leak guard before a push, the scripts of the docs repos and the Claude Code hooks | Optional: the `rm` guard does nothing on native Windows. See below |

Only the jq and Python commands were run in this test; the other programs were already there, and their winget IDs were checked. The Node.js installer may ask for administrator rights.

Then **open a new terminal**: a program that was already running, an agent included, keeps the old `PATH`. Check each one:

```powershell
git --version; rtk --version; jq --version; node --version; npx.cmd --version; python3 --version
```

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
4. Open a new Cursor chat: the rule `workflow-preferences` and the skill `update-stack` must be there, and a terminal command of the agent must raise the count in `rtk gain`. **Not tested.**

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
bash install.sh --dry-run --tools claude --only rules,skills
bash install.sh --yes --tools claude --only rules,skills
```

1. **`AGENTS_HOME` gives Claude Code a manifest of its own.** With Cursor installed by `install.ps1`, the shared one makes `install.sh` stop: it says `C:\...`, and Git Bash sees the same clone as `/c/...`. Do not answer with `--switch-repo`. Set the variable in every later run too, updates and the uninstall included: without it, `--yes` stops and writes nothing.
2. Read the plan of the dry run before the second command. Add `--claude-permissions` or `--personal-rules` only if you want them.
3. Open a new `claude` session: `/memory` must show `workflow-preferences`, `ponytail` and `rm-temp`, and `/agents` the 5 agents.

Measured in scratch folders, each piece on its own: exit 0, 3 rules, 5 agents, 1 hook file and 44 skill folders; a second run changes nothing; the uninstall leaves only Matt's 39 skills, as on Linux. **Not tested**: the install on a real profile, the separate manifest next to a real Cursor install, step 3, and the `cli` and `rtk` pieces.

To update, do not use the `update-stack` skill for this part: on native Windows it runs `install.ps1`, which updates only Cursor. In Git Bash, run `git pull`, then the same three commands.

**The `rm` guard.** Without a real `python3`, `install.sh` warns and leaves the hook entry out, which is fine here. Python is optional: on native Windows the hook exits without doing anything, so it is not a guard against `rm` either way.

A clone from before this guide was added has none of the Windows fixes in `install.sh`: there, Matt's skills go to the real `~\.claude\skills` whatever `CLAUDE_HOME` says, and the `rules` piece stops half way. Update it first.

To undo: `AGENTS_HOME="$HOME/.agents-claude" bash install.sh --uninstall`.

## Known problems

| Symptom | Cause | What to do |
|---|---|---|
| In PowerShell, `rtk ls` fails: `Binary 'ls' not found on PATH` (in Git Bash it works) | Windows has no `ls.exe`; in PowerShell `ls` is an alias. The RTK hook turns the agent's `ls` into `rtk ls` | Use `Get-ChildItem`. The stack has no rule for this |
| `rtk tree` prints a "too many parameters" error and exits 0 | RTK passes Unix options to the `tree` of Windows | Use `Get-ChildItem` |
| `install.sh` in Git Bash leaves `~/.claude/settings.json` with CRLF line endings, and the diff it shows can mark every line of a file that used LF | The Windows jq writes CRLF | Nothing: the JSON is valid and the uninstall works |
| `check.sh` stops at a test about a skill that is a link | `ln -s` in Git Bash makes a copy by default | Use `check.ps1`. `MSYS=winsymlinks:lnk bash check.sh` goes further, up to a test that replaces a file with a link (`ln -sf`), which Git Bash does not do; the full check needs Linux, macOS or WSL |
| The leak guard does not run on `git push` | Cursor can point `core.hooksPath` of the clone at `~\.cursor\agent-hooks\...`, a folder without `pre-push` | Before a push, see `git config core.hooksPath`; it must be `.githooks` ([Leak guard](../README.md#leak-guard)). The guard itself runs on Windows with the Python of step 1 |
| The leak guard refuses a commit for an e-mail you did not write | The commit hooks in that Cursor folder can add a `Co-authored-by` line with your name and e-mail | Take the line out of the commit message before the push |

## Undo

For the Claude Code part, see the end of step 5. There is no uninstall for the Cursor part: [Uninstall](../README.md#uninstall) says what to remove by hand, and your copy from step 3 has the files from before. Remove the programs with `winget uninstall --id <ID>`.
