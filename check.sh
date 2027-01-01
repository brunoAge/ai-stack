#!/usr/bin/env bash
# Self-check: syntax, shellcheck when installed, and the logic of install.sh (no-clobber, dry
# run, --only, personal rules, hooks, remote installers, uninstall) against throwaway CURSOR_HOME, AGENTS_HOME,
# CLAUDE_HOME and KIRO_HOME. Installs nothing and downloads nothing: curl and npx are stubs.
set -Eeuo pipefail
# -E carries the trap into functions and subshells, so a failed assertion names its line.
trap 'echo "check.sh: FAILED at line $LINENO: ${BASH_COMMAND:0:150}" >&2' ERR
REPO="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"

bash -n "$REPO/install.sh" "$REPO/check.sh"
# Warnings and errors only: the info and style notes (100+, mostly variables set in a subshell on
# purpose) are not defects, and CI runners come with shellcheck installed.
if command -v shellcheck >/dev/null; then shellcheck -S warning "$REPO/install.sh" "$REPO/check.sh" "$REPO/.githooks/pre-push" "$REPO/templates/docs-repo/.githooks/pre-commit"; else echo "shellcheck not installed, skipped"; fi

SCRATCH="$(mktemp -d)"
trap 'rm -rf "$SCRATCH"' EXIT
CURSOR_HOME="$SCRATCH/cursor"
AGENTS_HOME="$SCRATCH/agents"
CLAUDE_HOME="$SCRATCH/claude"
KIRO_HOME="$SCRATCH/kiro"
WORK="$SCRATCH/work"
mkdir -p "$CURSOR_HOME" "$AGENTS_HOME" "$CLAUDE_HOME" "$KIRO_HOME" "$WORK" "$SCRATCH/bin"
export CURSOR_HOME AGENTS_HOME CLAUDE_HOME KIRO_HOME
# A download would fail loudly and leave a trace.
for stub in curl npx uv pipx; do
  printf '#!/bin/sh\necho "%s $*" >>"%s/downloads"\nexit 1\n' "$stub" "$SCRATCH" >"$SCRATCH/bin/$stub"
  chmod +x "$SCRATCH/bin/$stub"
done
export PATH="$SCRATCH/bin:$PATH"
# Runs from a scratch folder, so no step depends on the folder it was started from.
cd "$WORK"
# A throwaway HOME too: install.sh puts $HOME/.local/bin first on the PATH, and no run may reach the real one.
mkdir -p "$SCRATCH/home"
export HOME="$SCRATCH/home"
# shellcheck source=install.sh
source "$REPO/install.sh"
have_rtk() { return 0; } # the hooks are tested without needing RTK on this machine
cursor_hook() { add_hook "$CURSOR_HOME/hooks.json" "$RTK_HOOK_PRESENT" "$RTK_HOOK_MERGE"; }
claude_hook() { add_hook "$CLAUDE_HOME/settings.json" "$CLAUDE_RTK_HOOK_PRESENT" "$CLAUDE_RTK_HOOK_MERGE"; }
copy_kiro_files() { ONLY_TOOLS=" kiro" copy_stack_files; }
PERSONAL=1
CHOSEN="cursor claude" # the sourced functions skip choose_tools, which sets it in a real run

# fake_npx dir: an npx in dir that does what the skills CLI does with -g -a claude-code --copy: two
# skills as real folders in $HOME/.claude/skills/, and its lock file under XDG_STATE_HOME when that is
# set. It notes its arguments and its HOME in npx.log.
fake_npx() {
  mkdir -p "$1"
  printf '#!/bin/sh\necho "$*" >>"%s/npx.log"\necho "HOME=$HOME" >>"%s/npx.log"\n[ "${USERPROFILE:-}" = "$HOME" ] || echo "USERPROFILE is not HOME" >>"%s/npx.log"\n[ -z "${XDG_STATE_HOME:-}" ] || mkdir -p "$XDG_STATE_HOME/skills"\nfor s in setup-matt-pocock-skills tdd; do mkdir -p "$HOME/.claude/skills/$s" && echo "$s" >"$HOME/.claude/skills/$s/SKILL.md"; done\n' "$SCRATCH" "$SCRATCH" "$SCRATCH" >"$1/npx"
  chmod +x "$1/npx"
}

# snapshot dir: every path, link target and file checksum under dir.
snapshot() {
  (cd "$1" && find . -print | sort &&
    find . -type l -exec sh -c 'for l; do printf "%s -> %s\n" "$l" "$(readlink "$l")"; done' _ {} + | sort &&
    find . -type f -exec cksum {} + | sort)
}

# bootstrap/cursor/hooks.json is what a fresh install writes.
[[ $(jq -S . "$REPO/bootstrap/cursor/hooks.json") == "$(jq -nS "$RTK_HOOK_MERGE")" ]]
# The bootstrap/README.md twins differ only in their first line, the template-source comment.
diff <(tail -n +2 "$REPO/templates/docs-repo/bootstrap/README.md.jinja") <(tail -n +2 "$REPO/templates/docs-repo/bootstrap/README.md.tmpl")
# The ORG/TIME markers are exactly these, once each: a child's block lives between them, so a parent
# that rewrote a marker line would conflict with every child's block on update.
for f in AGENTS.md CONTEXT.md README.md; do
  for m in ORG_INI ORG_FIM TIME_INI TIME_FIM; do [[ $(grep -c "<!-- $m" "$REPO/templates/docs-repo/$f.tmpl") == 1 ]]; grep -qx "<!-- $m -->" "$REPO/templates/docs-repo/$f.tmpl"; done
done
# The rule lists name files, and every flag of --help is in the README.
for name in $PERSONAL_RULES; do [[ -e $REPO/bootstrap/shared/rules/$name.md || " $CURSOR_ONLY " == *" $name "* ]]; done
for name in $CURSOR_ONLY; do [[ -e $REPO/bootstrap/cursor/rules/$name.mdc ]]; done
# The copier answer `drop: personal-rules` leaves out every personal rule, at both levels.
for name in $PERSONAL_RULES; do
  rule="shared/rules/$name.md"
  if [[ " $CURSOR_ONLY " == *" $name "* ]]; then rule="cursor/rules/$name.mdc"; fi
  for f in copier.yml templates/docs-repo/copier.yml; do grep -qF "'personal-rules' in drop %}bootstrap/$rule{% endif %}" "$REPO/$f"; done
done
for flag in $(usage | grep -oE -- '(^| )--?[a-z][a-z-]*' | sort -u); do grep -qF -- "\`$flag\`" "$REPO/README.md"; done

# --only and options: tools and pieces are split, a tool named in --only, --tools or --kiro is asked
# for, a tool the machine did not choose is never wanted, typos stop the run.
(
  set_only claude,rules,kiro
  [[ $ONLY_TOOLS == " claude kiro" && $ONLY_PIECES == " rules" && $ASKED == " claude kiro" ]]
  want rules claude && want rules && ! want cli && ! want cursor && ! want rtk claude && ! want kiro
)
(parse_args --tools cursor,claude --kiro --tools=kiro && [[ $ASKED == " cursor claude kiro kiro" && -z $ONLY_TOOLS ]])
if (set_only clude) 2>/dev/null; then false; fi
if (set_tools clude) 2>/dev/null; then false; fi
if (set_tools rules) 2>/dev/null; then false; fi
if (parse_args --tools) 2>/dev/null; then false; fi
# Every tool has its facts, and --help lists the tools from TOOLS.
for t in $TOOLS; do [[ -n $(tool_fact "$t" T_HOME) && -d $(stack_root)/$(tool_fact "$t" T_DIR) && -n $(tool_fact "$t" T_BIN) && -n $(tool_fact "$t" T_SKILLS) ]]; done
[[ $(usage) == *"comma-separated: ${TOOLS// /, }."* ]]
if (parse_args --bogus) 2>/dev/null; then false; fi
(parse_args --dry-run --yes --personal-rules --uninstall --only=cursor && [[ $DRY_RUN$ASSUME_YES$PERSONAL$MODE$ONLY_TOOLS == "111uninstall cursor" ]])
(parse_args --legacy-uninstall && [[ $MODE$LEGACY == uninstall1 ]])

# The manifest: record keeps one line per change, ours and forget match the whole path, as it is
# (no substring, no regex, no backslash escapes).
(
  AGENTS_HOME="$SCRATCH/m"
  m="$AGENTS_HOME/$MANIFEST"
  record file /x/a.md && record file /x/a.md && record link '/x/b\tc' && record file /x/aXmd
  [[ $(cat "$m") == $'file /x/a.md\nlink /x/b\\tc\nfile /x/aXmd' ]]
  ours /x/a.md
  ours '/x/b\tc'
  if ours /x/a || ours a.md || ours /x/b; then false; fi
  forget /x/a.md && forget '/x/b\tc'
  [[ $(cat "$m") == 'file /x/aXmd' && ! -e $m.new ]]
)
rm -r "${SCRATCH:?}/m"
# The first install starts the manifest even when it records nothing.
(
  CURSOR_HOME="$SCRATCH/s/cursor" CLAUDE_HOME="$SCRATCH/s/claude" KIRO_HOME="$SCRATCH/s/kiro" AGENTS_HOME="$SCRATCH/s/agents"
  start_manifest >/dev/null
  [[ -e $AGENTS_HOME/$MANIFEST && ! -s $AGENTS_HOME/$MANIFEST ]]
)
rm -r "${SCRATCH:?}/s"

# Dry run of the whole install against empty homes: no write, no download.
before="$(snapshot "$SCRATCH")"
out="$(bash "$REPO/install.sh" --dry-run --tools "${TOOLS// /,}" </dev/null 2>&1)"
[[ $(snapshot "$SCRATCH") == "$before" && ! -e $SCRATCH/downloads ]]
grep -q "would install $CLAUDE_HOME/rules/workflow-preferences.md" <<<"$out"
grep -q "would install $KIRO_HOME/steering/pt-br.md" <<<"$out"
for t in $TOOLS; do grep -q "would install $(tool_fact "$t" T_SKILLS)/update-stack/SKILL.md" <<<"$out"; done
grep -q "would fetch $PONYTAIL_URL" <<<"$out"
# --only rules: no CLI, RTK or skills step.
# core.hooksPath forced empty, as in a fresh clone, so the result does not depend on this clone's config.
out="$(GIT_CONFIG_COUNT=1 GIT_CONFIG_KEY_0=core.hooksPath GIT_CONFIG_VALUE_0='' bash "$REPO/install.sh" --dry-run --tools cursor --only rules </dev/null 2>&1)"
if grep -qE 'would run|/skills/' <<<"$out"; then false; fi
grep -q "would install $CURSOR_HOME/rules/workflow-preferences.mdc" <<<"$out"

# Fresh home: files and hooks get installed, and each tool gets its own copy of the shared skills.
copy_stack_files >/dev/null
cursor_hook >/dev/null
claude_hook >/dev/null
cmp -s "$REPO/bootstrap/cursor/rules/workflow-preferences.mdc" "$CURSOR_HOME/rules/workflow-preferences.mdc"
cmp -s "$REPO/bootstrap/shared/skills/update-stack/SKILL.md" "$CURSOR_HOME/skills/update-stack/SKILL.md"
cmp -s "$REPO/bootstrap/shared/skills/update-stack/SKILL.md" "$CLAUDE_HOME/skills/update-stack/SKILL.md"
# Never the folder several tools read by themselves: a tool the machine did not choose would load them.
[[ ! -e $AGENTS_HOME/skills && ! -L $CLAUDE_HOME/skills/update-stack ]]
cmp -s "$REPO/bootstrap/shared/rules/pt-br.md" "$CLAUDE_HOME/rules/pt-br.md"
cmp -s "$REPO/bootstrap/claude-code/rules/workflow-preferences.md" "$CLAUDE_HOME/rules/workflow-preferences.md"
cmp -s "$REPO/bootstrap/claude-code/agents/executor.md" "$CLAUDE_HOME/agents/executor.md"
cmp -s "$REPO/bootstrap/claude-code/CLAUDE.md" "$CLAUDE_HOME/CLAUDE.md"
# The optional pieces stay out until they are named; a Claude Code only skill goes to ~/.claude/skills/ alone.
[[ ! -e $CLAUDE_HOME/skills/sessoes && ! -e $CLAUDE_HOME/skills/away-mode && ! -e $CLAUDE_HOME/$AWAY ]]
ONLY_PIECES=" away-mode sessoes gnome-screen" copy_stack_files >/dev/null
cmp -s "$REPO/bootstrap/claude-code/skills/sessoes/SKILL.md" "$CLAUDE_HOME/skills/sessoes/SKILL.md"
cmp -s "$REPO/bootstrap/claude-code/skills/away-mode/SKILL.md" "$CLAUDE_HOME/skills/away-mode/SKILL.md"
diff -r "$REPO/bootstrap/claude-code/skills/gnome-screen" "$CLAUDE_HOME/skills/gnome-screen"
cmp -s "$REPO/bootstrap/claude-code/$AWAY" "$CLAUDE_HOME/$AWAY"
# The away-mode skill runs the hook where the install puts it.
grep -qF '!`python3 ~/.claude/'"$AWAY"' --switch $ARGUMENTS`' "$REPO/bootstrap/claude-code/skills/away-mode/SKILL.md"
[[ ! -L $CLAUDE_HOME/skills/sessoes && ! -e $AGENTS_HOME/skills/sessoes && ! -e $CURSOR_HOME/skills/sessoes ]]
# A link of that name (a shared skill, from a repo with its own) is not written through.
(
  CLAUDE_HOME="$SCRATCH/sl/claude" AGENTS_HOME="$SCRATCH/sl/agents" ONLY_TOOLS=" claude" ONLY_PIECES=" sessoes"
  mkdir -p "$CLAUDE_HOME/skills" "$AGENTS_HOME/skills/sessoes"
  echo shared >"$AGENTS_HOME/skills/sessoes/SKILL.md"
  ln -s "$AGENTS_HOME/skills/sessoes" "$CLAUDE_HOME/skills/sessoes"
  [[ $(ASSUME_YES=1 copy_stack_files 2>&1) == *"skipped the skill sessoes of Claude Code: $CLAUDE_HOME/skills/sessoes is a link"* ]]
  [[ $(cat "$AGENTS_HOME/skills/sessoes/SKILL.md") == shared ]]
) </dev/null
rm -r "${SCRATCH:?}/sl"
jq -e "$RTK_HOOK_PRESENT" "$CURSOR_HOME/hooks.json" >/dev/null
jq -e "$CLAUDE_RTK_HOOK_PRESENT" "$CLAUDE_HOME/settings.json" >/dev/null

# Kiro, not chosen so far, got nothing. Chosen: kiro/ is copied as is; shared rules and RTK.md become
# steering with `inclusion: always`.
[[ -z $(ls -A "$KIRO_HOME") ]]
CHOSEN="cursor claude kiro"
copy_kiro_files >/dev/null
cmp -s "$REPO/bootstrap/shared/skills/update-stack/SKILL.md" "$KIRO_HOME/skills/update-stack/SKILL.md"
cmp -s "$REPO/bootstrap/kiro/agents/executor.md" "$KIRO_HOME/agents/executor.md"
cmp -s "$REPO/bootstrap/kiro/hooks/rtk.json" "$KIRO_HOME/hooks/rtk.json"
cmp -s "$REPO/bootstrap/kiro/settings/permissions.yaml" "$KIRO_HOME/settings/permissions.yaml"
cmp -s "$REPO/bootstrap/kiro/steering/workflow-preferences.md" "$KIRO_HOME/steering/workflow-preferences.md"
[[ $(head -3 "$KIRO_HOME/steering/pt-br.md") == $'---\ninclusion: always\n---' ]]
[[ $(cat "$KIRO_HOME/steering/pt-br.md") != *alwaysApply* ]]
grep -q '^# Idioma' "$KIRO_HOME/steering/pt-br.md"
[[ $(head -3 "$KIRO_HOME/steering/rtk.md") == $'---\ninclusion: always\n---' ]]
grep -q 'Kiro `PreToolUse` hook' "$KIRO_HOME/steering/rtk.md"
[[ $(cat "$KIRO_HOME/steering/rtk.md") != *CLAUDE.md* ]]
[[ ! -e $KIRO_HOME/steering/workflow-preferences.mdc ]]
[[ $(copy_kiro_files | grep -vc '^==> unchanged ' || true) == 0 ]]
[[ -z $(ls -A "$WORK") ]]

# A changed file and foreign hook configs are kept when the answer is no (stdin is not a terminal).
echo local >"$CURSOR_HOME/rules/pt-br.mdc"
echo local >"$CLAUDE_HOME/rules/horarios.md"
echo '{"version":1,"hooks":{"stop":[{"command":"mine"}]}}' >"$CURSOR_HOME/hooks.json"
echo '{"model":"opus"}' >"$CLAUDE_HOME/settings.json"
echo local >"$KIRO_HOME/settings/permissions.yaml"
copy_stack_files </dev/null >/dev/null 2>&1
copy_kiro_files </dev/null >/dev/null 2>&1
cursor_hook </dev/null >/dev/null 2>&1
claude_hook </dev/null >/dev/null 2>&1
[[ $(cat "$CURSOR_HOME/rules/pt-br.mdc") == local && $(cat "$CLAUDE_HOME/rules/horarios.md") == local ]]
[[ $(cat "$KIRO_HOME/settings/permissions.yaml") == local ]]
jq -e '.hooks.stop[0].command == "mine" and (.hooks.preToolUse == null)' "$CURSOR_HOME/hooks.json" >/dev/null
jq -e '. == {"model":"opus"}' "$CLAUDE_HOME/settings.json" >/dev/null

# The merge expressions keep foreign keys and add the rtk entry; the remove expressions undo it.
jq "$RTK_HOOK_MERGE" "$CURSOR_HOME/hooks.json" | jq -e '.hooks.stop[0].command == "mine" and .hooks.preToolUse[0].matcher == "Shell"' >/dev/null
jq "$CLAUDE_RTK_HOOK_MERGE" "$CLAUDE_HOME/settings.json" | jq -e '.model == "opus" and .hooks.PreToolUse[0].matcher == "Bash"' >/dev/null
jq "$RTK_HOOK_MERGE" "$CURSOR_HOME/hooks.json" | jq "$RTK_HOOK_REMOVE" | jq -e '. == {"version":1,"hooks":{"stop":[{"command":"mine"}]}}' >/dev/null
jq "$CLAUDE_RTK_HOOK_MERGE" "$CLAUDE_HOME/settings.json" | jq "$CLAUDE_RTK_HOOK_REMOVE" | jq -e '. == {"model":"opus"}' >/dev/null
jq -n '{"hooks":{"PreToolUse":[{"matcher":"Bash","hooks":[{"type":"command","command":"rtk hook claude"},{"type":"command","command":"mine"}]}]}}' |
  jq "$CLAUDE_RTK_HOOK_REMOVE" | jq -e '.hooks.PreToolUse == [{"matcher":"Bash","hooks":[{"type":"command","command":"mine"}]}]' >/dev/null

# Invalid JSON stops the run with a clear error, the file untouched and no temp file left.
printf '{"model":' >"$CLAUDE_HOME/settings.json"
if (claude_hook) 2>"$SCRATCH/err"; then false; fi
grep -q 'not a valid JSON object' "$SCRATCH/err"
[[ $(cat "$CLAUDE_HOME/settings.json") == '{"model":' && -z $(ls -A "$WORK") ]]
echo '{"model":"opus"}' >"$CLAUDE_HOME/settings.json"
# The whole run checks it first: no CLI, RTK or skill step starts (HOME is a throwaway too).
printf '{"model":' >"$CLAUDE_HOME/settings.json"
mkdir -p "$SCRATCH/home"
if HOME="$SCRATCH/home" bash "$REPO/install.sh" --only claude --yes </dev/null >"$SCRATCH/out" 2>&1; then false; fi
grep -q 'not a valid JSON object' "$SCRATCH/out"
if grep -qE 'Claude Code|RTK|skills' "$SCRATCH/out"; then false; fi
[[ ! -e $SCRATCH/downloads ]]
# Also without rtk: the rm guard and the permission rules write to it too, so --only claude,rules checks it before copying a rule.
mkdir -p "$SCRATCH/cj/claude" && cp "$CLAUDE_HOME/settings.json" "$SCRATCH/cj/claude/"
if CLAUDE_HOME="$SCRATCH/cj/claude" AGENTS_HOME="$SCRATCH/cj/agents" HOME="$SCRATCH/home" bash "$REPO/install.sh" --only claude,rules --yes </dev/null >"$SCRATCH/out" 2>&1; then false; fi
grep -q 'not a valid JSON object' "$SCRATCH/out"
[[ $(ls -A "$SCRATCH/cj/claude") == settings.json && ! -e $SCRATCH/cj/agents ]]
rm -r "${SCRATCH:?}/cj"
echo '{"model":"opus"}' >"$CLAUDE_HOME/settings.json"

# Without rtk on the PATH no hook is added, and Kiro's hook file is not copied.
(
  have_rtk() { return 1; }
  ASSUME_YES=1
  claude_hook 2>/dev/null
  rm "$KIRO_HOME/hooks/rtk.json"
  copy_kiro_files >/dev/null 2>&1
  jq -e '. == {"model":"opus"}' "$CLAUDE_HOME/settings.json" >/dev/null
  [[ ! -e $KIRO_HOME/hooks/rtk.json ]]
)

# Personal rules: without --personal-rules and without a terminal they stay out; --yes skips them too.
(
  PERSONAL="" CLAUDE_HOME="$SCRATCH/p1" CURSOR_HOME="$SCRATCH/p2" KIRO_HOME="$SCRATCH/p3"
  out="$(decide_personal </dev/null 2>&1)"
  grep -qF "personal rules ($PERSONAL_RULES)? They set acronym expansion in Portuguese, the reply language, the -03 time zone, zsh habits, pkexec habits, the owner's Cursor model budget." <<<"$out"
  decide_personal </dev/null 2>/dev/null
  [[ $PERSONAL == 0 ]]
  copy_stack_files >/dev/null
  copy_kiro_files >/dev/null
  [[ ! -e $CLAUDE_HOME/rules/abbreviaturas.md && ! -e $CLAUDE_HOME/rules/pt-br.md && ! -e $CURSOR_HOME/rules/horarios.mdc ]]
  [[ -e $CURSOR_HOME/rules/workflow-preferences.mdc && ! -e $CURSOR_HOME/rules/abbreviaturas.mdc ]]
  [[ ! -e $KIRO_HOME/steering/abbreviaturas.md && ! -e $KIRO_HOME/steering/shell-zsh.md ]]
  PERSONAL="" ASSUME_YES=1
  decide_personal >/dev/null
  [[ $PERSONAL == 0 ]]
)

# model-slots.mdc is not renamed without a yes.
touch "$CURSOR_HOME/rules/model-slots.mdc"
retire_model_slots </dev/null 2>/dev/null
[[ -e $CURSOR_HOME/rules/model-slots.mdc ]]

# --yes answers yes, and the overwritten file is kept as .bak. A second overwrite keeps the first
# .bak (the user's original), for files and for hook configs.
(
  ASSUME_YES=1
  copy_file "$REPO/bootstrap/shared/rules/horarios.md" "$CLAUDE_HOME/rules/horarios.md" </dev/null >/dev/null
  cmp -s "$REPO/bootstrap/shared/rules/horarios.md" "$CLAUDE_HOME/rules/horarios.md"
  [[ $(cat "$CLAUDE_HOME/rules/horarios.md.bak") == local ]]
  echo second >"$CLAUDE_HOME/rules/horarios.md"
  # That overwrite loses "second", so the plan and the question say so; no terminal keeps it.
  out="$(DRY_RUN=1 copy_file "$REPO/bootstrap/shared/rules/horarios.md" "$CLAUDE_HOME/rules/horarios.md" 2>&1)"
  grep -q "would ask to overwrite .* will NOT be kept" <<<"$out"
  ASSUME_YES=0 copy_file "$REPO/bootstrap/shared/rules/horarios.md" "$CLAUDE_HOME/rules/horarios.md" </dev/null >"$SCRATCH/out" 2>&1
  grep -q "no terminal, answering no: Overwrite .* will NOT be kept" "$SCRATCH/out"
  [[ $(cat "$CLAUDE_HOME/rules/horarios.md") == second ]]
  copy_file "$REPO/bootstrap/shared/rules/horarios.md" "$CLAUDE_HOME/rules/horarios.md" </dev/null >/dev/null
  cmp -s "$REPO/bootstrap/shared/rules/horarios.md" "$CLAUDE_HOME/rules/horarios.md"
  [[ $(cat "$CLAUDE_HOME/rules/horarios.md.bak") == local ]]
  echo '{"orig":1}' >"$CLAUDE_HOME/settings.json.bak"
  claude_hook </dev/null >/dev/null
  jq -e "$CLAUDE_RTK_HOOK_PRESENT" "$CLAUDE_HOME/settings.json" >/dev/null
  [[ $(cat "$CLAUDE_HOME/settings.json.bak") == '{"orig":1}' ]]
)

# CLAUDE.md keeps the user's text: no terminal leaves it alone, a yes appends @RTK.md once (no
# .bak), and the uninstall takes only that line out.
printf 'my rules' >"$CLAUDE_HOME/CLAUDE.md"
claude_md "$REPO/bootstrap/claude-code/CLAUDE.md" "$CLAUDE_HOME/CLAUDE.md" </dev/null >/dev/null 2>&1
[[ $(cat "$CLAUDE_HOME/CLAUDE.md") == 'my rules' ]]
(
  ASSUME_YES=1
  claude_md "$REPO/bootstrap/claude-code/CLAUDE.md" "$CLAUDE_HOME/CLAUDE.md" >/dev/null
  claude_md "$REPO/bootstrap/claude-code/CLAUDE.md" "$CLAUDE_HOME/CLAUDE.md" >/dev/null
  [[ $(cat "$CLAUDE_HOME/CLAUDE.md") == $'my rules\n@RTK.md' && ! -e $CLAUDE_HOME/CLAUDE.md.bak ]]
  MODE=uninstall
  claude_md "$REPO/bootstrap/claude-code/CLAUDE.md" "$CLAUDE_HOME/CLAUDE.md" >/dev/null
  [[ $(cat "$CLAUDE_HOME/CLAUDE.md") == 'my rules' ]]
)

# A symlink at a target is never written through, and the uninstall keeps it.
mkdir -p "$SCRATCH/dotfiles"
echo dot >"$SCRATCH/dotfiles/pt-br.md"
ln -sf "$SCRATCH/dotfiles/pt-br.md" "$CLAUDE_HOME/rules/pt-br.md"
(
  ASSUME_YES=1
  out="$(copy_file "$REPO/bootstrap/shared/rules/pt-br.md" "$CLAUDE_HOME/rules/pt-br.md" 2>&1)"
  grep -q 'is a symlink' <<<"$out"
  [[ -L $CLAUDE_HOME/rules/pt-br.md && $(cat "$SCRATCH/dotfiles/pt-br.md") == dot ]]
)

# A hook config that is a symlink is not written through, by the install or the uninstall: the
# link and its target stay, and the printed jq command does the change by hand.
(
  CLAUDE_HOME="$SCRATCH/l1" ASSUME_YES=1
  mkdir -p "$CLAUDE_HOME"
  echo '{"model":"opus"}' >"$SCRATCH/dotfiles/settings.json"
  ln -s "$SCRATCH/dotfiles/settings.json" "$CLAUDE_HOME/settings.json"
  out="$(claude_hook 2>&1)"
  grep -q 'is a symlink' <<<"$out"
  grep -qF "jq '$CLAUDE_RTK_HOOK_MERGE'" <<<"$out"
  [[ -L $CLAUDE_HOME/settings.json && $(cat "$SCRATCH/dotfiles/settings.json") == '{"model":"opus"}' && ! -e $CLAUDE_HOME/settings.json.bak ]]
  eval "${out##*yourself: }"
  [[ -L $CLAUDE_HOME/settings.json ]] && jq -e "$CLAUDE_RTK_HOOK_PRESENT" "$SCRATCH/dotfiles/settings.json" >/dev/null
  MODE=uninstall
  out="$(remove_hook "$CLAUDE_HOME/settings.json" "$CLAUDE_RTK_HOOK_PRESENT" "$CLAUDE_RTK_HOOK_REMOVE" "$CLAUDE_RTK_HOOK_MERGE" 2>&1)"
  grep -q "kept $CLAUDE_HOME/settings.json: it is a symlink" <<<"$out"
  [[ -L $CLAUDE_HOME/settings.json ]] && jq -e "$CLAUDE_RTK_HOOK_PRESENT" "$SCRATCH/dotfiles/settings.json" >/dev/null
  eval "${out##*yourself: }"
  [[ -L $CLAUDE_HOME/settings.json ]] && jq -e '. == {"model":"opus"}' "$SCRATCH/dotfiles/settings.json" >/dev/null
)
rm -r "$SCRATCH/l1" "$SCRATCH/dotfiles/settings.json"

# Remote installers ask first: no terminal skips them, a dry run only prints them, --yes runs them.
out="$(run_installer https://example.invalid/install bash </dev/null 2>&1)"
grep -q 'no terminal, answering no: Run the remote installer: curl -fsSL https://example.invalid/install | bash' <<<"$out"
out="$(install_matt_skills </dev/null 2>&1)"
grep -q 'no terminal, answering no: Install Matt Pocock' <<<"$out"
[[ ! -e $SCRATCH/downloads ]]
[[ $(DRY_RUN=1 run_installer https://example.invalid/install bash) == *"would run (after a yes): curl -fsSL https://example.invalid/install | bash" ]]
(ASSUME_YES=1 && run_installer https://example.invalid/install bash) </dev/null >/dev/null 2>&1 || true
[[ $(cat "$SCRATCH/downloads") == "curl -fsSL https://example.invalid/install" ]]
rm "$SCRATCH/downloads"
# RTK: the installer at a full commit, told which release to install (it checks the binary's SHA-256).
[[ $RTK_URL =~ ^https://raw.githubusercontent.com/rtk-ai/rtk/[0-9a-f]{40}/install.sh$ && $RTK_PIN =~ ^v[0-9]+\.[0-9]+\.[0-9]+$ ]]
[[ $(have_rtk() { return 1; }; DRY_RUN=1 install_rtk) == *"would run (after a yes): curl -fsSL $RTK_URL | RTK_VERSION=$RTK_PIN RTK_EDITION=oss sh" ]]

# Install with --yes, then uninstall: the homes come back byte for byte, foreign files included
# (the tool homes themselves are never removed).
rm -rf "$CURSOR_HOME" "$AGENTS_HOME" "$CLAUDE_HOME" "$KIRO_HOME"
mkdir -p "$CURSOR_HOME/rules" "$CLAUDE_HOME/rules" "$CLAUDE_HOME/skills/synced" "$AGENTS_HOME" "$KIRO_HOME"
echo mine >"$CURSOR_HOME/rules/mine.mdc"
echo local >"$CLAUDE_HOME/rules/horarios.md"
echo mine >"$CLAUDE_HOME/CLAUDE.md"
# Two links into a dotfiles folder: one differs from the repo (install must not write through it),
# one matches it (uninstall must not remove or replace it).
cp "$REPO/bootstrap/shared/rules/shell-zsh.md" "$SCRATCH/dotfiles/shell-zsh.md"
ln -s "$SCRATCH/dotfiles/pt-br.md" "$CLAUDE_HOME/rules/pt-br.md"
ln -s "$SCRATCH/dotfiles/shell-zsh.md" "$CLAUDE_HOME/rules/shell-zsh.md"
printf '{"model":"opus"}\n' >"$CLAUDE_HOME/settings.json"
before="$(snapshot "$SCRATCH")"
(
  ASSUME_YES=1
  copy_stack_files
  cursor_hook
  claude_hook
  rm_guard add
  ONLY_PIECES=" away-mode" copy_stack_files
  away_mode add
  CLAUDE_PERMS=1 claude_permissions add
) </dev/null >/dev/null 2>&1
[[ -e $CLAUDE_HOME/rules/horarios.md.bak && -e $CLAUDE_HOME/skills/update-stack/SKILL.md && -e $KIRO_HOME/skills/update-stack/SKILL.md ]]
jq -e "$CLAUDE_RTK_HOOK_PRESENT" "$CLAUDE_HOME/settings.json" >/dev/null && jq -e "$RM_GUARD_PRESENT" "$CLAUDE_HOME/settings.json" >/dev/null
jq -e "$AWAY_PRE_PRESENT" "$CLAUDE_HOME/settings.json" >/dev/null && jq -e "$AWAY_ASK_PRESENT" "$CLAUDE_HOME/settings.json" >/dev/null
[[ $(cat "$CLAUDE_HOME/CLAUDE.md") == $'mine\n@RTK.md' && $(cat "$SCRATCH/dotfiles/pt-br.md") == dot ]]
echo changed >>"$CLAUDE_HOME/agents/reviewer.md"
out="$(bash "$REPO/install.sh" --uninstall --dry-run </dev/null 2>&1)"
grep -q "would restore $CLAUDE_HOME/rules/horarios.md from" <<<"$out"
# Two entries in settings.json: the dry run plans each removal on the file as it is now; the real run
# undoes the rm guard first, so the RTK hook's removal meets the .bak and restores it (bytes checked below).
grep -q "would remove the rm guard hook from $CLAUDE_HOME/settings.json" <<<"$out"
grep -q "would remove the RTK hook from $CLAUDE_HOME/settings.json" <<<"$out"
grep -q "kept $CLAUDE_HOME/agents/reviewer.md" <<<"$out"
grep -q "kept $CLAUDE_HOME/rules/shell-zsh.md: it is a symlink" <<<"$out"
grep -q "would remove the line @RTK.md from $CLAUDE_HOME/CLAUDE.md" <<<"$out"
# Without a terminal and without --yes nothing changes.
mid="$(snapshot "$SCRATCH")"
bash "$REPO/install.sh" --uninstall </dev/null >/dev/null 2>&1
[[ $(snapshot "$SCRATCH") == "$mid" ]]
bash "$REPO/install.sh" --uninstall --yes </dev/null >/dev/null 2>&1
[[ $(cat "$CLAUDE_HOME/agents/reviewer.md") == "$(cat "$REPO/bootstrap/claude-code/agents/reviewer.md")"$'\n'changed ]]
rm -r "$CLAUDE_HOME/agents"
# The emptied manifest stays, so a second uninstall finds nothing of the stack and changes nothing.
[[ -e $AGENTS_HOME/$MANIFEST && ! -s $AGENTS_HOME/$MANIFEST ]]
mid="$(snapshot "$SCRATCH")"
[[ $(bash "$REPO/install.sh" --uninstall --yes </dev/null 2>&1) == *"nothing of the stack found"* ]]
[[ $(snapshot "$SCRATCH") == "$mid" ]]
rm "${AGENTS_HOME:?}/${MANIFEST:?}"
[[ $(snapshot "$SCRATCH") == "$before" && ! -e $SCRATCH/downloads ]]

# rtk init -g ran before the stack: RTK.md as the repo has it, a hooks.json with only the RTK hook,
# @RTK.md in CLAUDE.md. The install finds them in place and the uninstall keeps all three.
mkdir -p "$SCRATCH/rtkbin" "$SCRATCH/r/cursor" "$SCRATCH/r/claude" "$SCRATCH/r/agents"
printf '#!/bin/sh\n[ "$1" = --version ] && echo "rtk 0.0-stub"; exit 0\n' >"$SCRATCH/rtkbin/rtk"
chmod +x "$SCRATCH/rtkbin/rtk"
cp "$REPO/bootstrap/claude-code/RTK.md" "$SCRATCH/r/claude/RTK.md"
cp "$REPO/bootstrap/cursor/hooks.json" "$SCRATCH/r/cursor/hooks.json"
printf 'mine\n@RTK.md\n' >"$SCRATCH/r/claude/CLAUDE.md"
before="$(snapshot "$SCRATCH/r")"
(
  export CURSOR_HOME="$SCRATCH/r/cursor" CLAUDE_HOME="$SCRATCH/r/claude" AGENTS_HOME="$SCRATCH/r/agents" KIRO_HOME="$SCRATCH/r/kiro" PATH="$SCRATCH/rtkbin:$PATH"
  bash "$REPO/install.sh" --yes --only cursor,claude,rtk </dev/null >"$SCRATCH/out" 2>&1
  grep -q "RTK hook present in $CURSOR_HOME/hooks.json" "$SCRATCH/out"
  [[ -e $AGENTS_HOME/$MANIFEST && ! -e $CURSOR_HOME/hooks.json.bak ]]
  out="$(bash "$REPO/install.sh" --uninstall --yes </dev/null 2>&1)"
  grep -q "kept $CLAUDE_HOME/RTK.md: it was there before the stack" <<<"$out"
  grep -q "kept the RTK hook in $CURSOR_HOME/hooks.json: it was there before the stack" <<<"$out"
  grep -q "kept the line @RTK.md in $CLAUDE_HOME/CLAUDE.md: it was there before the stack" <<<"$out"
  # The RTK hook in settings.json the install added does go.
  [[ ! -e $CLAUDE_HOME/settings.json && -e $AGENTS_HOME/$MANIFEST && ! -s $AGENTS_HOME/$MANIFEST ]]
  # A second uninstall, even with --yes, keeps all three.
  bash "$REPO/install.sh" --uninstall --yes </dev/null >/dev/null 2>&1
  rm "${AGENTS_HOME:?}/${MANIFEST:?}"
)
[[ $(snapshot "$SCRATCH/r") == "$before" ]]
# Without a manifest (an older version's install) the uninstall changes nothing, even with --yes;
# --legacy-uninstall goes by content and warns.
(
  export CURSOR_HOME="$SCRATCH/r/cursor" CLAUDE_HOME="$SCRATCH/r/claude" AGENTS_HOME="$SCRATCH/r/agents" KIRO_HOME="$SCRATCH/r/kiro"
  out="$(bash "$REPO/install.sh" --uninstall --yes </dev/null 2>&1)"
  grep -q -- "no $AGENTS_HOME/$MANIFEST, so nothing recorded to undo.*--legacy-uninstall" <<<"$out"
  [[ $(snapshot "$SCRATCH/r") == "$before" ]]
  out="$(bash "$REPO/install.sh" --legacy-uninstall --dry-run </dev/null 2>&1)"
  grep -q "would remove $CLAUDE_HOME/RTK.md" <<<"$out"
  grep -q "WARN: no $AGENTS_HOME/$MANIFEST (--legacy-uninstall)" <<<"$out"
)
rm -r "${SCRATCH:?}/r"

# The links an older version made in ~/.claude/skills/ to ~/.agents/skills/: one to a skill that is
# gone, not in the manifest, stays; one the install made to a skill that stays (Matt's) is kept and
# still listed, and the uninstall says so.
(
  CURSOR_HOME="$SCRATCH/k/cursor" CLAUDE_HOME="$SCRATCH/k/claude" KIRO_HOME="$SCRATCH/k/kiro" AGENTS_HOME="$SCRATCH/k/agents"
  mkdir -p "$CLAUDE_HOME/skills" "$AGENTS_HOME/skills/matt"
  : >"$AGENTS_HOME/$MANIFEST"
  ln -s "$AGENTS_HOME/skills/update-stack" "$CLAUDE_HOME/skills/update-stack"
  ln -s "$AGENTS_HOME/skills/matt" "$CLAUDE_HOME/skills/matt" && record link "$CLAUDE_HOME/skills/matt"
  copy_file "$REPO/bootstrap/cursor/rules/workflow-preferences.mdc" "$CURSOR_HOME/rules/workflow-preferences.mdc" >/dev/null
  out="$(MODE=uninstall ASSUME_YES=1 uninstall 2>&1)"
  grep -q "kept $AGENTS_HOME/$MANIFEST: it still lists" <<<"$out"
  [[ -L $CLAUDE_HOME/skills/update-stack && -L $CLAUDE_HOME/skills/matt && ! -e $CURSOR_HOME/rules ]]
  [[ $(cat "$AGENTS_HOME/$MANIFEST") == "link $CLAUDE_HOME/skills/matt" ]]
) </dev/null
rm -r "${SCRATCH:?}/k"

# A run killed between recording a change and making it (here right after the jq that writes a new
# hooks.json, then right after a cp) leaves nothing the manifest misses: the uninstall removes it all.
mkdir -p "$SCRATCH/kbin" "$SCRATCH/k/cursor" "$SCRATCH/k/claude" "$SCRATCH/k/agents" "$SCRATCH/ktmp"
printf '#!/bin/sh\n%s "$@" || exit\nif [ "$KILL_AT" = cp ]; then case "$*" in *workflow-preferences.mdc) kill -9 $PPID ;; esac; fi\n' "$(command -v cp)" >"$SCRATCH/kbin/cp"
printf '#!/bin/sh\nif [ "$KILL_AT" = jq ] && [ "$1" = -n ] && [ $# = 2 ]; then %s "$@"; kill -9 $PPID; exit 0; fi\nexec %s "$@"\n' "$(command -v jq)" "$(command -v jq)" >"$SCRATCH/kbin/jq"
chmod +x "$SCRATCH/kbin/cp" "$SCRATCH/kbin/jq"
before="$(snapshot "$SCRATCH/k")"
(
  export CURSOR_HOME="$SCRATCH/k/cursor" CLAUDE_HOME="$SCRATCH/k/claude" AGENTS_HOME="$SCRATCH/k/agents" KIRO_HOME="$SCRATCH/k/kiro" TMPDIR="$SCRATCH/ktmp" PATH="$SCRATCH/kbin:$SCRATCH/rtkbin:$PATH"
  rc=0; { KILL_AT=jq bash "$REPO/install.sh" --yes --only cursor,rtk </dev/null >/dev/null; } 2>/dev/null || rc=$?
  [[ $rc == 137 && -e $CURSOR_HOME/hooks.json ]]
  rc=0; { KILL_AT='cp' bash "$REPO/install.sh" --yes --only cursor,rules </dev/null >/dev/null; } 2>/dev/null || rc=$?
  [[ $rc == 137 && -e $CURSOR_HOME/rules/workflow-preferences.mdc ]]
  bash "$REPO/install.sh" --uninstall --yes </dev/null >/dev/null 2>&1
  [[ -e $AGENTS_HOME/$MANIFEST && ! -s $AGENTS_HOME/$MANIFEST ]] && rm "${AGENTS_HOME:?}/${MANIFEST:?}"
)
[[ $(snapshot "$SCRATCH/k") == "$before" ]]
rm -r "${SCRATCH:?}/k"

# Ponytail: fetched once, copied for Claude Code and as Kiro steering; the uninstall removes a copy
# that still matches and keeps one you edited. This curl serves a fixed file for -o.
mkdir -p "$SCRATCH/pbin" "$SCRATCH/p/claude" "$SCRATCH/p/kiro" "$SCRATCH/p/agents"
printf '#!/bin/sh\nwhile [ $# -gt 0 ]; do [ "$1" = -o ] && { printf -- "---\\nalwaysApply: true\\n---\\n# fake ponytail\\n" >"$2"; exit 0; }; shift; done\nexit 1\n' >"$SCRATCH/pbin/curl"
chmod +x "$SCRATCH/pbin/curl"
(
  export CURSOR_HOME="$SCRATCH/p/cursor" CLAUDE_HOME="$SCRATCH/p/claude" KIRO_HOME="$SCRATCH/p/kiro" AGENTS_HOME="$SCRATCH/p/agents" PATH="$SCRATCH/pbin:$PATH"
  bash "$REPO/install.sh" --yes --only claude,kiro,rules </dev/null >/dev/null 2>&1
  [[ $(cat "$CLAUDE_HOME/rules/ponytail.md") == $'---\nalwaysApply: true\n---\n# fake ponytail' ]]
  [[ $(cat "$KIRO_HOME/steering/ponytail.md") == $'---\ninclusion: always\n---\n# fake ponytail' ]]
  echo edited >>"$CLAUDE_HOME/rules/ponytail.md"
  bash "$REPO/install.sh" --uninstall --yes </dev/null >/dev/null 2>&1
  [[ ! -e $KIRO_HOME/steering/ponytail.md && $(tail -1 "$CLAUDE_HOME/rules/ponytail.md") == edited ]]
)
rm -r "$SCRATCH/p"
[[ ! -e $SCRATCH/downloads ]]

# A failing remote step (installer, RTK, npx) is reported and the rules still go in; the exit is 1.
# The PATH has no agent CLI or rtk, so every remote step runs, against the failing stubs.
mkdir -p "$SCRATCH/home"
if HOME="$SCRATCH/home" CLAUDE_HOME="$SCRATCH/f1" PATH="$SCRATCH/bin:/usr/bin:/bin" bash "$REPO/install.sh" --yes --only claude </dev/null >"$SCRATCH/out" 2>&1; then false; fi
grep -q 'WARN: curl -fsSL https://claude.ai/install.sh | bash failed, continuing' "$SCRATCH/out"
grep -qF "WARN: npx $SKILLS_CLI add $MATT_SKILLS failed, continuing" "$SCRATCH/out"
[[ $MATT_SKILLS =~ ^mattpocock/skills@[0-9a-f]{40}$ ]] # a full commit: the skills CLI reads a shorter one as a skill name
grep -q 'WARN: these steps failed: curl -fsSL https://claude.ai/install.sh | bash, curl .*rtk.*, npx .*, fetching' "$SCRATCH/out"
grep -q "WARN: uv tool install copier==$COPIER_PIN failed, continuing" "$SCRATCH/out"
cmp -s "$REPO/bootstrap/claude-code/agents/executor.md" "$SCRATCH/f1/agents/executor.md"
rm -r "$SCRATCH/f1" "$SCRATCH/downloads"

# Upgrade: v1, then v2 with --yes. The v1 copy the stack itself wrote is no .bak (it is in the repo's
# git history); the uninstall removes it, Kiro steering included, and gives back only the user's original.
mkdir -p "$SCRATCH/v" && cp -a "$REPO/bootstrap" "$REPO/install.sh" "$SCRATCH/v/"
git -C "$SCRATCH/v" init -q && git -C "$SCRATCH/v" add -A && git -C "$SCRATCH/v" -c user.name=t -c user.email=t@t commit -qm v1
(
  REPO="$SCRATCH/v" ASSUME_YES=1 ONLY_PIECES=" rules" ONLY_TOOLS=" claude kiro" CLAUDE_HOME="$SCRATCH/u/claude" CURSOR_HOME="$SCRATCH/u/cursor" KIRO_HOME="$SCRATCH/u/kiro" AGENTS_HOME="$SCRATCH/u/agents"
  mkdir -p "$CLAUDE_HOME/agents" "$CURSOR_HOME" "$KIRO_HOME" "$AGENTS_HOME"
  echo original >"$CLAUDE_HOME/agents/reviewer.md"
  copy_stack_files && copy_kiro_files
  echo v2 >>"$REPO/bootstrap/claude-code/agents/executor.md" && echo v2 >>"$REPO/bootstrap/claude-code/agents/reviewer.md" && echo v2 >>"$REPO/bootstrap/shared/rules/pt-br.md"
  git -C "$REPO" -c user.name=t -c user.email=t@t commit -qam v2
  copy_stack_files && copy_kiro_files
  [[ ! -e $CLAUDE_HOME/agents/executor.md.bak && ! -e $KIRO_HOME/steering/pt-br.md.bak && $(cat "$CLAUDE_HOME/agents/reviewer.md.bak") == original ]]
  cmp -s "$REPO/bootstrap/claude-code/agents/executor.md" "$CLAUDE_HOME/agents/executor.md"
  # The overwrite recorded executor.md again: still one line.
  [[ -z $(sort "$AGENTS_HOME/$MANIFEST" | uniq -d) ]]
  # A v2 copy the manifest does not list was there before the stack: it is the user's, so v3 gives it a .bak.
  forget "$CLAUDE_HOME/agents/researcher.md"
  echo v3 >>"$REPO/bootstrap/claude-code/agents/researcher.md" && git -C "$REPO" -c user.name=t -c user.email=t@t commit -qam v3
  copy_stack_files
  [[ $(cat "$CLAUDE_HOME/agents/researcher.md.bak") == "$(git -C "$REPO" show HEAD~1:bootstrap/claude-code/agents/researcher.md)" ]]
  rm "${CLAUDE_HOME:?}/agents/researcher.md.bak"
  # An older copy of an upgrade made before this fix: its .bak is the stack's v1, so it goes too.
  git -C "$REPO" show HEAD~2:bootstrap/claude-code/agents/executor.md >"$CLAUDE_HOME/agents/executor.md.bak"
  MODE=uninstall uninstall
  # After --only the emptied manifest stays, so a later uninstall still keeps what was there before.
  [[ $(cat "$CLAUDE_HOME/agents/reviewer.md") == original && -z $(find "$SCRATCH/u" -type f ! -name reviewer.md ! -name "$MANIFEST") ]]
  [[ -e $AGENTS_HOME/$MANIFEST && ! -s $AGENTS_HOME/$MANIFEST ]]
) </dev/null >/dev/null

# A copy from before the repo moved its files is still the stack's, so no .bak: from cursor/ to bootstrap/shared/
# in ai-stack, from bootstrap/cursor/ in a repo born from it, also when the same commit rewrote the file.
(
  REPO="$SCRATCH/mv" TOOL=""
  mkdir -p "$REPO/bootstrap/shared/rules" "$REPO/bootstrap/shared/skills/s" "$REPO/bootstrap/cursor/skills/s" "$REPO/cursor/rules" "$REPO/claude-code"
  git init -q "$REPO"
  echo rule >"$REPO/cursor/rules/a.mdc" && echo skill >"$REPO/bootstrap/cursor/skills/s/SKILL.md" && echo own >"$REPO/claude-code/RTK.md"
  git -C "$REPO" add -A && git -C "$REPO" -c user.name=t -c user.email=t@t commit -qm old
  rm -r "$REPO/cursor" "$REPO/bootstrap/cursor" "$REPO/claude-code" && mkdir "$REPO/bootstrap/claude-code"
  for f in shared/rules/a.md shared/skills/s/SKILL.md claude-code/RTK.md; do echo new >"$REPO/bootstrap/$f"; done
  git -C "$REPO" add -A && git -C "$REPO" -c user.name=t -c user.email=t@t commit -qm new
  past() { echo "$1" >"$SCRATCH/mv/f" && past_version "$SCRATCH/mv/f" "$REPO/bootstrap/$2" "$SCRATCH/mv/f"; }
  past rule shared/rules/a.md
  past skill shared/skills/s/SKILL.md
  past own claude-code/RTK.md
  if past skill shared/rules/a.md || past mine claude-code/RTK.md; then false; fi
)
rm -rf "${SCRATCH:?}/mv"

# Upgrade from a version without the manifest: the first install lists the stack files and links
# already identical to the stack (now, or at an older commit) and asks once to adopt them. No
# terminal answers no; --yes adopts, and the uninstall then leaves nothing of the stack.
mkdir -p "$SCRATCH/a" && cp -a "$REPO/bootstrap" "$REPO/install.sh" "$SCRATCH/a/"
git -C "$SCRATCH/a" init -q && git -C "$SCRATCH/a" add -A && git -C "$SCRATCH/a" -c user.name=t -c user.email=t@t commit -qm v1
# Matt's skills are there: Kiro finds them in ~/.agents/skills/, Claude Code in its own folder.
mkdir -p "$SCRATCH/ah/claude/rules" "$SCRATCH/ah/claude/skills/setup-matt-pocock-skills" "$SCRATCH/ah/agents/skills/setup-matt-pocock-skills" "$SCRATCH/ah/cursor" "$SCRATCH/ah/kiro"
echo mine >"$SCRATCH/ah/claude/rules/mine.md"
before="$(snapshot "$SCRATCH/ah")"
(
  export CURSOR_HOME="$SCRATCH/ah/cursor" CLAUDE_HOME="$SCRATCH/ah/claude" KIRO_HOME="$SCRATCH/ah/kiro" AGENTS_HOME="$SCRATCH/ah/agents" PATH="$SCRATCH/pbin:$PATH"
  m="$AGENTS_HOME/$MANIFEST"
  only=(--personal-rules --only 'claude,kiro,rules,skills')
  bash "$SCRATCH/a/install.sh" --yes "${only[@]}" </dev/null >/dev/null 2>&1
  rm "${m:?}" "$CLAUDE_HOME/settings.json" # the older version kept no manifest and added no rm guard entry
  echo v2 >>"$SCRATCH/a/bootstrap/claude-code/agents/executor.md" && git -C "$SCRATCH/a" -c user.name=t -c user.email=t@t commit -qam v2
  bash "$SCRATCH/a/install.sh" "${only[@]}" </dev/null >"$SCRATCH/out" 2>&1
  grep -q "no terminal, answering no: Adopt these [0-9]* files and links" "$SCRATCH/out"
  # Nothing adopted; the one change is the rm guard entry, in a settings.json made new (no question, as for a missing hooks.json).
  # The from lines only name the repo of the identical files.
  [[ $(grep -v '^from ' "$m") == "tools claude kiro"$'\n'"made $CLAUDE_HOME/settings.json#made"$'\n'"hook $CLAUDE_HOME/settings.json#rm-guard" ]]
  rm "${m:?}" "$CLAUDE_HOME/settings.json"
  out="$(bash "$SCRATCH/a/install.sh" --dry-run "${only[@]}" </dev/null 2>&1)"
  grep -qx "      $CLAUDE_HOME/agents/executor.md" <<<"$out"
  grep -qx "      $CLAUDE_HOME/skills/update-stack/SKILL.md" <<<"$out"
  grep -q "would ask: Adopt these" <<<"$out"
  grep -q "Ponytail is on disk: the real run fetches" <<<"$out"
  [[ ! -e $m ]]
  bash "$SCRATCH/a/install.sh" --yes "${only[@]}" </dev/null >/dev/null 2>&1
  grep -qxF "file $CLAUDE_HOME/agents/executor.md" "$m"
  grep -qxF "file $KIRO_HOME/skills/update-stack/SKILL.md" "$m"
  grep -qxF "file $KIRO_HOME/steering/ponytail.md" "$m"
  [[ ! -e $CLAUDE_HOME/agents/executor.md.bak ]]
  cmp -s "$SCRATCH/a/bootstrap/claude-code/agents/executor.md" "$CLAUDE_HOME/agents/executor.md"
  bash "$SCRATCH/a/install.sh" --uninstall --yes </dev/null >/dev/null 2>&1
  [[ -e $m && ! -s $m ]] && rm "${m:?}"
)
[[ $(snapshot "$SCRATCH/ah") == "$before" ]]
rm -r "${SCRATCH:?}/a" "${SCRATCH:?}/ah"

# The manifest of install.ps1 (Cursor on native Windows) stops every run, with nothing changed.
(
  export HOME="$SCRATCH/wh" CURSOR_HOME="$SCRATCH/wh/cursor" CLAUDE_HOME="$SCRATCH/wh/claude" KIRO_HOME="$SCRATCH/wh/kiro" AGENTS_HOME="$SCRATCH/wh/agents"
  mkdir -p "$AGENTS_HOME" && printf 'from C:\\Users\\me\\.cursor\\rules\\pt-br.mdc\tC:\\Users\\me\\ai-stack\ntools cursor\n' >"$AGENTS_HOME/$MANIFEST"
  before="$(snapshot "$HOME")"
  for flag in --yes --dry-run --switch-repo --uninstall; do
    rc=0
    out="$(bash "$REPO/install.sh" "$flag" --only claude,rules </dev/null 2>&1)" || rc=$?
    [[ $rc == 1 && $out == *'export AGENTS_HOME="$HOME/.agents-claude"'* && $(snapshot "$HOME") == "$before" ]]
  done
)
rm -r "${SCRATCH:?}/wh"

# A repo born from this one has the same bootstrap/ and install.sh at its root. The
# manifest notes each file's repo; installing from the other one lists what it would replace and,
# with no terminal, changes nothing.
mkdir -p "$SCRATCH/g" && cp -a "$REPO/bootstrap" "$REPO/install.sh" "$SCRATCH/g/"
echo team >>"$SCRATCH/g/bootstrap/claude-code/agents/executor.md"
(
  export CURSOR_HOME="$SCRATCH/gh/cursor" CLAUDE_HOME="$SCRATCH/gh/claude" KIRO_HOME="$SCRATCH/gh/kiro" AGENTS_HOME="$SCRATCH/gh/agents" PATH="$SCRATCH/pbin:$PATH" # pbin: the fake Ponytail curl
  mkdir -p "$SCRATCH/g/bootstrap/shared/skills/update-stack/__pycache__" && echo x >"$SCRATCH/g/bootstrap/shared/skills/update-stack/__pycache__/x.pyc"
  out="$(bash "$SCRATCH/g/install.sh" --dry-run --only claude,rules,skills </dev/null 2>&1)"
  grep -q "would install $CLAUDE_HOME/agents/executor.md" <<<"$out"
  # A first install: only a repo others are born from (copier.yml at the root) points at the team's repo.
  if grep -qE '__pycache__|no repo recorded on this machine' <<<"$out"; then false; fi
  out="$(bash "$REPO/install.sh" --dry-run --only claude,rules </dev/null 2>&1)"
  grep -q "no repo recorded on this machine yet, and $REPO" <<<"$out"
  bash "$REPO/install.sh" --yes --only claude,rules </dev/null >/dev/null 2>&1
  grep -qxF "from $CLAUDE_HOME/agents/executor.md"$'\t'"$REPO" "$AGENTS_HOME/$MANIFEST"
  echo mine >"$CLAUDE_HOME/rules/pt-br.md" && printf 'file %s\nfrom %s\t%s\n' "$CLAUDE_HOME/rules/pt-br.md" "$CLAUDE_HOME/rules/pt-br.md" "$REPO" >>"$AGENTS_HOME/$MANIFEST" # a personal rule the next runs skip
  mid="$(snapshot "$SCRATCH/gh")"
  out="$(bash "$SCRATCH/g/install.sh" --only claude,rules </dev/null 2>&1)"
  grep -qF "      $CLAUDE_HOME/agents/executor.md (from $REPO)" <<<"$out"
  if grep -q "reviewer.md (from" <<<"$out"; then false; fi # identical: not listed
  grep -q "nothing changed in your home folder: run install.sh from $REPO" <<<"$out"
  [[ $(snapshot "$SCRATCH/gh") == "$mid" ]]
  # --yes, what an agent runs with, does not move the machine to another repo: it stops, exit 1.
  rc=0
  out="$(bash "$SCRATCH/g/install.sh" --yes --only claude,rules </dev/null 2>&1)" || rc=$?
  [[ $rc == 1 ]]
  grep -q "Moving the machine to $SCRATCH/g .* an agent asks them, and adds --switch-repo only after they say yes" <<<"$out"
  [[ $(snapshot "$SCRATCH/gh") == "$mid" ]]
  bash "$SCRATCH/g/install.sh" --yes --switch-repo --only claude,rules </dev/null >/dev/null 2>&1
  [[ $(tail -1 "$CLAUDE_HOME/agents/executor.md") == team ]]
  grep -qxF "from $CLAUDE_HOME/agents/executor.md"$'\t'"$SCRATCH/g" "$AGENTS_HOME/$MANIFEST"
  # The whole machine moved: the identical files and the personal rule left alone follow g too, so a later --yes from g goes through.
  if grep -qF $'\t'"$REPO" "$AGENTS_HOME/$MANIFEST"; then false; fi
  echo newer >>"$SCRATCH/g/bootstrap/claude-code/agents/reviewer.md"
  bash "$SCRATCH/g/install.sh" --yes --only claude,rules </dev/null >/dev/null 2>&1
  [[ $(tail -1 "$CLAUDE_HOME/agents/reviewer.md") == newer && $(cat "$CLAUDE_HOME/rules/pt-br.md") == mine ]]
  # Files already on disk when the manifest starts (adopted, or only found identical) belong to g as well.
  rm "${AGENTS_HOME:?}/${MANIFEST:?}"
  bash "$SCRATCH/g/install.sh" --only claude,rules </dev/null >/dev/null 2>&1 # no terminal: not adopted
  mid="$(snapshot "$SCRATCH/gh")"
  if bash "$REPO/install.sh" --yes --only claude,rules </dev/null >/dev/null 2>&1; then false; fi
  [[ $(snapshot "$SCRATCH/gh") == "$mid" ]]
  # The list covers the whole machine, also with --only: the whole machine would move.
  if out="$(bash "$REPO/install.sh" --yes --only cursor,rtk </dev/null 2>&1)"; then false; fi
  grep -qF "      $CLAUDE_HOME/agents/executor.md (from $SCRATCH/g)" <<<"$out"
  # None of the files differs: still another repo, so --yes stops all the same.
  cp "$SCRATCH/g/bootstrap/claude-code/agents/"{executor,reviewer}.md "$SCRATCH/" && cp "$REPO/bootstrap/claude-code/agents/"{executor,reviewer}.md "$CLAUDE_HOME/agents/"
  if out="$(bash "$REPO/install.sh" --yes --only claude,rules </dev/null 2>&1)"; then false; fi
  grep -q 'none of them differs' <<<"$out"
  cp "$SCRATCH/"{executor,reviewer}.md "$CLAUDE_HOME/agents/" && rm "$SCRATCH/"{executor,reviewer}.md
  # The uninstall keeps a file that was there before, and leaves no from line behind: the next install is a first one.
  rm "${AGENTS_HOME:?}/${MANIFEST:?}"
  bash "$SCRATCH/g/install.sh" --yes --only claude,rules </dev/null >/dev/null 2>&1 # adopts
  grep -vxF "file $CLAUDE_HOME/agents/executor.md" "$AGENTS_HOME/$MANIFEST" >"$SCRATCH/m" && mv "$SCRATCH/m" "$AGENTS_HOME/$MANIFEST"
  bash "$SCRATCH/g/install.sh" --uninstall --yes </dev/null >/dev/null 2>&1
  [[ -e $CLAUDE_HOME/agents/executor.md && ! -e $CLAUDE_HOME/agents/implementer.md && ! -s $AGENTS_HOME/$MANIFEST ]]
  out="$(bash "$REPO/install.sh" --dry-run --only claude,rules </dev/null 2>&1)"
  grep -q "no repo recorded on this machine yet, and $REPO" <<<"$out"
)
# A __pycache__ in the checkout is not copied with the skill.
(
  export CURSOR_HOME="$SCRATCH/gh2/cursor" CLAUDE_HOME="$SCRATCH/gh2/claude" KIRO_HOME="$SCRATCH/gh2/kiro" AGENTS_HOME="$SCRATCH/gh2/agents" PATH="$SCRATCH/gbin:$PATH"
  fake_npx "$SCRATCH/gbin"
  bash "$SCRATCH/g/install.sh" --yes --only claude,skills </dev/null >/dev/null 2>&1
  [[ -e $CLAUDE_HOME/skills/update-stack/SKILL.md && ! -e $CLAUDE_HOME/skills/update-stack/__pycache__ ]]
  bash "$SCRATCH/g/install.sh" --uninstall --yes </dev/null >/dev/null 2>&1
  [[ ! -e $CLAUDE_HOME/skills/update-stack && ! -e $AGENTS_HOME/skills ]]
)
rm -r "${SCRATCH:?}/gh2" "${SCRATCH:?}/gbin"
rm -r "${SCRATCH:?}/g" "${SCRATCH:?}/gh"

# At a terminal (a pseudo-terminal here) every file that differs asks, whichever loop copies it: a skill,
# a Claude Code agent and a Kiro agent, answered yes, no, yes.
(
  export CURSOR_HOME="$SCRATCH/t/cursor" CLAUDE_HOME="$SCRATCH/t/claude" KIRO_HOME="$SCRATCH/t/kiro" AGENTS_HOME="$SCRATCH/t/agents" PATH="$SCRATCH/pbin:$PATH"
  mkdir -p "$AGENTS_HOME/skills/setup-matt-pocock-skills" "$CLAUDE_HOME/skills/setup-matt-pocock-skills"
  run=(bash "$REPO/install.sh" --personal-rules --claude-permissions --only 'claude,kiro,rules,skills')
  "${run[@]}" --yes </dev/null >/dev/null 2>&1
  files=("$CLAUDE_HOME/skills/update-stack/SKILL.md" "$CLAUDE_HOME/agents/executor.md" "$KIRO_HOME/agents/executor.md")
  for f in "${files[@]}"; do echo mine >>"$f"; done
  out="$(printf 'y\nn\ny\n' | python3 -c 'import pty, sys; sys.exit(pty.spawn(sys.argv[1:]) >> 8)' "${run[@]}" 2>&1)"
  if grep -q 'no terminal' <<<"$out"; then false; fi
  [[ $(tail -1 "${files[0]}") != mine && $(tail -1 "${files[1]}") == mine && $(tail -1 "${files[2]}") != mine ]]
)
rm -r "${SCRATCH:?}/t"

# A Template repo's Org layer file (bootstrap/org-layer.txt), in a repo born with `drop: personal-rules`:
# the org's own horarios installs without the personal rules question, a missing required piece warns,
# a present optional one installs, a missing optional one is listed as left out, a last line without a newline
# is read, and a line it cannot read (or a path out of the stack root) stops the run before any write.
mkdir -p "$SCRATCH/o" && cp -a "$REPO/bootstrap" "$REPO/install.sh" "$SCRATCH/o/"
rm -r "$SCRATCH/o/bootstrap/shared/rules" "$SCRATCH/o/bootstrap/cursor/rules/model-budget.mdc" "$SCRATCH/o/bootstrap/kiro"
# That repo, before it adds a rule of its own: with no shared rule at all, each tool still gets its own.
out="$(bash "$SCRATCH/o/install.sh" --dry-run --tools cursor --only rules </dev/null 2>&1)"
[[ $(grep -c "would install $CURSOR_HOME/rules/" <<<"$out" || true) == 1 && $out != *"rules/*"* ]]
mkdir "$SCRATCH/o/bootstrap/shared/rules"
printf -- '---\nalwaysApply: true\n---\n# Horários da org\n' >"$SCRATCH/o/bootstrap/shared/rules/horarios.md"
for d in org-skill org-opt; do mkdir -p "$SCRATCH/o/bootstrap/shared/skills/$d" && echo org >"$SCRATCH/o/bootstrap/shared/skills/$d/SKILL.md"; done
printf '# pieces\nrequired shared/rules/horarios.md\nrequired shared/skills/org-skill/  # a comment\nrequired shared/skills/gone\noptional shared/skills/org-opt\noptional shared/skills/left-out' >"$SCRATCH/o/bootstrap/org-layer.txt"
(
  export CURSOR_HOME="$SCRATCH/oh/cursor" CLAUDE_HOME="$SCRATCH/oh/claude" KIRO_HOME="$SCRATCH/oh/kiro" AGENTS_HOME="$SCRATCH/oh/agents" PATH="$SCRATCH/pbin:$PATH"
  out="$(bash "$SCRATCH/o/install.sh" --dry-run --only claude,rules,skills </dev/null 2>&1)"
  grep -q "would install $CLAUDE_HOME/rules/horarios.md" <<<"$out"
  grep -q "would install $CLAUDE_HOME/skills/org-skill/SKILL.md" <<<"$out"
  grep -q "would install $CLAUDE_HOME/skills/org-opt/SKILL.md" <<<"$out"
  if grep -qi 'personal rules' <<<"$out"; then false; fi
  grep -q "the Org layer piece shared/skills/gone is required but missing" <<<"$out"
  grep -qF "required: shared/rules/horarios.md shared/skills/org-skill; optional: shared/skills/org-opt; left out when this repo was born: shared/skills/left-out" <<<"$out"
  bash "$SCRATCH/o/install.sh" --yes --only claude,rules </dev/null >/dev/null 2>&1
  grep -q '^# Horários da org' "$CLAUDE_HOME/rules/horarios.md"
  mid="$(snapshot "$SCRATCH/oh")"
  cp "$SCRATCH/o/bootstrap/org-layer.txt" "$SCRATCH/o/good"
  printf '\nrequird shared/skills/x\n' >>"$SCRATCH/o/bootstrap/org-layer.txt"
  if out="$(bash "$SCRATCH/o/install.sh" --yes </dev/null 2>&1)"; then false; fi
  grep -qF "org-layer.txt:7: expected 'required <path>' or 'optional <path>'" <<<"$out"
  for bad in /abs ../x bootstrap/cursor/../x shared/skills/..; do
    { cat "$SCRATCH/o/good" && printf '\noptional %s\n' "$bad"; } >"$SCRATCH/o/bootstrap/org-layer.txt"
    if out="$(bash "$SCRATCH/o/install.sh" --yes </dev/null 2>&1)"; then false; fi
    grep -qF "org-layer.txt:7: expected" <<<"$out"
  done
  [[ $(snapshot "$SCRATCH/oh") == "$mid" ]]
  { cat "$SCRATCH/o/good" && printf '\nrequired shared/skills/a..b\n'; } >"$SCRATCH/o/bootstrap/org-layer.txt"
  out="$(bash "$SCRATCH/o/install.sh" --dry-run --only claude,rules </dev/null 2>&1)"
  grep -q "the Org layer piece shared/skills/a..b is required but missing" <<<"$out"
)
# The same repo right after the update that brought shared/, its own pieces still in cursor/: every run stops
# before any write and prints the moves, and once they are done it installs as before. A folder with only a
# __pycache__ (what a pull leaves of a moved skill) and Cursor's own rule are not in the way.
(
  export CURSOR_HOME="$SCRATCH/oh/cursor" CLAUDE_HOME="$SCRATCH/oh/claude" KIRO_HOME="$SCRATCH/oh/kiro" AGENTS_HOME="$SCRATCH/oh/agents" PATH="$SCRATCH/pbin:$PATH"
  b="$SCRATCH/o/bootstrap"
  mkdir -p "$b/cursor/skills/moved/__pycache__" && echo x >"$b/cursor/skills/moved/__pycache__/x.pyc"
  { cat "$SCRATCH/o/good" && printf '\nrequired cursor/rules/workflow-preferences.mdc\n'; } >"$b/org-layer.txt"
  run=(bash "$SCRATCH/o/install.sh" --only 'claude,rules')
  echo own >"$b/shared/skills/troglodita/own.txt" # the team's file inside a skill that came from ai-stack
  "${run[@]}" --yes </dev/null >/dev/null 2>&1
  mid="$(snapshot "$SCRATCH/oh")"
  mkdir "$b/cursor/skills/troglodita" && mv "$b/shared/skills/troglodita/own.txt" "$b/cursor/skills/troglodita/"
  mv "$b/shared/skills/org-skill" "$b/cursor/skills/" && mv "$b/shared/rules/horarios.md" "$b/cursor/rules/horarios.mdc" && rmdir "$b/shared/rules"
  git init -q "$SCRATCH/o" && git -C "$SCRATCH/o" add -A
  for flags in --dry-run --yes --uninstall; do
    if out="$("${run[@]}" "$flags" </dev/null 2>&1)"; then false; fi
    [[ $(snapshot "$SCRATCH/oh") == "$mid" ]]
  done
  moves="$(grep '^  ' <<<"$out")"
  [[ $moves == $'  mkdir -p bootstrap/shared/rules bootstrap/shared/skills\n  git mv bootstrap/cursor/skills/org-skill bootstrap/shared/skills/org-skill\n  git mv bootstrap/cursor/skills/troglodita/* bootstrap/shared/skills/troglodita/\n  git mv bootstrap/cursor/rules/horarios.mdc bootstrap/shared/rules/horarios.md' ]]
  (cd "$SCRATCH/o" && eval "$moves")
  "${run[@]}" --yes </dev/null >/dev/null 2>&1
  [[ $(snapshot "$SCRATCH/oh") == "$mid" ]]
  # The Org layer file alone still names the old places: its rule would become a personal one, and its missing piece "left out".
  printf 'required cursor/rules/horarios.mdc\noptional cursor/skills/org-opt/ # a comment\nrequired cursor/rules/workflow-preferences.mdc\n' >"$b/org-layer.txt"
  if out="$("${run[@]}" --yes </dev/null 2>&1)"; then false; fi
  [[ $(grep '^  in ' <<<"$out") == $'  in bootstrap/org-layer.txt, change cursor/rules/horarios.mdc to shared/rules/horarios.md\n  in bootstrap/org-layer.txt, change cursor/skills/org-opt/ to shared/skills/org-opt/' ]]
  [[ $(snapshot "$SCRATCH/oh") == "$mid" ]]
)
rm -rf "${SCRATCH:?}/o/.git"
rm -r "${SCRATCH:?}/o" "${SCRATCH:?}/oh"

# The README index ships empty and only a repo's birth fills it (_tasks, copier.yml): a line here, or the task
# in an update, brings back a conflict for each Document added next to one of the team.
if sed -n '/GERADO_INI/,/GERADO_FIM/p' "$REPO/templates/docs-repo/README.md.tmpl" | grep '^- '; then false; fi
for f in copier.yml templates/docs-repo/copier.yml; do
  [[ $(grep -A1 '^_tasks:' "$REPO/$f") == *"when: \"{{ _copier_operation == 'copy' }}\"" ]]
done
# The other task stops a copy whose stack folders came as text files (a git without symlinks).
(
  guard="$(sed -n 's/^  - command: //p' "$REPO/copier.yml" | jq -r '.[2]')"
  mkdir -p "$SCRATCH/sym/bootstrap" && cd "$SCRATCH/sym"
  echo ../../../bootstrap/shared >bootstrap/shared
  if out="$(python3 -c "$guard" 2>&1)"; then false; fi
  [[ $out == *"core.symlinks true"* ]]
  rm bootstrap/shared && mkdir bootstrap/shared && python3 -c "$guard"
)
rm -r "${SCRATCH:?}/sym"

# hooks_path: on in the repo of the folder it gets, from any subfolder and any working directory;
# never in a repo without .githooks/, in a dry run, over another core.hooksPath, nor in the repo the
# shell is in when install.sh lives elsewhere.
(
  g="$SCRATCH/g"
  mkdir -p "$g/.githooks" "$g/bootstrap" "$SCRATCH/plain" "$SCRATCH/alheio/.githooks"
  git init -q "$g" && git init -q "$SCRATCH/plain" && git init -q "$SCRATCH/alheio"
  hooks_path "$SCRATCH/plain" && [[ -z $(git -C "$SCRATCH/plain" config --get core.hooksPath || true) ]]
  [[ $(DRY_RUN=1 hooks_path "$g/bootstrap") == "==> would run: git -C $g config core.hooksPath .githooks" ]]
  [[ -z $(git -C "$g" config --get core.hooksPath || true) ]]
  cd "$SCRATCH/alheio"
  [[ $(hooks_path "$g/bootstrap") == *"git hooks of $g on"* ]]
  [[ $(git -C "$g" config --get core.hooksPath || true) == .githooks && -z $(git config --get core.hooksPath || true) ]]
  [[ $(hooks_path "$g") == *"already on"* ]]
  git -C "$g" config core.hooksPath .husky
  [[ $(hooks_path "$g" 2>&1) == *"core.hooksPath of $g is already .husky"* && $(git -C "$g" config --get core.hooksPath || true) == .husky ]]
  hooks_path "$WORK" # not a git repo: nothing, and no error
  # The real script, run from another repo with .githooks/: a full install names its own repo, never this one;
  # --only names none (core.hooksPath forced empty, as in a fresh clone).
  out="$(GIT_CONFIG_COUNT=1 GIT_CONFIG_KEY_0=core.hooksPath GIT_CONFIG_VALUE_0='' bash "$REPO/install.sh" --dry-run --tools claude </dev/null 2>&1 || true)"
  grep -q "would run: git -C .* config core.hooksPath .githooks" <<<"$out"
  if grep -qF "$SCRATCH/alheio config core.hooksPath" <<<"$out"; then false; fi
  [[ -z $(git config --get core.hooksPath || true) ]]
)
rm -rf "${SCRATCH:?}/g" "${SCRATCH:?}/plain" "${SCRATCH:?}/alheio"
# record_commit: the commit the machine has, one line, only from a run that installs every piece; the lock
# stops a full install from another repo and still turns on that repo's git hooks; a switch and a full
# uninstall drop the line. No agent CLI, rtk or npx: the remote steps fail against the stubs, so the exit is 1.
(
  export CURSOR_HOME="$SCRATCH/c/cursor" CLAUDE_HOME="$SCRATCH/c/claude" KIRO_HOME="$SCRATCH/c/kiro" AGENTS_HOME="$SCRATCH/c/agents" PATH="$SCRATCH/bin:/usr/bin:/bin"
  export GIT_AUTHOR_NAME=t GIT_AUTHOR_EMAIL=t@t.invalid GIT_COMMITTER_NAME=t GIT_COMMITTER_EMAIL=t@t.invalid
  m="$AGENTS_HOME/$MANIFEST"
  for r in c1 c2; do
    mkdir -p "$SCRATCH/$r/.githooks" && cp -a "$REPO/bootstrap" "$REPO/install.sh" "$SCRATCH/$r/"
    git init -q "$SCRATCH/$r" && git -C "$SCRATCH/$r" add -A && git -C "$SCRATCH/$r" commit -qm 1
  done
  bash "$SCRATCH/c1/install.sh" --yes --only claude,rules </dev/null >/dev/null 2>&1 || true
  if grep -q '^at ' "$m"; then false; fi # one piece: the others may be behind
  bash "$SCRATCH/c1/install.sh" --only claude </dev/null >/dev/null 2>&1 || true
  if grep -q '^at ' "$m"; then false; fi # no terminal, no --yes: what differs was kept
  for _ in 1 2; do
    bash "$SCRATCH/c1/install.sh" --yes --only claude </dev/null >/dev/null 2>&1 || true
    [[ $(grep '^at ' "$m") == "at $SCRATCH/c1"$'\t'"$(git -C "$SCRATCH/c1" rev-parse HEAD)" ]]
    git -C "$SCRATCH/c1" commit -qm 2 --allow-empty
  done
  mid="$(snapshot "$SCRATCH/c")" # from here HEAD of c1 is one commit past the line
  bash "$SCRATCH/c1/install.sh" --dry-run --yes --only claude </dev/null >/dev/null 2>&1
  [[ $(snapshot "$SCRATCH/c") == "$mid" ]]
  if out="$(bash "$SCRATCH/c2/install.sh" --yes </dev/null 2>&1)"; then false; fi
  grep -q 'nothing changed in your home folder' <<<"$out"
  [[ $(snapshot "$SCRATCH/c") == "$mid" && $(git -C "$SCRATCH/c2" config --get core.hooksPath) == .githooks ]]
  bash "$SCRATCH/c2/install.sh" --yes --switch-repo --only claude,rules </dev/null >/dev/null 2>&1 || true
  if grep -q '^at ' "$m"; then false; fi
  bash "$SCRATCH/c2/install.sh" --yes --only claude </dev/null >/dev/null 2>&1 || true
  grep -q "^at $SCRATCH/c2"$'\t' "$m"
  at="$(grep '^at ' "$m")"
  git -C "$SCRATCH/c2" commit -qm 2 --allow-empty
  bash "$SCRATCH/c2/install.sh" --yes --only cursor </dev/null >/dev/null 2>&1 || true
  [[ $(grep '^at ' "$m") == "$at" ]] # Claude Code's files are on this machine too, and may be behind
  bash "$SCRATCH/c2/install.sh" --yes --only cursor,claude </dev/null >/dev/null 2>&1 || true
  [[ $(grep '^at ' "$m") == "at $SCRATCH/c2"$'\t'"$(git -C "$SCRATCH/c2" rev-parse HEAD)" ]]
  bash "$SCRATCH/c2/install.sh" --uninstall --yes --only cursor </dev/null >/dev/null 2>&1
  grep -q '^at ' "$m"
  bash "$SCRATCH/c2/install.sh" --uninstall --yes --only claude </dev/null >/dev/null 2>&1
  if grep -q '^at ' "$m"; then false; fi # nothing left, though --only named one tool
  # A .git that takes no config: a warning, and the install goes on.
  git -C "$SCRATCH/c2" config --unset core.hooksPath
  : >"$SCRATCH/c2/.git/config.lock"
  out="$(bash "$SCRATCH/c2/install.sh" --yes --tools claude </dev/null 2>&1 || true)" # --tools: the two uninstalls left no tool chosen
  grep -q 'not turned on' <<<"$out"
  grep -q "^at $SCRATCH/c2"$'\t' "$m"
  bash "$SCRATCH/c2/install.sh" --uninstall --yes </dev/null >/dev/null 2>&1
  if grep -q '^at ' "$m"; then false; fi
)
rm -rf "${SCRATCH:?}/c" "${SCRATCH:?}/c1" "${SCRATCH:?}/c2" "${SCRATCH:?}/downloads"

# The rm guard: the hook's own asserts, its answer to real PreToolUse input, and its settings.json
# entry, added once next to foreign hooks and undone, so the homes come back as they were.
if command -v python3 >/dev/null; then
  mkdir -p "$SCRATCH/ctmp"
  CLAUDE_CODE_TMPDIR="$SCRATCH/ctmp" python3 "$REPO/bootstrap/claude-code/hooks/rm-fora-do-temp.py" --selftest >/dev/null
  t="$SCRATCH/ctmp/claude-$(id -u)"
  pre() { jq -nc --arg c "$1" --arg d "${2:-/}" '{hook_event_name: "PreToolUse", tool_name: "Bash", cwd: $d, tool_input: {command: $c}}' |
    CLAUDE_CODE_TMPDIR="$SCRATCH/ctmp" python3 "$REPO/bootstrap/claude-code/hooks/rm-fora-do-temp.py"; }
  [[ -z $(pre "rm -rf $t/s/x") && -z $(pre "S=$t/s; rm -rf \"\$S/x\"") && -z $(pre "git rm x") ]]
  for c in "rm -rf /etc/x" "rm -rf $t" '\rm -rf /etc/x' '"rm" -rf /etc/x' "'rm' -rf /etc/x" 'sudo -u root rm -rf /etc/x' 'timeout 5 rm /etc/x' "r''m -rf /etc/x" 'r\m -rf /etc/x' "bash -c 'rm -rf /etc/x'" "eval 'rm /etc/x'" 'RM=rm; $RM -rf /etc/x' $'r\\\nm -rf /etc/x' $'git status # note\nrm /etc/x'; do
    pre "$c" | jq -e '.hookSpecificOutput.permissionDecision == "ask"' >/dev/null
  done
  # A target the hook cannot see is refused, with how to write it; one visible target next to it does not turn that into a question.
  for c in 'rm -rf "$(pwd)/x"' "rm \`pwd\`" 'for f in a; do rm "$f"; done' 'find . | xargs -0 rm' "cd $t/s && rm -rf ../../../etc" 'pushd /etc && rm x' \
    "S='$t/a /etc'; rm -rf \$S" "rm -rf $t/{a,../etc}" 'rm /etc/x "$D"'; do
    pre "$c" | jq -e '.hookSpecificOutput | .permissionDecision == "deny" and (.permissionDecisionReason | contains("literal absolute path"))' >/dev/null
  done
  # A quoted heredoc is text when it goes to a file, commands when something can run it.
  [[ -z $(pre "cat > x.sh <<'EOF'"$'\n''rm -rf "$D"'$'\nEOF') ]]
  pre "{ cat <<'EOF'"$'\nrm -rf /etc/x\nEOF\n} | bash' | jq -e '.hookSpecificOutput.permissionDecision == "ask"' >/dev/null
  # Symlinks: what rm reaches, not what the text says.
  mkdir -p "$t" && ln -s /etc "$t/link"
  for c in "rm -rf $t/link/" "rm -rf $t/link/*" "rm -rf $t/link/x"; do
    pre "$c" | jq -e '.hookSpecificOutput.permissionDecision == "ask"' >/dev/null
  done
  [[ -z $(pre "rm $t/link") ]]
  # After a cd in the same command, a relative target is refused: the folder it starts from is not the session's.
  [[ -z $(pre "rm -rf x" "$t/s") ]]
  pre "cd /etc && rm -rf x" "$t/s" | jq -e '.hookSpecificOutput.permissionDecision == "deny"' >/dev/null
  (
    export CLAUDE_HOME="$SCRATCH/rg/claude" AGENTS_HOME="$SCRATCH/rg/agents" ASSUME_YES=1
    mkdir -p "$CLAUDE_HOME/hooks" "$AGENTS_HOME"
    : >"$AGENTS_HOME/$MANIFEST"
    printf '{"model":"opus","hooks":{"PreToolUse":[{"matcher":"Edit","hooks":[{"type":"command","command":"mine"}]}]}}\n' >"$CLAUDE_HOME/settings.json"
    cp "$REPO/bootstrap/claude-code/$RM_GUARD" "$CLAUDE_HOME/$RM_GUARD"
    before="$(snapshot "$SCRATCH/rg")"
    claude_hook && rm_guard add && rm_guard add
    jq -e '.model == "opus" and .hooks.PreToolUse[0].hooks[0].command == "mine" and (.hooks.PreToolUse | length) == 3' "$CLAUDE_HOME/settings.json"
    [[ $(jq -r '.hooks.PreToolUse[2].hooks[0].command' "$CLAUDE_HOME/settings.json") == "python3 $CLAUDE_HOME/$RM_GUARD" ]]
    MODE=uninstall
    rm_guard remove && remove_hook "$CLAUDE_HOME/settings.json" "$CLAUDE_RTK_HOOK_PRESENT" "$CLAUDE_RTK_HOOK_REMOVE" "$CLAUDE_RTK_HOOK_MERGE"
    [[ $(snapshot "$SCRATCH/rg") == "$before" ]]
    # A missing settings.json: both entries create it, and the uninstall leaves no file and no .bak.
    MODE=install
    mv "$CLAUDE_HOME/settings.json" "$SCRATCH/rg/kept.json"
    claude_hook && rm_guard add
    MODE=uninstall
    rm_guard remove && remove_hook "$CLAUDE_HOME/settings.json" "$CLAUDE_RTK_HOOK_PRESENT" "$CLAUDE_RTK_HOOK_REMOVE" "$CLAUDE_RTK_HOOK_MERGE"
    [[ ! -e $CLAUDE_HOME/settings.json && ! -e $CLAUDE_HOME/settings.json.bak ]]
    # The same file made by the rm guard, and the RTK hook added on a later run: no .bak of the stack's own file, so the uninstall leaves nothing.
    MODE=install
    rm_guard add
    [[ $(claude_hook) == *"the stack made $CLAUDE_HOME/settings.json, so no backup"* && ! -e $CLAUDE_HOME/settings.json.bak ]]
    MODE=uninstall
    rm_guard remove && remove_hook "$CLAUDE_HOME/settings.json" "$CLAUDE_RTK_HOOK_PRESENT" "$CLAUDE_RTK_HOOK_REMOVE" "$CLAUDE_RTK_HOOK_MERGE"
    [[ ! -e $CLAUDE_HOME/settings.json && ! -e $CLAUDE_HOME/settings.json.bak && ! -s $AGENTS_HOME/$MANIFEST ]]
    # Without python3 on the PATH the entry is not added: it would fail on every shell command.
    MODE=install
    mkdir -p "$SCRATCH/rg/nopy" && ln -s "$(command -v jq)" "$SCRATCH/rg/nopy/jq"
    [[ $(PATH="$SCRATCH/rg/nopy" rm_guard add 2>&1) == *"python3 is not on the PATH"* && ! -e $CLAUDE_HOME/settings.json ]]
    # Nor in Git Bash, where another agent would fail on its /c/ path and block every command.
    for os in msys cygwin; do # Git for Windows 2.56 says cygwin
      [[ $(OSTYPE=$os rm_guard add 2>&1) == *"not for native Windows"* && $(OSTYPE=$os away_mode add 2>&1) == *"not for native Windows"* && ! -e $CLAUDE_HOME/settings.json ]]
    done
    # Nor with one that does not run, as the Microsoft Store shortcut on Windows.
    mkdir -p "$SCRATCH/rg/fakepy" && printf '#!/bin/sh\nexit 49\n' >"$SCRATCH/rg/fakepy/python3" && chmod +x "$SCRATCH/rg/fakepy/python3"
    [[ $(PATH="$SCRATCH/rg/fakepy:$PATH" rm_guard add 2>&1) == *"python3 on the PATH does not run"* && ! -e $CLAUDE_HOME/settings.json ]]
    # An entry written by hand for the same file counts as present, and the uninstall keeps it.
    MODE=install
    printf '{"hooks":{"PreToolUse":[{"matcher":"Bash","hooks":[{"type":"command","command":"python3 ~/.claude/hooks/rm-fora-do-temp.py"}]}]}}\n' >"$CLAUDE_HOME/settings.json"
    [[ $(rm_guard add) == *"rm guard hook present in"* && ! -e $CLAUDE_HOME/settings.json.bak ]]
    MODE=uninstall rm_guard remove
    jq -e "$RM_GUARD_PRESENT" "$CLAUDE_HOME/settings.json"
  ) </dev/null >/dev/null
  # Away mode: the hook's own checks, then its two entries (every git push, every approval prompt), added
  # once next to a foreign hook and undone, so the home comes back as it was.
  python3 "$REPO/bootstrap/claude-code/$AWAY" --selftest >/dev/null
  python3 "$REPO/bootstrap/claude-code/skills/gnome-screen/gnome_screen.py" --selftest >/dev/null
  (
    export CLAUDE_HOME="$SCRATCH/am/claude" AGENTS_HOME="$SCRATCH/am/agents" ASSUME_YES=1
    mkdir -p "$CLAUDE_HOME/hooks" "$AGENTS_HOME"
    : >"$AGENTS_HOME/$MANIFEST"
    printf '{"model":"opus","hooks":{"PreToolUse":[{"matcher":"Edit","hooks":[{"type":"command","command":"mine"}]}]}}\n' >"$CLAUDE_HOME/settings.json"
    cp "$REPO/bootstrap/claude-code/$AWAY" "$CLAUDE_HOME/$AWAY"
    before="$(snapshot "$SCRATCH/am")"
    away_mode add && away_mode add
    jq -e --arg c "python3 $CLAUDE_HOME/$AWAY" '{type: "command", command: $c} as $e | .model == "opus" and (.hooks.PreToolUse | length == 2 and .[1].matcher == "Bash" and .[1].hooks == [$e + {if: "Bash(*git*push*)"}]) and .hooks.PermissionRequest == [{matcher: "*", hooks: [$e]}]' "$CLAUDE_HOME/settings.json"
    new="$(snapshot "$SCRATCH/am")"
    MODE=uninstall away_mode remove
    [[ $(snapshot "$SCRATCH/am") == "$before" ]]
    # The tool entry of v2.1.x ran on every call: an install puts the narrow one in its place, in one
    # change, so a dry run shows it whole and a no leaves the old one.
    MODE=install
    away_mode_jq
    AWAY_PRE_MERGE='.hooks.PreToolUse += [{"matcher": "*", "hooks": [{"type": "command", "command": "python3 '"$CLAUDE_HOME/$AWAY"'"}]}]'
    add_hook "$CLAUDE_HOME/settings.json" "$AWAY_PRE_PRESENT" "$AWAY_PRE_MERGE" "away mode tool hook" "$CLAUDE_HOME/settings.json#away-mode-tool"
    jq -e "$AWAY_OLD" "$CLAUDE_HOME/settings.json"
    old="$(cat "$CLAUDE_HOME/settings.json")"
    [[ $(DRY_RUN=1 away_mode add) == *'Bash(*git*push*)'* ]]
    ASSUME_YES=0 away_mode add 2>/dev/null
    jq -e --argjson old "$old" '.hooks.PreToolUse == $old.hooks.PreToolUse' "$CLAUDE_HOME/settings.json"
    away_mode add
    [[ $(snapshot "$SCRATCH/am") == "$new" ]]
    MODE=uninstall away_mode remove
    [[ $(snapshot "$SCRATCH/am") == "$before" ]]
    # A missing settings.json: the entries create it, and the uninstall leaves no file, no .bak and an empty manifest.
    MODE=install
    rm "$CLAUDE_HOME/settings.json"
    away_mode add
    MODE=uninstall away_mode remove
    [[ ! -e $CLAUDE_HOME/settings.json && ! -e $CLAUDE_HOME/settings.json.bak && ! -s $AGENTS_HOME/$MANIFEST ]]
    # Without python3 on the PATH nothing is added: the entries would fail on every tool call.
    MODE=install
    mkdir -p "$SCRATCH/am/nopy" && ln -s "$(command -v jq)" "$SCRATCH/am/nopy/jq"
    [[ $(PATH="$SCRATCH/am/nopy" away_mode add 2>&1) == *"python3 is not on the PATH"* && ! -e $CLAUDE_HOME/settings.json ]]
  ) </dev/null >/dev/null
  rm -r "${SCRATCH:?}/rg" "${SCRATCH:?}/ctmp" "${SCRATCH:?}/am"
fi

# Claude Code permission rules: opt-in (no terminal, or --yes alone, adds nothing), only the missing
# ones go in and are recorded, a second run finds them present, and the uninstall gives the file back.
(
  export CLAUDE_HOME="$SCRATCH/cp/claude" AGENTS_HOME="$SCRATCH/cp/agents"
  mkdir -p "$CLAUDE_HOME" "$AGENTS_HOME"
  : >"$AGENTS_HOME/$MANIFEST"
  printf '{"model":"opus","permissions":{"allow":["Bash(npm test)","Bash(rtk gain)"],"ask":["Bash(git push *)"],"deny":["Bash(curl *)"]}}\n' >"$CLAUDE_HOME/settings.json"
  before="$(snapshot "$SCRATCH/cp")"
  [[ $(claude_permissions add 2>&1) == *"no terminal, answering no"* ]]
  [[ $(ASSUME_YES=1 claude_permissions add) == *"--yes does not include them"* ]]
  [[ $(DRY_RUN=1 claude_permissions add) == *"would ask to add these permission rules"* ]]
  [[ $(snapshot "$SCRATCH/cp") == "$before" ]]
  CLAUDE_PERMS=1 claude_permissions add >/dev/null
  want="$(jq '.permissions.allow | length' "$REPO/bootstrap/claude-code/permissions.json")"
  asks="$(jq '.permissions.ask | length' "$REPO/bootstrap/claude-code/permissions.json")"
  denies="$(jq '.permissions.deny | length' "$REPO/bootstrap/claude-code/permissions.json")"
  # The rules the file already has (rtk gain, git push *) are not doubled, and the stack's go after the user's.
  jq -e --argjson n "$want" --argjson a "$asks" --argjson d "$denies" '.model == "opus" and .permissions.ask[0] == "Bash(git push *)" and (.permissions.ask | length) == $a and .permissions.allow[0:2] == ["Bash(npm test)","Bash(rtk gain)"] and (.permissions.allow | length) == $n + 1 and .permissions.deny[0] == "Bash(curl *)" and (.permissions.deny | length) == $d + 1' "$CLAUDE_HOME/settings.json" >/dev/null
  [[ $(grep -c '^allow ' "$AGENTS_HOME/$MANIFEST") == $((want - 1)) && $(grep -c '^ask ' "$AGENTS_HOME/$MANIFEST") == $((asks - 1)) && $(grep -c '^deny ' "$AGENTS_HOME/$MANIFEST") == "$denies" ]]
  if grep -qF -e 'allow:Bash(rtk gain)' -e 'ask:Bash(git push *)' "$AGENTS_HOME/$MANIFEST"; then false; fi
  # A push with git options before it (git -C <dir> push) asks too: Bash(git push *) misses it.
  jq -e '.permissions.ask | index("Bash(git -* push)") != null and index("Bash(git -* push *)") != null' "$REPO/bootstrap/claude-code/permissions.json" >/dev/null
  # No Bash(rtk *): it would let rtk git push and rtk proxy <anything> run (rtk-ai/rtk#4649). No Bash(git remote *): it matches git remote add.
  # Every ask and deny rule in both forms, plain and rtk: the RTK hook rewrites the command, and an ask rule in the plain form misses the rewrite (rtk-ai/rtk#4644).
  jq -e '.permissions | (.allow | index("Bash(rtk *)") == null and index("Bash(git remote *)") == null) and
    ((.ask + .deny) as $r | ([$r[] | select(startswith("Bash(rtk ") | not) | "Bash(rtk " + .[5:]] - $r) == [] and ([$r[] | select(startswith("Bash(rtk ")) | "Bash(" + .[9:]] - $r) == [])' "$REPO/bootstrap/claude-code/permissions.json" >/dev/null
  [[ $(CLAUDE_PERMS=1 claude_permissions add) == *"are present in"* ]]
  MODE=uninstall ASSUME_YES=1 claude_permissions remove >/dev/null
  [[ $(snapshot "$SCRATCH/cp") == "$before" ]]
  # A missing settings.json: --claude-permissions makes it, and the uninstall removes it.
  mv "$CLAUDE_HOME/settings.json" "$SCRATCH/cp.json"
  CLAUDE_PERMS=1 claude_permissions add >/dev/null
  cmp -s <(jq -S . "$CLAUDE_HOME/settings.json") <(jq -S . "$REPO/bootstrap/claude-code/permissions.json")
  MODE=uninstall claude_permissions remove >/dev/null
  [[ ! -e $CLAUDE_HOME/settings.json && ! -s $AGENTS_HOME/$MANIFEST ]]
  # Invalid JSON stops it with the file untouched; a symlinked settings.json gets the rules to add by hand, and nothing is written through it.
  printf '{"model":' >"$CLAUDE_HOME/settings.json"
  if (CLAUDE_PERMS=1 claude_permissions add) 2>"$SCRATCH/cp/err"; then false; fi
  grep -q 'not a valid JSON object' "$SCRATCH/cp/err" && [[ $(cat "$CLAUDE_HOME/settings.json") == '{"model":' && ! -s $AGENTS_HOME/$MANIFEST ]]
  echo '{"model":"opus"}' >"$SCRATCH/cp/real.json" && ln -sf "$SCRATCH/cp/real.json" "$CLAUDE_HOME/settings.json"
  [[ $(CLAUDE_PERMS=1 claude_permissions add 2>&1) == *"add the permission rules yourself to $SCRATCH/cp/real.json"* ]]
  [[ $(cat "$SCRATCH/cp/real.json") == '{"model":"opus"}' && -L $CLAUDE_HOME/settings.json && ! -s $AGENTS_HOME/$MANIFEST ]]
  rm "$CLAUDE_HOME/settings.json"
  # permissions.json itself is never copied into ~/.claude/.
  copy_stack_files >/dev/null
  [[ ! -e $CLAUDE_HOME/permissions.json ]]
) </dev/null
rm -r "${SCRATCH:?}/cp" "${SCRATCH:?}/cp.json"

# Optional tools. Each case runs the real script from a copy of the repo without .git (so no git
# hooks to turn on), against a home where the person already has their own config of every tool,
# their own skills in ~/.agents/skills/ and every agent CLI on the PATH. Stubs: npx notes its
# arguments, curl serves the fake Ponytail (pbin), copier answers with the pinned version.
mkdir -p "$SCRATCH/x" "$SCRATCH/xbin"
cp -a "$REPO/bootstrap" "$REPO/install.sh" "$SCRATCH/x/"
for t in $TOOLS; do
  printf '#!/bin/sh\nexit 0\n' >"$SCRATCH/xbin/$(tool_fact "$t" T_BIN)"
done
printf '#!/bin/sh\nexit 0\n' >"$SCRATCH/xbin/fake-cli"
# BSD find prints dir//file for a path that ends in "/", and the manifest would then never match: this one refuses such a path.
printf '#!/bin/sh\nfor a; do case $a in -*) break ;; */) echo "find: $a ends in /" >&2; exit 64 ;; esac; done\nexec %s "$@"\n' "$(command -v find)" >"$SCRATCH/xbin/find"
printf '#!/bin/sh\necho "copier %s"\n' "$COPIER_PIN" >"$SCRATCH/xbin/copier"
fake_npx "$SCRATCH/xbin"
chmod +x "$SCRATCH"/xbin/*
XPATH="$SCRATCH/xbin:$SCRATCH/pbin:$SCRATCH/rtkbin:$PATH"
# xhome dir: points the homes at dir and gives each tool, and ~/.agents/skills/, files of the person's own.
# Every tool: its home is dir/<name>, through its <NAME>_HOME variable, with a skill of the person's.
xhome() {
  local t
  export AGENTS_HOME="$1/agents"
  for t in $TOOLS; do
    export "$(tr '[:lower:]' '[:upper:]' <<<"$t")_HOME=$1/$t"
    mkdir -p "$1/$t/skills/mine" && echo mine >"$1/$t/skills/mine/SKILL.md"
    [[ $(tool_fact "$t" T_HOME) == "$1/$t" ]]
  done
  mkdir -p "$CURSOR_HOME/rules" "$CLAUDE_HOME/rules" "$KIRO_HOME/steering" "$KIRO_HOME/agents" "$KIRO_HOME/settings" "$AGENTS_HOME/skills/mine"
  echo mine | tee "$CURSOR_HOME/rules/mine.mdc" "$CLAUDE_HOME/rules/mine.md" \
    "$KIRO_HOME/steering/mine.md" "$KIRO_HOME/agents/executor.md" "$KIRO_HOME/settings/permissions.yaml" "$AGENTS_HOME/skills/mine/SKILL.md" >/dev/null
  echo '{"version":1,"hooks":{"stop":[{"command":"mine"}]}}' >"$CURSOR_HOME/hooks.json"
  echo '{"model":"opus"}' >"$CLAUDE_HOME/settings.json"
}
# oldhome dir "tools": xhome, plus what a version of the stack from before the tools were chosen left
# there for those tools: a manifest with no tools line, the shared skills once in ~/.agents/skills/ with a
# link each in ~/.claude/skills/, and Matt's skills the same way.
oldhome() {
  xhome "$1"
  export PATH="$XPATH"
  (
    REPO="${XREPO:-$SCRATCH/x}" CHOSEN="$2" ASSUME_YES=1 ONLY_PIECES=" rules rtk away-mode sessoes"
    : >"$AGENTS_HOME/$MANIFEST"
    copy_stack_files && for_tools tool_do settings add && install_ponytail
    while IFS= read -r -d '' src; do copy_file "$src" "$AGENTS_HOME/skills/${src#"$REPO/bootstrap/shared/skills/"}"; done < <(find "$REPO/bootstrap/shared/skills" -type f -print0)
    mkdir "$AGENTS_HOME/skills/setup-matt-pocock-skills"
    for name in update-stack troglodita setup-matt-pocock-skills; do ln -s "$AGENTS_HOME/skills/$name" "$CLAUDE_HOME/skills/$name" && record link "$CLAUDE_HOME/skills/$name"; done
  ) </dev/null >/dev/null 2>&1
  if grep -q '^tools ' "$AGENTS_HOME/$MANIFEST"; then false; fi
}
# rest_of tool: the other tools, as the "left alone" list names them.
rest_of() { local r=" $TOOLS "; r="${r/ $1 / }"; r="${r# }"; r="${r% }"; printf '%s\n' "${r// /, }"; }
# others tool: a snapshot of what every tool but the given one loads: its home, and ~/.agents/skills/,
# which Cursor and Kiro read by themselves.
others() {
  local o
  for o in $TOOLS; do if [[ $o != "$1" ]]; then snapshot "$(tool_fact "$o" T_HOME)"; fi; done
  snapshot "$AGENTS_HOME/skills"
}
# loads tool: the names of the skills the tool can load, from its own folder and, for one that reads
# it, from ~/.agents/skills/.
loads() {
  local dirs d f
  dirs="$(tool_fact "$1" T_SKILLS)"
  if [[ -n $(tool_fact "$1" T_SHARED) ]]; then dirs+=$'\n'"$AGENTS_HOME/skills"; fi
  while IFS= read -r d; do
    for f in "$d"/*/SKILL.md; do [[ ! -f $f ]] || basename "$(dirname "$f")"; done
  done <<<"$dirs" | sort -u
}
# plan out: the changes a run lists and its warnings, spelled the same for a dry run and a real one.
plan() { sed -nE -e 's/^==> (would |done: )?(install|remove)(ed)? /\2 /p' -e '/^WARN: (stdin|no terminal)/d' -e '/^WARN/p' <<<"$1" | sort; }

# [one] One tool chosen, each in turn: what the other tools load stays byte for byte, the manifest and the
# output name no other tool beyond the one line that lists them as left alone, and the choice is
# remembered: a second run, with --yes and no flag, keeps to it.
for t in $TOOLS; do
  (
    xhome "$SCRATCH/x1-$t"
    export PATH="$XPATH"
    rm -f "$SCRATCH/npx.log"
    before="$(others "$t")"
    out="$(XDG_STATE_HOME="$SCRATCH/xdg-$t" bash "$SCRATCH/x/install.sh" --yes --personal-rules --tools "$t" </dev/null 2>&1)"
    [[ $(others "$t") == "$before" && ! -e $SCRATCH/xdg-$t ]]
    home="$(tool_fact "$t" T_HOME)"
    cmp -s "$REPO/bootstrap/shared/skills/update-stack/SKILL.md" "$(tool_fact "$t" T_SKILLS)/update-stack/SKILL.md"
    [[ -n $(find "$home" -name 'ponytail.md*') && -n $(find "$home" -name 'pt-br.md*') && $(cat "$(tool_fact "$t" T_SKILLS)/mine/SKILL.md") == mine ]]
    grep -qx "tools $t" "$AGENTS_HOME/$MANIFEST"
    if grep -q '//' "$AGENTS_HOME/$MANIFEST"; then false; fi
    grep -q "^==> tools of this machine: $t (left alone: " <<<"$out"
    for o in $TOOLS; do
      [[ $o != "$t" ]] || continue
      if grep -qF "$(tool_fact "$o" T_HOME)/" "$AGENTS_HOME/$MANIFEST"; then false; fi
      # The script's own lines only: a diff it shows quotes the file, and Kiro's files mention Claude Code.
      if grep -qF -e "$(tool_fact "$o" T_NAME)" -e "$(tool_fact "$o" T_HOME)" < <(grep -E '^(==>|WARN:|ERROR:|      )' <<<"$out"); then false; fi
    done
    # Matt's skills, whichever the tool: the skills CLI fetches them into a temporary HOME, not the
    # person's, and the chosen tool alone gets a copy; a skill of that name already there stays.
    [[ $(cat "$SCRATCH/npx.log") == "--yes $SKILLS_CLI add $MATT_SKILLS -g -a claude-code --copy -y"$'\n'"HOME="* && $(cat "$SCRATCH/npx.log") != *"HOME=$HOME"* && $(cat "$SCRATCH/npx.log") != *"USERPROFILE is not HOME"* ]]
    [[ $(cat "$(tool_fact "$t" T_SKILLS)/tdd/SKILL.md") == tdd && ! -e $HOME/.claude && ! -e $HOME/.agents ]]
    rm -r "$(tool_fact "$t" T_SKILLS)/setup-matt-pocock-skills" && echo mine >"$(tool_fact "$t" T_SKILLS)/tdd/SKILL.md"
    bash "$SCRATCH/x/install.sh" --yes --only skills </dev/null >/dev/null 2>&1
    [[ $(cat "$(tool_fact "$t" T_SKILLS)/tdd/SKILL.md") == mine && -e $(tool_fact "$t" T_SKILLS)/setup-matt-pocock-skills/SKILL.md ]]
    rm "$SCRATCH/npx.log"
    out="$(bash "$SCRATCH/x/install.sh" --yes </dev/null 2>&1)"
    [[ $(others "$t") == "$before" ]]
    grep -q "^==> tools of this machine: $t (left alone: " <<<"$out"
    grep -qx "tools $t" "$AGENTS_HOME/$MANIFEST"
    [[ ! -e $SCRATCH/npx.log ]]
  )
done

# [old] A machine installed by an older version (oldhome), with Kiro left out: the update asks nothing
# and stops nowhere. The tools the manifest has files of stay chosen (not Kiro for having kiro-cli on
# the PATH), and one warning says how to move the old skills. The move itself is [move].
(
  xhome "$SCRATCH/x5"
  kiro0="$(snapshot "$KIRO_HOME")"
  oldhome "$SCRATCH/x5" "cursor claude"
  rm -f "$SCRATCH/npx.log"
  out="$(bash "$SCRATCH/x/install.sh" --yes </dev/null 2>&1)"
  [[ $(grep -c '^WARN' <<<"$out") == 1 && ! -e $SCRATCH/npx.log && $(snapshot "$KIRO_HOME") == "$kiro0" ]]
  grep -q "^WARN: an older version of the stack put its skills in $AGENTS_HOME/skills/. .*: ./install.sh --uninstall --only skills (see it first with --dry-run), then ./install.sh\. A tool that this run says it skips" <<<"$out"
  if grep -qE '^ERROR|no terminal|loads the skill' <<<"$out"; then false; fi
  grep -qx "tools cursor claude" "$AGENTS_HOME/$MANIFEST"
  grep -q "^==> tools of this machine: cursor, claude (left alone: kiro" <<<"$out"
)

# [stop] No terminal, no --tools and nothing remembered: the run stops, exit 1, before any write, with or
# without --yes or --dry-run, and says how to choose. At a terminal the first install asks, and takes
# the answer: the CLIs on the PATH are only a hint.
(
  xhome "$SCRATCH/x2"
  export PATH="$XPATH"
  before="$(snapshot "$SCRATCH/x2")"
  for flags in "" --yes --dry-run "--yes --only rules" --personal-rules; do
    rc=0
    # shellcheck disable=SC2086 # flags is a list of options
    out="$(bash "$SCRATCH/x/install.sh" $flags </dev/null 2>&1)" || rc=$?
    [[ $rc == 1 && $out == "ERROR: no tool chosen for this machine yet"*"--tools"*"On the PATH: $TOOLS (a hint, not a choice)"* ]]
    [[ $(snapshot "$SCRATCH/x2") == "$before" ]]
  done
  before="$(others claude)"
  # More answers than questions: a run that asked more than it should would wait at the terminal for ever.
  out="$({ echo claude && printf 'n\n%.0s' {1..99}; } | python3 -c 'import pty, sys; sys.exit(pty.spawn(sys.argv[1:]) >> 8)' bash "$SCRATCH/x/install.sh" --only rules 2>&1)"
  grep -q "Which tools does this machine use? One or more of: $TOOLS, separated" <<<"$out"
  grep -qx "tools claude" "$AGENTS_HOME/$MANIFEST"
  [[ $(others claude) == "$before" && -e $CLAUDE_HOME/rules/workflow-preferences.md ]]
  # A name that is no tool stops it too.
  rm "${AGENTS_HOME:?}/${MANIFEST:?}"
  if out="$({ echo vim && printf 'n\n%.0s' {1..99}; } | python3 -c 'import pty, sys; sys.exit(pty.spawn(sys.argv[1:]) >> 8)' bash "$SCRATCH/x/install.sh" --only rules 2>&1)"; then false; fi
  grep -q "unknown tool 'vim'" <<<"$out"
  [[ ! -e $AGENTS_HOME/$MANIFEST ]]
)

# [drop] One tool, then two, then one again. Dropping a tool (--uninstall --only <tool>) removes only what
# the install recorded for it: the person's own files come back as they were, a stack file they
# changed stays, the other tool is not touched, and the next update leaves the dropped tool alone.
(
  xhome "$SCRATCH/x3"
  export PATH="$XPATH"
  cp "$REPO/bootstrap/kiro/agents/researcher.md" "$KIRO_HOME/agents/" # theirs before the stack, though identical to the stack's: not recorded, so it stays
  kiro0="$(snapshot "$KIRO_HOME")"
  bash "$SCRATCH/x/install.sh" --yes --tools claude </dev/null >/dev/null 2>&1
  [[ $(snapshot "$KIRO_HOME") == "$kiro0" ]]
  bash "$SCRATCH/x/install.sh" --yes --tools kiro </dev/null >/dev/null 2>&1
  grep -qx "tools claude kiro" "$AGENTS_HOME/$MANIFEST"
  cmp -s "$REPO/bootstrap/kiro/agents/executor.md" "$KIRO_HOME/agents/executor.md"
  [[ $(cat "$KIRO_HOME/agents/executor.md.bak") == mine && -e $KIRO_HOME/skills/update-stack/SKILL.md ]]
  echo changed >>"$KIRO_HOME/agents/reviewer.md"
  claude1="$(snapshot "$CLAUDE_HOME")"
  # A dry run of it forgets nothing.
  bash "$SCRATCH/x/install.sh" --uninstall --dry-run --only kiro </dev/null >/dev/null 2>&1
  grep -qx "tools claude kiro" "$AGENTS_HOME/$MANIFEST"
  bash "$SCRATCH/x/install.sh" --uninstall --yes --only kiro </dev/null >/dev/null 2>&1
  grep -qx "tools claude" "$AGENTS_HOME/$MANIFEST"
  if grep -qF "$KIRO_HOME/" "$AGENTS_HOME/$MANIFEST"; then false; fi
  [[ $(snapshot "$CLAUDE_HOME") == "$claude1" && $(tail -1 "$KIRO_HOME/agents/reviewer.md") == changed ]]
  # Matt's skills stay, as the CLIs do: nothing records them, since only a new fetch could tell a copy the person changed.
  rm -r "$KIRO_HOME/agents/reviewer.md" "$KIRO_HOME/skills/setup-matt-pocock-skills" "$KIRO_HOME/skills/tdd"
  [[ $(snapshot "$KIRO_HOME") == "$kiro0" ]]
  out="$(bash "$SCRATCH/x/install.sh" --yes </dev/null 2>&1)"
  grep -q "^==> tools of this machine: claude (left alone: $(rest_of claude);" <<<"$out"
  [[ $(snapshot "$KIRO_HOME") == "$kiro0" && $(snapshot "$CLAUDE_HOME") == "$claude1" ]]
  # Dropping one piece of a tool does not drop the tool; dropping the last tool leaves none chosen.
  bash "$SCRATCH/x/install.sh" --uninstall --yes --only claude,skills </dev/null >/dev/null 2>&1
  grep -qx "tools claude" "$AGENTS_HOME/$MANIFEST"
  bash "$SCRATCH/x/install.sh" --uninstall --yes --only claude </dev/null >/dev/null 2>&1
  [[ ! -s $AGENTS_HOME/$MANIFEST ]]
  if bash "$SCRATCH/x/install.sh" --yes </dev/null >/dev/null 2>&1; then false; fi
)

# [flags] --uninstall with --tools or --kiro stops before any change, and names the command that drops a
# tool: taken as it reads, it would undo every tool.
(
  xhome "$SCRATCH/x6"
  export PATH="$XPATH"
  bash "$SCRATCH/x/install.sh" --yes --tools claude,kiro </dev/null >/dev/null 2>&1
  before="$(snapshot "$SCRATCH/x6")"
  for flags in "--uninstall --yes --tools kiro" "--kiro --uninstall --yes" "--uninstall --dry-run --tools=kiro"; do
    rc=0
    # shellcheck disable=SC2086 # flags is a list of options
    out="$(bash "$SCRATCH/x/install.sh" $flags </dev/null 2>&1)" || rc=$?
    [[ $rc == 1 && $out == "ERROR: "*"--uninstall --only kiro" && $(snapshot "$SCRATCH/x6") == "$before" ]]
  done
)

# [unchosen] A tool that was never chosen is not read, by the install or by the uninstall: a broken
# hooks.json of Cursor stops neither, and no line names Cursor or Kiro.
(
  xhome "$SCRATCH/x7"
  export PATH="$XPATH"
  echo '{' >"$CURSOR_HOME/hooks.json"
  cp "$REPO/bootstrap/kiro/agents/researcher.md" "$KIRO_HOME/agents/"
  before="$(others claude)"
  bash "$SCRATCH/x/install.sh" --yes --tools claude </dev/null >/dev/null 2>&1
  out="$(bash "$SCRATCH/x/install.sh" --uninstall --yes </dev/null 2>&1)"
  if grep -qF -e "$CURSOR_HOME" -e "$KIRO_HOME" <<<"$out"; then false; fi
  [[ $(others claude) == "$before" && ! -s $AGENTS_HOME/$MANIFEST && ! -e $CLAUDE_HOME/agents ]]
)

# [links] A folder of a chosen tool that is a symlink into another tool's home, or into ~/.agents, is
# not written through: the other tool, chosen or not, would get the files. One warning per folder. A
# link to anywhere else (a dotfiles repo) is followed, and a link in place of one skill is left alone.
for into in kiro agents dot; do
  (
    xhome "$SCRATCH/x8"
    export PATH="$XPATH"
    mkdir -p "$SCRATCH/x8/dot/skills/update-stack" "$SCRATCH/x8/dot/rules"
    case $into in
      kiro) skills="$KIRO_HOME/skills" rules="$KIRO_HOME/steering" ;;
      agents) skills="$AGENTS_HOME/skills" rules="$AGENTS_HOME" ;;
      dot) skills="$SCRATCH/x8/dot/skills" rules="$SCRATCH/x8/dot/rules" ;;
    esac
    rm -r "$CLAUDE_HOME/skills" "$CLAUDE_HOME/rules"
    ln -s "$skills" "$CLAUDE_HOME/skills" && ln -s "$rules" "$CLAUDE_HOME/rules"
    before="$(others claude)"
    rm -f "$SCRATCH/npx.log"
    out="$(bash "$SCRATCH/x/install.sh" --yes --tools claude </dev/null 2>&1)"
    if [[ $into == dot ]]; then
      cmp -s "$REPO/bootstrap/shared/skills/troglodita/SKILL.md" "$SCRATCH/x8/dot/skills/troglodita/SKILL.md" && [[ -e $SCRATCH/x8/dot/rules/workflow-preferences.md && -e $SCRATCH/x8/dot/skills/tdd/SKILL.md ]]
      if grep -q 'it leads into' <<<"$out"; then false; fi
    else
      [[ $(grep -c "^WARN: skipped $CLAUDE_HOME/skills for Claude Code: it leads into" <<<"$out") == 1 && $(grep -c "^WARN: skipped $CLAUDE_HOME/rules for Claude Code" <<<"$out") == 1 ]]
      if grep -qF -e "$CLAUDE_HOME/skills/" -e "$CLAUDE_HOME/rules/" "$AGENTS_HOME/$MANIFEST"; then false; fi
      # Matt's skills could not land there either, so the CLI is not run for them, in any run.
      [[ -e $CLAUDE_HOME/agents/executor.md && ! -e $SCRATCH/npx.log ]]
    fi
    [[ $(others claude) == "$before" ]]
  )
  rm -r "${SCRATCH:?}/x8"
done
(
  xhome "$SCRATCH/x8"
  export PATH="$XPATH"
  mkdir -p "$SCRATCH/x8/dot/update-stack" && echo theirs >"$SCRATCH/x8/dot/update-stack/SKILL.md" && ln -s "$SCRATCH/x8/dot/update-stack" "$CLAUDE_HOME/skills/update-stack"
  out="$(bash "$SCRATCH/x/install.sh" --yes --tools claude </dev/null 2>&1)"
  [[ $(cat "$SCRATCH/x8/dot/update-stack/SKILL.md") == theirs && $(find "$SCRATCH/x8/dot" -type f | wc -l) == 1 ]]
  [[ $(grep -c "^WARN: skipped the skill update-stack of Claude Code" <<<"$out") == 1 ]]
  # The whole home of a tool as a link into another tool's: nothing of that tool is installed.
  rm -r "$KIRO_HOME" && ln -s "$CURSOR_HOME" "$KIRO_HOME"
  before="$(snapshot "$CURSOR_HOME")"
  out="$(bash "$SCRATCH/x/install.sh" --yes --tools kiro </dev/null 2>&1)"
  [[ $(snapshot "$CURSOR_HOME") == "$before" && $(grep -c "^WARN: skipped $KIRO_HOME for Kiro CLI" <<<"$out") == 1 ]]
  # A hook config that is a link into a folder that does not exist: the hint, not a failed readlink -f.
  rm "$CLAUDE_HOME/settings.json" && ln -s "$SCRATCH/x8/none/dir/settings.json" "$CLAUDE_HOME/settings.json"
  out="$(bash "$SCRATCH/x/install.sh" --yes --tools claude </dev/null 2>&1)"
  grep -q "^WARN: add the RTK hook yourself: .*$SCRATCH/x8/none/dir/settings.json" <<<"$out"
  # ~/.agents as a link to nowhere: the manifest has no place, so the dry run stops as the real run does.
  rm -r "$AGENTS_HOME" && ln -s "$SCRATCH/x8/nowhere" "$AGENTS_HOME"
  before="$(snapshot "$SCRATCH/x8")"
  for flags in --dry-run --yes; do
    if out="$(bash "$SCRATCH/x/install.sh" "$flags" --tools claude </dev/null 2>&1)"; then false; fi
    grep -q "^ERROR: $AGENTS_HOME is a link to $SCRATCH/x8/nowhere, which does not exist: nothing changed" <<<"$out"
    [[ $(snapshot "$SCRATCH/x8") == "$before" ]]
  done
)

# [upgrade] The update of an older machine (oldhome), one row per layout or way of running it. The
# install moves nothing by itself, so in every row: (a) each skill a chosen tool could load, it still
# can; (b) ~/.agents/skills/, the old links and the home of a tool not chosen are the same, byte for
# byte and link for link; (c) the dry run lists what the real run then does, and the same warnings;
# (d) the second run changes nothing.
for row in plain cursor-link claude-link claude-kiro dangling home-link no-kiro no-claude only-claude no-terminal; do
  (
    tools="cursor claude" flags="" yes=--yes XREPO="$SCRATCH/x"
    case $row in
      plain | no-kiro | no-claude) tools="cursor claude kiro" ;;
      home-link) tools=claude ;;
      only-claude) flags="--only claude" ;;
      no-terminal) yes="" ;;
    esac
    WORK="$SCRATCH/u-$row.work" && mkdir "$WORK" # the rows run side by side
    # The repo lost a tool's folder (a copier answer) after the machine was installed from it.
    case $row in no-*) XREPO="$SCRATCH/u-$row.repo" && cp -a "$SCRATCH/x" "$XREPO" ;; esac
    oldhome "$SCRATCH/u-$row" "$tools"
    case $row in
      cursor-link) rm -r "$CURSOR_HOME/skills" && ln -s "$AGENTS_HOME/skills" "$CURSOR_HOME/skills" ;;
      claude-link) rm -r "$CLAUDE_HOME/skills" && ln -s "$AGENTS_HOME/skills" "$CLAUDE_HOME/skills" ;;
      # Claude Code's folder is Kiro's, and Kiro is not chosen.
      claude-kiro) rm -r "$CLAUDE_HOME/skills/mine" && mv "$CLAUDE_HOME"/skills/* "$KIRO_HOME/skills/" && rmdir "$CLAUDE_HOME/skills" && ln -s "$KIRO_HOME/skills" "$CLAUDE_HOME/skills" ;;
      dangling) rm -r "$CLAUDE_HOME/rules" && ln -s "$SCRATCH/u-$row/nowhere" "$CLAUDE_HOME/rules" ;;
      # The home of a tool not chosen is a link to the chosen one's: the chosen one is still installed.
      home-link) rm -r "$CURSOR_HOME" && ln -s "$CLAUDE_HOME" "$CURSOR_HOME" ;;
      no-kiro) rm -r "$XREPO/bootstrap/kiro" ;;
      no-claude) rm -r "$XREPO/bootstrap/claude-code" ;;
    esac
    # kept: ~/.agents/skills/, the links in each tool's skills folder, and the tools outside the row
    # (a home that is a link is its target, not its content).
    kept() {
      local t h
      snapshot "$AGENTS_HOME/skills"
      for t in $TOOLS; do
        h="$(tool_fact "$t" T_HOME)"
        if [[ " $tools " == *" $t "* ]]; then
          find "$h/skills" -maxdepth 1 -type l -exec sh -c 'for l; do printf "%s -> %s\n" "$l" "$(readlink "$l")"; done' _ {} + | sort
        elif [[ -L $h ]]; then readlink "$h"; else snapshot "$h"; fi
      done
    }
    for t in $tools; do loads "$t" >"$SCRATCH/u-$row.$t"; done
    [[ -s $SCRATCH/u-$row.claude ]]
    before="$(kept)" && all="$(snapshot "$SCRATCH/u-$row")"
    # shellcheck disable=SC2086 # flags and yes are word lists, empty in most rows
    dry="$(bash "$XREPO/install.sh" --dry-run $flags </dev/null 2>&1)"
    [[ $(snapshot "$SCRATCH/u-$row") == "$all" ]]
    # shellcheck disable=SC2086
    real="$(bash "$XREPO/install.sh" $yes $flags </dev/null 2>&1)"
    for t in $tools; do [[ -z $(loads "$t" | comm -13 - "$SCRATCH/u-$row.$t") ]]; done # (a)
    [[ $(kept) == "$before" ]]                                                      # (b)
    diff <(plan "$dry") <(plan "$real")                                             # (c)
    [[ $(grep -c '^WARN: an older version of the stack put its skills' <<<"$real") == 1 ]]
    if grep -q 'skipped the skill' <<<"$real"; then false; fi
    if [[ $row == home-link ]] && grep -q "^WARN: skipped $CLAUDE_HOME for" <<<"$real"; then false; fi
    all="$(snapshot "$SCRATCH/u-$row")"
    # shellcheck disable=SC2086
    bash "$XREPO/install.sh" $yes $flags </dev/null >/dev/null 2>&1
    [[ $(snapshot "$SCRATCH/u-$row") == "$all" ]] # (d)
  ) &
done
for pid in $(jobs -p); do wait "$pid"; done
# [move] The two commands the warning names. The uninstall of the skills takes the old copies file by
# file and the old links, leaves a file the person changed, Matt's skills and the choice of tools; the
# install then gives each chosen tool its own copy, and says nothing more about old skills.
(
  oldhome "$SCRATCH/x9" "cursor claude kiro"
  echo mine >>"$AGENTS_HOME/skills/troglodita/SKILL.md"
  bash "$SCRATCH/x/install.sh" --uninstall --only skills --yes </dev/null >/dev/null 2>&1
  [[ ! -e $AGENTS_HOME/skills/update-stack && $(tail -1 "$AGENTS_HOME/skills/troglodita/SKILL.md") == mine && -e $AGENTS_HOME/skills/mine/SKILL.md ]]
  [[ ! -L $CLAUDE_HOME/skills/update-stack && ! -L $CLAUDE_HOME/skills/troglodita && -L $CLAUDE_HOME/skills/setup-matt-pocock-skills && -d $AGENTS_HOME/skills/setup-matt-pocock-skills ]]
  if grep -qF "$AGENTS_HOME/skills/" "$AGENTS_HOME/$MANIFEST"; then false; fi
  out="$(bash "$SCRATCH/x/install.sh" --yes </dev/null 2>&1)"
  if grep -q '^WARN' <<<"$out"; then false; fi
  grep -qx "tools cursor claude kiro" "$AGENTS_HOME/$MANIFEST"
  # The older version installed the optional pieces on its own: they are not of `skills`, so they stay.
  [[ -e $CLAUDE_HOME/skills/sessoes/SKILL.md && -e $CLAUDE_HOME/skills/away-mode/SKILL.md && -e $CLAUDE_HOME/$AWAY ]]
  for t in cursor claude kiro; do cmp -s "$REPO/bootstrap/shared/skills/update-stack/SKILL.md" "$(tool_fact "$t" T_SKILLS)/update-stack/SKILL.md"; done
  # The skill the person changed is theirs: the tools that read it there get no second copy, and are told.
  cmp -s "$REPO/bootstrap/shared/skills/troglodita/SKILL.md" "$CLAUDE_HOME/skills/troglodita/SKILL.md"
  [[ ! -e $CURSOR_HOME/skills/troglodita && ! -e $KIRO_HOME/skills/troglodita ]]
  grep -q "^==> Kiro CLI loads the skill troglodita from $AGENTS_HOME/skills/troglodita (yours: delete it to get the stack's copy), so no second copy" <<<"$out"
)
# The person deleted ~/.agents/skills/ by hand: each link left broken is named, not skipped in silence.
(
  oldhome "$SCRATCH/x16" "claude"
  export PATH="$XPATH"
  rm -r "${AGENTS_HOME:?}/skills"
  out="$(bash "$SCRATCH/x/install.sh" --yes </dev/null 2>&1)"
  grep -q "^WARN: skipped the skill update-stack of Claude Code: .* remove the link" <<<"$out"
  grep -q "^WARN: skipped $CLAUDE_HOME/skills/setup-matt-pocock-skills: it is a broken link" <<<"$out"
)
# [adopt] Older still, from before the manifest: the first run offers to adopt what is on disk, the old
# copies and links included, so the uninstall can take them.
(
  oldhome "$SCRATCH/x11" "cursor claude"
  rm "${AGENTS_HOME:?}/${MANIFEST:?}"
  before="$(snapshot "$AGENTS_HOME/skills")"
  out="$(bash "$SCRATCH/x/install.sh" --dry-run --tools cursor,claude </dev/null 2>&1)"
  grep -q "would ask: Adopt these" <<<"$out"
  bash "$SCRATCH/x/install.sh" --yes --tools cursor,claude </dev/null >/dev/null 2>&1
  [[ $(snapshot "$AGENTS_HOME/skills") == "$before" && -L $CLAUDE_HOME/skills/update-stack ]]
  grep -qxF "file $AGENTS_HOME/skills/update-stack/SKILL.md" "$AGENTS_HOME/$MANIFEST" && grep -qxF "link $CLAUDE_HOME/skills/update-stack" "$AGENTS_HOME/$MANIFEST"
)

# [matt] Matt's skills are present for a tool when a folder that tool loads has them. A set an older
# version left in ~/.agents/skills/ serves Cursor and Kiro, which read that folder; Claude Code does
# not, so it gets its own copy.
(
  xhome "$SCRATCH/x12"
  export PATH="$XPATH"
  mkdir "$AGENTS_HOME/skills/setup-matt-pocock-skills"
  rm -f "$SCRATCH/npx.log"
  out="$(bash "$SCRATCH/x/install.sh" --yes --tools cursor </dev/null 2>&1)"
  [[ ! -e $SCRATCH/npx.log && ! -e $CURSOR_HOME/skills/tdd ]]
  grep -q "^==> Matt Pocock skills present" <<<"$out"
  bash "$SCRATCH/x/install.sh" --yes --tools claude </dev/null >/dev/null 2>&1
  [[ -e $CLAUDE_HOME/skills/tdd/SKILL.md && ! -e $CURSOR_HOME/skills/tdd && ! -e $AGENTS_HOME/skills/tdd ]]
  rm -r "$CLAUDE_HOME/skills/setup-matt-pocock-skills"
  out="$(bash "$SCRATCH/x/install.sh" --dry-run </dev/null 2>&1)"
  grep -q "would run (after a yes): HOME=<a temporary folder> npx --yes $SKILLS_CLI add $MATT_SKILLS -g -a claude-code --copy -y, and then copy the skills it fetched into: $CLAUDE_HOME/skills (" <<<"$out"
  # A skill of the person's with the name of one of Matt's stays theirs when the set comes again.
  echo mine >"$CLAUDE_HOME/skills/tdd/SKILL.md"
  bash "$SCRATCH/x/install.sh" --yes </dev/null >/dev/null 2>&1
  [[ $(cat "$CLAUDE_HOME/skills/tdd/SKILL.md") == mine && $(ls -A "$CLAUDE_HOME/skills/tdd") == SKILL.md && -e $CLAUDE_HOME/skills/setup-matt-pocock-skills/SKILL.md ]]
  rm -r "$CLAUDE_HOME/skills/setup-matt-pocock-skills"
  # A copy cut short (a cp that leaves half of tdd and fails, once) leaves no skill that a later run
  # would take for a whole one: the next run fetches and copies again.
  rm -r "$CLAUDE_HOME/skills/tdd" && mkdir "$SCRATCH/x12/bin"
  printf '#!/bin/sh\nfor a; do last=$a; done\ncase "$*" in *tdd*) [ -e "%s/x12/cut" ] || { : >"%s/x12/cut"; mkdir -p "$last"; exit 1; } ;; esac\nexec %s "$@"\n' "$SCRATCH" "$SCRATCH" "$(command -v cp)" >"$SCRATCH/x12/bin/cp"
  chmod +x "$SCRATCH/x12/bin/cp"
  if PATH="$SCRATCH/x12/bin:$PATH" bash "$SCRATCH/x/install.sh" --yes </dev/null >/dev/null 2>&1; then false; fi
  [[ -e $SCRATCH/x12/cut && ! -e $CLAUDE_HOME/skills/tdd && ! -e $CLAUDE_HOME/skills/setup-matt-pocock-skills ]]
  bash "$SCRATCH/x/install.sh" --yes </dev/null >/dev/null 2>&1
  [[ $(cat "$CLAUDE_HOME/skills/tdd/SKILL.md") == tdd && -e $CLAUDE_HOME/skills/setup-matt-pocock-skills/SKILL.md && -z $(find "$CLAUDE_HOME/skills" -name '.stack-tmp-*') ]]
)

# [extras] An optional piece goes in only when --only names it, alone; later runs keep it up to date;
# --uninstall --only takes it out and the next run does not bring it back. It is a piece of Claude Code.
(
  xhome "$SCRATCH/x17"
  export PATH="$XPATH"
  out="$(bash "$SCRATCH/x/install.sh" --yes --tools claude </dev/null 2>&1)"
  grep -q "^==> optional pieces not on this machine: away-mode, sessoes, gnome-screen (.*; to add: --only away-mode,sessoes,gnome-screen)$" <<<"$out"
  before="$(snapshot "$CLAUDE_HOME")"
  [[ $before != *away?mode* && $before != *sessoes* && $before != *gnome?screen* && $(cat "$CLAUDE_HOME/settings.json") != *away_mode* ]]
  bash "$SCRATCH/x/install.sh" --yes --only away-mode </dev/null >/dev/null 2>&1
  [[ -e $CLAUDE_HOME/$AWAY && -e $CLAUDE_HOME/skills/away-mode/SKILL.md && ! -e $CLAUDE_HOME/skills/sessoes ]]
  [[ $(grep -c "away_mode.py" "$CLAUDE_HOME/settings.json") == 2 ]]
  echo old >>"$CLAUDE_HOME/skills/away-mode/SKILL.md"
  out="$(bash "$SCRATCH/x/install.sh" --yes </dev/null 2>&1)"
  cmp -s "$REPO/bootstrap/claude-code/skills/away-mode/SKILL.md" "$CLAUDE_HOME/skills/away-mode/SKILL.md"
  grep -q "^==> optional pieces not on this machine: sessoes, gnome-screen (" <<<"$out"
  rm "$CLAUDE_HOME/skills/away-mode/SKILL.md.bak"
  bash "$SCRATCH/x/install.sh" --uninstall --yes --only away-mode </dev/null >/dev/null 2>&1
  [[ $(snapshot "$CLAUDE_HOME") == "$before" ]]
  bash "$SCRATCH/x/install.sh" --yes </dev/null >/dev/null 2>&1
  [[ $(snapshot "$CLAUDE_HOME") == "$before" ]]
  # An older version put the hook in with `rules`: with no skill next to it, the piece still counts as here.
  bash "$SCRATCH/x/install.sh" --yes --only away-mode </dev/null >/dev/null 2>&1
  rm -r "$CLAUDE_HOME/skills/away-mode"
  sed -i.tmp '\|skills/away-mode/|d' "$AGENTS_HOME/$MANIFEST" && rm "$AGENTS_HOME/$MANIFEST.tmp"
  echo "# old" >>"$CLAUDE_HOME/$AWAY"
  bash "$SCRATCH/x/install.sh" --yes </dev/null >/dev/null 2>&1
  cmp -s "$REPO/bootstrap/claude-code/$AWAY" "$CLAUDE_HOME/$AWAY"
  [[ -e $CLAUDE_HOME/skills/away-mode/SKILL.md ]]
  # Without Claude Code in the run there is nothing to put it in: it stops, chosen on this machine or not.
  if out="$(bash "$SCRATCH/x/install.sh" --yes --only cursor,sessoes </dev/null 2>&1)"; then false; fi
  grep -q "sessoes is a piece of Claude Code, which is not among the tools of this run: nothing changed" <<<"$out"
  xhome "$SCRATCH/x18"
  before="$(snapshot "$SCRATCH/x18")"
  if out="$(bash "$SCRATCH/x/install.sh" --yes --tools cursor --only sessoes </dev/null 2>&1)"; then false; fi
  grep -q "sessoes is a piece of Claude Code" <<<"$out"
  [[ $(snapshot "$SCRATCH/x18") == "$before" ]]
)

# [repo] A repo born without a tool's folder does not make the machine forget that tool: the run is
# limited to what the repo has, and the choice stays.
(
  xhome "$SCRATCH/x13"
  export PATH="$XPATH"
  bash "$SCRATCH/x/install.sh" --yes --tools claude,kiro </dev/null >/dev/null 2>&1
  mkdir "$SCRATCH/z" && cp -a "$SCRATCH/x/install.sh" "$SCRATCH/x/bootstrap" "$SCRATCH/z/" && rm -r "$SCRATCH/z/bootstrap/kiro"
  kiro1="$(snapshot "$KIRO_HOME")"
  out="$(bash "$SCRATCH/z/install.sh" --yes --switch-repo </dev/null 2>&1)"
  grep -q "^WARN: this repo has no kiro/" <<<"$out"
  grep -qx "tools claude kiro" "$AGENTS_HOME/$MANIFEST"
  [[ $(snapshot "$KIRO_HOME") == "$kiro1" ]]
  # Nor does an uninstall from it: Kiro's files are still there, so Kiro is still chosen.
  bash "$SCRATCH/z/install.sh" --uninstall --yes </dev/null >/dev/null 2>&1
  grep -qx "tools kiro" "$AGENTS_HOME/$MANIFEST"
  [[ $(snapshot "$KIRO_HOME") == "$kiro1" && ! -e $CLAUDE_HOME/agents ]]
)
rm -r "${SCRATCH:?}/z"

# [last] On a machine not updated yet, the old copies in ~/.agents/skills/ are of no single tool: they
# stay while a tool is left, and go with the last one, or with a full uninstall.
(
  oldhome "$SCRATCH/x14" "cursor claude"
  bash "$SCRATCH/x/install.sh" --uninstall --yes --only claude </dev/null >/dev/null 2>&1
  [[ -e $AGENTS_HOME/skills/update-stack/SKILL.md && ! -e $CLAUDE_HOME/skills/update-stack && -L $CLAUDE_HOME/skills/setup-matt-pocock-skills ]]
  grep -qx "tools cursor" "$AGENTS_HOME/$MANIFEST"
  bash "$SCRATCH/x/install.sh" --uninstall --yes --only cursor </dev/null >/dev/null 2>&1
  [[ ! -e $AGENTS_HOME/skills/update-stack && ! -e $AGENTS_HOME/skills/troglodita && -e $AGENTS_HOME/skills/mine/SKILL.md ]]
  [[ $(cat "$AGENTS_HOME/$MANIFEST") == "link $CLAUDE_HOME/skills/setup-matt-pocock-skills" ]]
  # A link that outlived the uninstall does not make its tool chosen again.
  if out="$(bash "$SCRATCH/x/install.sh" --dry-run </dev/null 2>&1)"; then false; fi
  grep -q "no tool chosen for this machine yet" <<<"$out"
)
(
  oldhome "$SCRATCH/x15" "cursor claude kiro"
  bash "$SCRATCH/x/install.sh" --uninstall --yes </dev/null >/dev/null 2>&1
  [[ ! -e $AGENTS_HOME/skills/update-stack && ! -e $CLAUDE_HOME/skills/update-stack && -e $AGENTS_HOME/skills/mine/SKILL.md ]]
)

# [fourth] A fourth tool, added as the README says (Add a tool): its folder, its name in TOOLS and its block.
# It installs and uninstalls like the others, --help lists it, and a machine that did not choose it
# gets nothing of it beyond the one line that names it.
[[ $(tail -n 1 "$REPO/install.sh") == 'if [[ ${BASH_SOURCE[0]} == "$0" ]]; then main "$@"; fi' ]]
cp -a "$SCRATCH/x" "$SCRATCH/y" && mkdir "$SCRATCH/y/bootstrap/fake" && echo own >"$SCRATCH/y/bootstrap/fake/own.md"
{
  sed '$d' "$REPO/install.sh"
  cat <<'EOF'
TOOLS+=" fake"
fake_tool() {
  T_HOME=${FAKE_HOME:-$HOME/.fake} T_DIR=fake T_NAME="Fake CLI" T_BIN=fake-cli
  T_URL=https://example.invalid/install T_DOC=https://example.invalid/docs
  T_SKILLS=$T_HOME/skills T_SHARED=""
}
fake_rule() { copy_file "$1" "$T_HOME/rules/$2.md"; }
fake_files() { if want rules; then copy_file "$(stack_root)/fake/own.md" "$T_HOME/own.md"; fi; }
EOF
  tail -n 1 "$REPO/install.sh"
} >"$SCRATCH/y/install.sh"
(
  xhome "$SCRATCH/x4"
  export FAKE_HOME="$SCRATCH/x4/fake" PATH="$XPATH"
  [[ $(bash "$SCRATCH/y/install.sh" --help) == *"comma-separated: ${TOOLS// /, }, fake."* ]]
  before="$(snapshot "$SCRATCH/x4")"
  bash "$SCRATCH/y/install.sh" --yes --personal-rules --tools fake </dev/null >/dev/null 2>&1
  cmp -s "$SCRATCH/y/bootstrap/fake/own.md" "$FAKE_HOME/own.md" && cmp -s "$REPO/bootstrap/shared/rules/pt-br.md" "$FAKE_HOME/rules/pt-br.md"
  cmp -s "$REPO/bootstrap/shared/skills/update-stack/SKILL.md" "$FAKE_HOME/skills/update-stack/SKILL.md"
  [[ -e $FAKE_HOME/rules/ponytail.md && ! -e $FAKE_HOME/rules/workflow-preferences.md ]]
  grep -qx "tools fake" "$AGENTS_HOME/$MANIFEST"
  bash "$SCRATCH/y/install.sh" --uninstall --yes </dev/null >/dev/null 2>&1
  [[ ! -s $AGENTS_HOME/$MANIFEST ]] && rm "${AGENTS_HOME:?}/${MANIFEST:?}" && rm -r "$FAKE_HOME/skills/setup-matt-pocock-skills" "$FAKE_HOME/skills/tdd" && rmdir "$FAKE_HOME/skills" "$FAKE_HOME"
  [[ $(snapshot "$SCRATCH/x4") == "$before" ]]
  out="$(bash "$SCRATCH/y/install.sh" --yes --tools claude </dev/null 2>&1)"
  grep -q "^==> tools of this machine: claude (left alone: $(rest_of claude), fake; " <<<"$out"
  [[ ! -e $FAKE_HOME && $(grep -ci fake <<<"$out") == 1 ]]
)
rm -r "${SCRATCH:?}"/x "${SCRATCH:?}"/x[1-9]* "${SCRATCH:?}/y" "${SCRATCH:?}/xbin"

echo "check.sh: OK"
