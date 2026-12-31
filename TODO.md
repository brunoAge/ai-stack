# TODO

Later work: what, why and, when an event starts it, when. The others have no deadline, by decision: nothing waits for them.

- CI for generated repos: `indices.py --check`, the link check and `copier check-update` on each push. Why: today the checks run only in the local pre-commit hook, which a clone without `core.hooksPath` skips, and only a Claude Code session says that the parent repo has a newer tag.
- Eval cases per skill: 5-10 inputs with the expected outcome, rerun after each change to the skill. Why: nothing tests a skill's text, so a change that makes it worse shows up only in use.
- CODEOWNERS for inherited paths versus Team layer paths in generated repos. Why: an edit to an inherited file becomes an Override and comes back as a merge at each Template update, and today no reviewer is called for it.
- rulesync prototype, to generate each tool's rule format from one source. Why: `workflow-preferences` exists once per tool, so a section all three share is written three times and one copy can fall behind.
- Windows: Kiro and copier on native Windows. Why: `install.ps1` configures only Cursor, and `install.sh` in Git Bash was tested only for Claude Code. When: after a report from a second machine, because until then the steps would be a guess.
- The session notice of the docs repos (`aviso_sessao.py`) reads only `~/.agents`, so on native Windows it says nothing about an old Claude Code install, whose manifest is in `~/.agents-claude`. Why: the person finds out only by running `/update-stack`. When: when someone uses a docs repo on native Windows, because its README sends them to WSL.
- WSL: test `pkexec` with a window, through WSLg (the part of WSL that shows Linux windows). Install `pkexec` and an authentication agent (`lxpolkit`, for one), start the agent and call `pkexec` from a process with no terminal, as an agent does. Why: the rule `sudo-pkexec` says there is no window in WSL, so the person has to copy each root command into their own terminal; nobody proved it, and no report of it working was found (2026-12-31). If it works, the rule and [`docs/wsl.md`](docs/wsl.md) say what to install.
- WSL: run the steps of [`docs/wsl.md`](docs/wsl.md) and take out its "Not tested yet". Why: they come from documentation, and a wrong step costs a restart of WSL. When: at the next `wsl --shutdown` of a machine with `/tmp` in memory.
- `install.ps1` uninstall. Why: on Windows the files come out by hand, and the manifest also lists files that were there before the install. It also writes through a skills folder that is a link into `~/.agents`, which `install.sh` skips.
- `install.ps1` equivalent of `install.sh --switch-repo`. Why: when the clone moves to another folder, `install.ps1` stops, and the only way on is to edit the manifest by hand.
- Non-dev profile. Why: the rules and skills assume someone who codes. When: after the first non-dev user's report, which shapes it.
- English docs template. Why: the template's text is in pt-BR, whatever Document language the repo picks. When: when someone asks for it.
- Measure whether the 5 subagent roles pay off: ~20 real tasks with a rubric versus the main session alone. Why: they may cost more than they return (Anthropic reports ~15x tokens for multi-agent and little gain on coupled coding tasks).
