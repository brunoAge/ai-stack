# TODO

Later work, one line each; not scheduled.

- CI for generated repos: `indices.py --check`, the link check and `copier check-update` on each push.
- Eval cases per skill: 5-10 inputs with the expected outcome, rerun after each change to the skill.
- CODEOWNERS for inherited paths versus Team layer paths in generated repos.
- rulesync prototype, to generate each tool's rule format from one source.
- Windows: Claude Code, Kiro and copier on native PowerShell, after a report from a second machine.
- `install.ps1` uninstall. The Windows installer writes through a skills-folder junction; `install.sh` does not.
- Non-dev profile, shaped by the first non-dev user's report.
- English docs template, on demand.
- Measure whether the 5 subagent roles pay off: ~20 real tasks with a rubric versus the main session alone (Anthropic reports ~15x tokens for multi-agent and little gain on coupled coding tasks).
