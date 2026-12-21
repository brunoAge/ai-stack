---
name: away-mode
description: Claude Code only. Turns away mode on or off, or shows it. Only the person runs it, as /away-mode on|off|status.
disable-model-invocation: true
argument-hint: on | off | status
allowed-tools: Bash(python3 ~/.claude/hooks/away_mode.py --switch *)
---
!`python3 ~/.claude/hooks/away_mode.py --switch $ARGUMENTS`

Report the lines above to the person in one short sentence. When away mode is ON: remind them it pairs with auto mode (Shift+Tab), that nothing is pushed, and that every denied step goes in the final report. Do not run any command.
