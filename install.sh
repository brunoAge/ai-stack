#!/usr/bin/env bash
# Installs the personal AI coding stack for the tools this machine chose, of Cursor CLI, Claude Code
# and Kiro CLI: the first run asks which (or takes --tools), the manifest remembers, and a tool that
# was not chosen is left alone. Runs from ai-stack or from any repo born from it: the files are in
# bootstrap/ in both. Safe to re-run: it skips what is already in place and asks
# before overwriting a file that differs and before each remote installer. `--dry-run` shows the plan, `--uninstall` undoes it.
# `./install.sh --help` lists the options.
set -euo pipefail

REPO="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
CURSOR_HOME="${CURSOR_HOME:-$HOME/.cursor}"
AGENTS_HOME="${AGENTS_HOME:-$HOME/.agents}"
CLAUDE_HOME="${CLAUDE_HOME:-${CLAUDE_CONFIG_DIR:-$HOME/.claude}}"
KIRO_HOME="${KIRO_HOME:-$HOME/.kiro}"
CHOSEN="" # the tools this machine gets, in the order of TOOLS; choose_tools fills it
ASKED="" # the tools named on the command line (--tools, --kiro, a tool in --only)
REMEMBER="" # the tools the manifest keeps: CHOSEN plus a chosen tool this repo has no folder for (choose_tools)
LEFT="" # an uninstall: the tools still chosen once it is done (uninstall)
OTHERS="" # the real path of every folder that is not the tool at work's (other_homes)
WARNED="" # the folders and skills a warning was already printed for (foreign, skill_link)
TOOL="" # the tool a step is working on, with its facts in the T_ variables (for_tools)
DRY_RUN="${DRY_RUN:-0}"
ASSUME_YES="${ASSUME_YES:-0}"
PERSONAL="${PERSONAL:-}" # 1 installs the personal rules, 0 skips them, empty asks; test-only env, users pass --personal-rules
CLAUDE_PERMS="${CLAUDE_PERMS:-}" # 1 adds Claude Code's permission rules, 0 skips them, empty asks; test-only env, users pass --claude-permissions
MODE=install
SWITCH_REPO=0 # --switch-repo: this machine moves to this repo, answered apart from --yes (switch_check)
LEGACY=0 # --legacy-uninstall: an uninstall without a manifest goes by content alone
ONLY_TOOLS=""
ONLY_PIECES=""
TOOLS_FLAG="" # the tools --tools and --kiro named, for the message of an uninstall that got them
COUNT=0
ASKED_DRY_RUN=0 # the user's --dry-run, apart from the dry-run plan a real uninstall prints first
WORK="${WORK:-}" # temp dir of this run; main creates it and removes it on exit; test-only env (check.sh, which sources the functions)
FAILED="" # remote steps that failed; the run goes on and exits non-zero at the end
export PATH="$HOME/.local/bin:$PATH"
# The install manifest, in AGENTS_HOME: one line "<kind> <path>" (kind: file, hook, line, link,
# allow, ask, deny; made for a hook config the stack created) per change the install made, so the
# uninstall undoes only those and keeps what was there before. Three more kinds undo nothing: from
# (record_source), at (record_commit) and tools (write_tools).
# It is never removed: emptied by a full uninstall, it still tells a later run that nothing is left.
MANIFEST=.ai-stack-manifest
COPIER_PIN=9.19.1 # copier makes and updates the docs repos; pinned so every machine merges updates the same way (docs/adr/0001)
# Matt Pocock's skills: the skills CLI version and the mattpocock/skills commit, both pinned so every
# machine installs the same skill files; /update-stack reports newer ones and the bump is deliberate.
# `owner/repo@<full commit>` pins a commit since skills 1.9.0 (Source Formats in
# https://github.com/vercel-labs/skills/blob/main/docs/commands.md).
SKILLS_CLI=skills@1.9.0
MATT_SKILLS=mattpocock/skills@6634aff3416b6cd9cc6ac825ab68349096ff35eb
# The sections the messages cite exist only in ai-stack's README, not in the README of a repo born from it.
STACK_README=https://github.com/brunoAge/ai-stack#
PONYTAIL_URL=https://raw.githubusercontent.com/DietrichGebert/ponytail/2a1fe842d078cf66ec7f3e6096a8ca4279c2cad7/.cursor/rules/ponytail.mdc
# RTK: the installer script at the commit of the release tag, and the release it installs. The installer
# reads RTK_VERSION instead of asking GitHub for the latest release, and refuses a binary whose SHA-256
# is not the one in that release's checksums.txt. Bump both together, after reading RTK's changelog.
# install_rtk asks for the Apache-2.0 edition (RTK_EDITION=oss; README, Pins and versions).
RTK_PIN=v1.4.0
RTK_URL=https://raw.githubusercontent.com/rtk-ai/rtk/53db0fe8254ac6589b4c7f8ff8e4d00b880a3a56/install.sh
# The owner's habits (acronyms in Portuguese, language, time zone, shell, sudo, Cursor model budget); installed only on request.
# A repo born with the copier answer `drop: personal-rules` has none of them, and a rule its Org layer file lists is not one.
PERSONAL_RULES="abbreviaturas pt-br horarios shell-zsh sudo-pkexec model-budget"
# The Org layer file of a Template repo, at the stack root (bootstrap/), so a
# Template repo declares its Org layer without an Override of this script: one piece per line,
# "required <path>" or "optional <path>", the path under the stack root (shared/skills/aws-login).
# A rule listed there is the organization's: it installs by default, without the personal rules
# question, even when its name is in PERSONAL_RULES. Optional means a team may leave the piece out when
# its repo is born (a `drop` choice in the Template repo's copier.yml); a required piece has no such choice.
ORG_LAYER=org-layer.txt
ORG_RULES="" # the rules the Org layer file lists (shared/rules/<name>.md, or a rule of Cursor's own), filled by load_org_layer
# The rules in cursor/rules/, which only Cursor loads: Claude Code and Kiro have their own workflow-preferences.
CURSOR_ONLY="workflow-preferences model-budget"
PIECES="cli rtk skills rules"
# Claude Code extras the owner uses, installed only when named in --only (README, Optional pieces). From
# then on the manifest lists them, so later runs keep them up to date (want, extra_here).
EXTRAS="away-mode sessoes gnome-screen"
RTK_HOOK_PRESENT='.hooks.preToolUse[]? | select(.command == "rtk hook cursor")'
RTK_HOOK_MERGE='.version //= 1 | .hooks.preToolUse = ((.hooks.preToolUse // []) + [{"command": "rtk hook cursor", "matcher": "Shell"}])'
RTK_HOOK_REMOVE='.hooks.preToolUse |= map(select(.command != "rtk hook cursor")) | if .hooks.preToolUse == [] then del(.hooks.preToolUse) else . end | if .hooks == {} then del(.hooks) else . end'
CLAUDE_RTK_HOOK_PRESENT='.hooks.PreToolUse[]?.hooks[]? | select(.command == "rtk hook claude")'
CLAUDE_RTK_HOOK_MERGE='.hooks.PreToolUse = ((.hooks.PreToolUse // []) + [{"matcher": "Bash", "hooks": [{"type": "command", "command": "rtk hook claude"}]}])'
CLAUDE_RTK_HOOK_REMOVE='.hooks.PreToolUse |= map(if (.hooks | type) == "array" then (.hooks |= map(select(.command != "rtk hook claude")) | select(.hooks != [])) else . end) | if .hooks.PreToolUse == [] then del(.hooks.PreToolUse) else . end | if .hooks == {} then del(.hooks) else . end'
# The rm guard (bootstrap/claude-code/hooks/rm-fora-do-temp.py): a Claude Code hook that asks before an rm outside
# Claude Code's temp folder. Any entry that runs a file of that name counts as present, so an install
# by hand is not doubled; rm_guard_jq builds the rest, since the command names the file by its path.
RM_GUARD=hooks/rm-fora-do-temp.py
RM_GUARD_PRESENT='.hooks.PreToolUse[]?.hooks[]? | select((.command // "") | test("rm-fora-do-temp\\.py"))'
# Away mode (bootstrap/claude-code/hooks/away_mode.py): while ~/.claude/away-mode exists, it denies every approval
# prompt (PermissionRequest) and every git push (PreToolUse, with an `if` filter, so no other call starts
# it). Two entries, recorded apart; present as the rm guard is, by the file name.
AWAY=hooks/away_mode.py
AWAY_PRE_PRESENT='.hooks.PreToolUse[]?.hooks[]? | select((.command // "") | test("away_mode\\.py"))'
AWAY_ASK_PRESENT="${AWAY_PRE_PRESENT//PreToolUse/PermissionRequest}"

log() { printf '==> %s\n' "$*"; }
warn() { printf 'WARN: %s\n' "$*" >&2; }
die() { printf 'ERROR: %s\n' "$*" >&2; exit 1; }

# stack_root: the folder with shared/ (what every tool gets) and the tool folders (cursor/, claude-code/, kiro/).
stack_root() { printf '%s\n' "$REPO/bootstrap"; }

# left_in_cursor: stops the run when a piece for every tool is still in cursor/, its place before shared/
# existed, or the Org layer file names one there: a repo that took the update and did not move its own
# pieces. No step reads them there anymore, so they would leave the machines without a word.
left_in_cursor() {
  local stack kind p to todo=""
  stack="$(stack_root)"
  while read -r kind p; do
    [[ " $CURSOR_ONLY " != *" $(basename "$p" .mdc) "* ]] || continue
    to="${p/#cursor/shared}" && to="${to/%.mdc/.md}"
    # A file the team added to a skill that already moved: git mv of the folder would nest it in the new one.
    if [[ $kind == piece && -d $stack/$to ]]; then p+="/*" && to+="/"; fi
    if [[ $kind == piece ]]; then todo+=$'\n'"  git mv bootstrap/$p bootstrap/$to"; else todo+=$'\n'"  in bootstrap/$ORG_LAYER, change $p to $to"; fi
  done < <(
    for p in "$stack"/cursor/skills/* "$stack"/cursor/rules/*.mdc; do
      if [[ -n $(find "$p" -type f -not -path '*/__pycache__/*' 2>/dev/null) ]]; then printf 'piece %s\n' "${p#"$stack/"}"; fi
    done
    if [[ -f $stack/$ORG_LAYER ]]; then awk '{ sub(/#.*/, "") } $2 ~ /^cursor\/(skills|rules)\// { print "line", $2 }' "$stack/$ORG_LAYER"; fi
  )
  [[ -z $todo ]] || die "nothing changed: what every tool gets is in bootstrap/shared/ now, and this repo still has pieces of it under bootstrap/cursor/. In $REPO, do this, commit it and run again:
  mkdir -p bootstrap/shared/rules bootstrap/shared/skills$todo"
}

usage() {
  sed "s/@TOOLS@/${TOOLS// /, }/" <<'EOF'
Usage: ./install.sh [options]

  -n, --dry-run      Show what would change; write nothing, download nothing.
  --tools LIST       The tools this machine uses, comma-separated: @TOOLS@.
                     Only those are configured; a tool left out gets no file, hook, CLI or
                     question. The manifest remembers the choice, so later runs need no
                     flag; naming a tool later adds it. Without it the first install asks
                     at a terminal, and stops when there is none: a CLI on the PATH is
                     never taken as a choice. Agents: ask the user which tools they use.
                     To drop a tool: --uninstall --only TOOL.
  --only LIST        Only these parts, comma-separated. Tools: @TOOLS@.
                     Pieces: cli (the agent CLIs and copier), rtk (RTK, its hooks, RTK.md,
                     the @RTK.md line in CLAUDE.md, Kiro's rtk.md),
                     skills (Matt Pocock's skills, update-stack, troglodita and the docs
                     repo skills in each tool's skills folder),
                     rules (rules, steering, agents, Ponytail, Kiro permissions,
                     Claude Code's rm guard hook).
                     Optional pieces, for Claude Code, never installed unless named here:
                     away-mode, sessoes, gnome-screen (README, Optional pieces). Once
                     installed, later runs keep them; --uninstall --only PIECE takes one out.
                     A tool alone gets all pieces; a piece alone goes to the chosen tools;
                     both: only that piece for those tools. A tool named here that
                     the machine had not chosen is chosen from then on, like --tools.
  --kiro             The same as --tools kiro (kept for older commands).
  --personal-rules   Also install the owner's personal rules (abbreviaturas, pt-br,
                     horarios, shell-zsh, sudo-pkexec, model-budget) without asking.
  --claude-permissions
                     Also add bootstrap/claude-code/permissions.json (allow read-only
                     commands, ask before git push, deny --output and --pre) to permissions in
                     ~/.claude/settings.json without asking. Part of rules.
  -y, --yes          Answer yes to every question (run the remote installers, overwrite
                     with .bak, add hooks, append @RTK.md to CLAUDE.md, apply the
                     uninstall). Without it each curl | bash and npx installer asks
                     first, showing its URL. Does not include the personal rules
                     nor the Claude Code allow rules, and it does not move the
                     machine to another repo: it stops, exit 1 (--switch-repo). Agents: show the user the
                     --dry-run output first, and ask before adding --personal-rules
                     or --claude-permissions.
  --switch-repo      Move this machine to this repo when its files came from another one
                     (ai-stack, a Template repo, a Docs repo, or this one at another path). Without it the
                     install asks, and with --yes it stops. Agents: only after the user
                     says the machine should move to this repo.
  --uninstall        Undo what the install recorded in ~/.agents/.ai-stack-manifest (files
                     that still match the repo or an older committed version of it, the
                     RTK hook entries, the @RTK.md line, skill links) and restore .bak
                     files; what was there before stays. Combines with --dry-run, --yes, --only.
                     A tool whose whole part is undone (--only TOOL, or no --only) is no
                     longer a tool of this machine.
                     The manifest stays (emptied by a full uninstall, still listing the
                     rest after --only). Without one it changes nothing.
  --legacy-uninstall For an install by an older version (no manifest): --uninstall going by
                     content alone, so a file you had before that matches the repo goes too.
  -h, --help         This help.

The first install without a manifest offers, once, to adopt the stack files and links
already on disk and identical to the repo (an older version's install), so --uninstall can
remove them; CLAUDE.md, the RTK files and the hook entries are never adopted (RTK's own
global init writes those too). No terminal answers no; --yes adopts.

Run from ai-stack or from a repo born from it: the manifest notes which repo the files came
from, and an install from another repo lists the files it would replace and asks first (--yes
does not answer it; --switch-repo does). A machine takes the stack from one repo, the closest
to its team: that one carries the pieces of the ones above it.

Env: CURSOR_HOME, CLAUDE_HOME (default $CLAUDE_CONFIG_DIR, else ~/.claude), KIRO_HOME point at
other folders, and AGENTS_HOME (default ~/.agents) at the manifest's; ASSUME_YES=1 is --yes,
DRY_RUN=1 is --dry-run.
A remote installer that fails is reported and the run goes on; the exit code is then 1.
EOF
}

# set_tools list: --tools. The names are checked here, so a typo stops the run before anything else.
set_tools() {
  local part
  [[ -n $1 ]] || die "--tools needs a list, e.g. --tools claude or --tools cursor,kiro (tools: $TOOLS)"
  for part in ${1//,/ }; do
    [[ " $TOOLS " == *" $part "* ]] || die "unknown tool '$part' in --tools (tools: $TOOLS)"
    ASKED+=" $part"
    TOOLS_FLAG+="${TOOLS_FLAG:+,}$part"
  done
}

set_only() {
  local part
  [[ -n $1 ]] || die "--only needs a list, e.g. --only claude,rules"
  for part in ${1//,/ }; do
    if [[ " $TOOLS " == *" $part "* ]]; then
      ONLY_TOOLS+=" $part"
      ASKED+=" $part"
    elif [[ " $PIECES $EXTRAS " == *" $part "* ]]; then
      ONLY_PIECES+=" $part"
    else
      die "unknown part '$part' in --only (tools: $TOOLS; pieces: $PIECES; optional pieces: $EXTRAS)"
    fi
  done
}

parse_args() {
  while (($#)); do
    case $1 in
      --dry-run | -n) DRY_RUN=1 ;;
      --yes | -y) ASSUME_YES=1 ;;
      --tools) set_tools "${2:-}"; shift ;;
      --tools=*) set_tools "${1#--tools=}" ;;
      --kiro) set_tools kiro ;;
      --personal-rules) PERSONAL=1 ;;
      --claude-permissions) CLAUDE_PERMS=1 ;;
      --switch-repo) SWITCH_REPO=1 ;;
      --uninstall) MODE=uninstall ;;
      --legacy-uninstall) MODE=uninstall LEGACY=1 ;;
      --only) set_only "${2:-}"; shift ;;
      --only=*) set_only "${1#--only=}" ;;
      -h | --help) usage; exit 0 ;;
      *) die "unknown option: $1 (see ./install.sh --help)" ;;
    esac
    shift
  done
  # Without this the uninstall would take the flag for nothing and undo every tool.
  if [[ $MODE == uninstall && -n $TOOLS_FLAG ]]; then
    die "--tools and --kiro say which tools to install; nothing changed. To uninstall only some tools: --uninstall --only $TOOLS_FLAG"
  fi
}

# want part...: true when every named part (tool or piece) is selected. A tool also has to be one
# this machine chose (choose_tools).
want() {
  local part
  for part; do
    if [[ " $TOOLS " == *" $part "* ]]; then
      [[ -z $ONLY_TOOLS || " $ONLY_TOOLS " == *" $part "* ]] || return 1
      [[ " $CHOSEN " == *" $part "* ]] || return 1
    elif [[ $MODE == install && -z $ONLY_PIECES && " $EXTRAS " == *" $part "* ]]; then
      extra_here "$part" || return 1
    else
      [[ -z $ONLY_PIECES || " $ONLY_PIECES " == *" $part "* ]] || return 1
    fi
  done
}

# extra_here name: true when the manifest lists that optional piece, so an install goes on with it.
# The hook counts too: older versions put it in with `rules`, without the skill on a `--only rules` machine.
extra_here() {
  [[ -e $AGENTS_HOME/$MANIFEST ]] || return 1
  ours "$CLAUDE_HOME/skills/$1/SKILL.md" || { [[ $1 == away-mode ]] && ours "$CLAUDE_HOME/$AWAY"; }
}

# ask "question" -> 0 on yes. Without a terminal it answers no; --yes answers yes.
# It reads stdin, so a loop that asks reads its list from fd 3: on stdin, every question would get a no.
ask() {
  local reply
  if [[ $ASSUME_YES == 1 ]]; then log "yes (--yes): $1"; return 0; fi
  [[ -t 0 ]] || { warn "no terminal, answering no: $1"; return 1; }
  read -r -p "$1 [y/N] " reply
  [[ $reply =~ ^[Yy]$ ]]
}

# act "what" cmd...: counts an uninstall step; a dry run prints it, a real run does it.
act() {
  local what=$1
  shift
  COUNT=$((COUNT + 1))
  if [[ $DRY_RUN == 1 ]]; then log "would $what"; else "$@"; log "done: $what"; fi
}

# org_pieces: prints "<required|optional> <path>" per piece of the Org layer file, when the repo has one.
# A line it cannot read stops the run: a typo must not turn an organization's rule into a personal one.
# The path stays under the stack root: no absolute path and no `..` segment (a name such as a..b is fine).
org_pieces() {
  local file line kind path rest n=0
  file="$(stack_root)/$ORG_LAYER"
  [[ -f $file ]] || return 0
  while IFS= read -r line || [[ -n $line ]]; do
    n=$((n + 1))
    kind="" path="" rest=""
    read -r kind path rest <<<"${line%%#*}" || true
    [[ -n $kind ]] || continue
    [[ ($kind == required || $kind == optional) && -n $path && -z $rest && $path != /* && /$path/ != */../* ]] ||
      die "$file:$n: expected 'required <path>' or 'optional <path>', with the path under $(stack_root); got: $line"
    printf '%s %s\n' "$kind" "${path%/}"
  done <"$file"
}

# load_org_layer: reads the Org layer file once, before the files: notes its rules in ORG_RULES, logs
# the pieces and warns about a required one that is missing (a team removed it after the birth).
load_org_layer() {
  local pieces kind path stack required="" optional="" out=""
  stack="$(stack_root)"
  pieces="$(org_pieces)"
  [[ -n $pieces ]] || return 0
  while read -r kind path; do
    case $path in
      shared/rules/*.md) ORG_RULES+=" $(basename "$path" .md)" ;;
      cursor/rules/*.mdc) ORG_RULES+=" $(basename "$path" .mdc)" ;;
    esac
    if [[ -e $stack/$path ]]; then
      if [[ $kind == required ]]; then required+=" $path"; else optional+=" $path"; fi
    elif [[ $kind == required ]]; then
      warn "the Org layer piece $path is required but missing from $stack: restore it from the parent repo (/update-docs-repo, status lists it as removed by the team)"
    else
      out+=" $path"
    fi
  done <<<"$pieces"
  log "Org layer ($stack/$ORG_LAYER): required:${required:- none}; optional:${optional:- none}${out:+; left out when this repo was born:$out}"
}

# personal_here: the personal rules this repo has (one born with `drop: personal-rules` has none), less the Org layer's.
personal_here() {
  local name here="" stack
  stack="$(stack_root)"
  for name in $PERSONAL_RULES; do
    if [[ (-e $stack/shared/rules/$name.md || -e $stack/cursor/rules/$name.mdc) && " $ORG_RULES " != *" $name "* ]]; then here+="${here:+ }$name"; fi
  done
  printf '%s\n' "$here"
}

# personal_about names: what each of the given personal rules sets, for the question.
personal_about() {
  local name what=""
  for name in $1; do
    case $name in
      abbreviaturas) what+=", acronym expansion in Portuguese" ;;
      pt-br) what+=", the reply language" ;;
      horarios) what+=", the -03 time zone" ;;
      shell-zsh) what+=", zsh habits" ;;
      sudo-pkexec) what+=", pkexec habits" ;;
      model-budget) what+=", the owner's Cursor model budget" ;;
    esac
  done
  if [[ -n $what ]]; then printf 'They set %s.' "${what#, }"; fi
}

# Asks once, before the files, whether the personal rules go in; a repo without any asks nothing.
decide_personal() {
  local here
  [[ -z $PERSONAL ]] || return 0
  here="$(personal_here)"
  if [[ -z $here ]]; then
    PERSONAL=0
  elif [[ $DRY_RUN == 1 ]]; then
    log "personal rules ($here) are listed below; the real run asks first (--personal-rules skips the question)"
  elif [[ $ASSUME_YES == 1 ]]; then
    PERSONAL=0
    log "personal rules skipped: --yes does not include them (add --personal-rules)"
  elif ask "Also install the owner's personal rules ($here)? $(personal_about "$here") They are the ai-stack owner's habits, not defaults (${STACK_README}personal-and-core-rules)."; then
    PERSONAL=1
  else
    PERSONAL=0
  fi
}

# personal_ok name: true unless name is a personal rule the user did not ask for.
personal_ok() {
  [[ " $PERSONAL_RULES " == *" $1 "* && " $ORG_RULES " != *" $1 "* ]] || return 0
  [[ $PERSONAL == 1 || ($DRY_RUN == 1 && -z $PERSONAL) ]]
}

have_rtk() { command -v rtk >/dev/null; }

# rtk_hook_ok target: a hook calling a missing rtk would fail on every shell command.
rtk_hook_ok() {
  if [[ $MODE != install ]] || have_rtk; then return 0; fi
  if [[ $DRY_RUN == 1 ]]; then
    log "rtk is not on the PATH yet: the real run adds the hook to $1 only if RTK installs"
    return 0
  fi
  warn "rtk is not on the PATH: RTK hook not added to $1. Install RTK, then re-run."
  return 1
}

# check_json: before any step installs anything, stops the run on a hook config that is not a JSON object.
check_json() { for_tools tool_do settings check; }

# json_object file: stops the run, before any temp file or write, when file is not a JSON object.
json_object() {
  jq -e 'type == "object"' "$1" >/dev/null 2>&1 ||
    die "$1 is not a valid JSON object; fix it (jq . '$1' shows the error) and re-run. Nothing was written to it."
}

# prune_dirs dir: removes dir and its parents while empty, stopping below the tool home.
prune_dirs() {
  local dir=$1 home stop=""
  while IFS= read -r home; do
    if [[ $dir == "$home" || $dir == "$home"/* ]]; then stop=$home; fi
  done < <(tool_homes && printf '%s\n' "$AGENTS_HOME")
  [[ -n $stop ]] || return 0
  while [[ $dir != "$stop" ]] && rmdir "$dir" 2>/dev/null; do dir="$(dirname "$dir")"; done
}

# rm_and_prune file...: removes the files, then the folders they leave empty.
rm_and_prune() { rm -f "$@"; prune_dirs "$(dirname "$1")"; }

# write_into src dst: rewrites dst in place, so its permissions and a symlink at dst survive.
write_into() { cat "$1" >"$2"; }

# linked dst: true, with a note, when dst is a symlink. Writing through it would change the user's
# own file (a dotfiles repo, say), and the uninstall would replace the link with a plain file.
linked() {
  [[ -L $1 ]] || return 1
  if [[ $MODE == uninstall ]]; then
    log "kept $1: it is a symlink"
  else
    warn "skipped $1: it is a symlink to $(readlink "$1"); update the file it points to yourself"
  fi
}

# backup file: keeps file as file.bak, unless a .bak is there already: the first one is the user's
# original. A file the stack created (made in the manifest) gets none: it holds only the stack's
# entries, and a .bak of it would outlive the uninstall.
backup() { [[ -e $1.bak ]] || made "$1" || cp "$1" "$1.bak"; }

# made file: true when the manifest says the stack created file.
made() { [[ -e $AGENTS_HOME/$MANIFEST ]] && ours "$1#made"; }

# forget_made file: once the manifest lists no other change in file, drops its made line.
forget_made() {
  [[ -e $AGENTS_HOME/$MANIFEST ]] || return 0
  F="$1" awk '{ p = substr($0, index($0, " ") + 1) } p == ENVIRON["F"] || (index(p, ENVIRON["F"] "#") == 1 && p != ENVIRON["F"] "#made") { n++ } END { exit n > 0 }' "$AGENTS_HOME/$MANIFEST" && forget "$1#made"
  return 0
}

# record kind path: notes in the manifest a change the install made at path.
record() {
  local m="$AGENTS_HOME/$MANIFEST"
  mkdir -p "$AGENTS_HOME"
  grep -qxF "$1 $2" "$m" 2>/dev/null || printf '%s %s\n' "$1" "$2" >>"$m"
}

# record_source path: notes in the manifest the repo the file at path came from, as one line
# "from <path><TAB><repo>" (ours skips it), so an install from another repo asks first. Also for a
# file found identical, which the uninstall may keep: it is the team's copy all the same.
record_source() {
  local m="$AGENTS_HOME/$MANIFEST"
  if grep -qxF "from $1"$'\t'"$REPO" "$m" 2>/dev/null; then return 0; fi
  mkdir -p "$AGENTS_HOME" && touch "$m"
  P="from $1"$'\t' awk 'index($0, ENVIRON["P"]) != 1' "$m" >"$m.new"
  printf 'from %s\t%s\n' "$1" "$REPO" >>"$m.new"
  mv "$m.new" "$m"
}

# source_of path: the repo the manifest says the file at path came from; empty when it says none.
source_of() {
  P="from $1"$'\t' awk 'index($0, ENVIRON["P"]) == 1 { print substr($0, length(ENVIRON["P"]) + 1); exit }' "$AGENTS_HOME/$MANIFEST" 2>/dev/null || true
}

# record_commit: notes in the manifest the commit this install came from, as its one line
# "at <repo><TAB><commit>", so aviso_sessao.py can say that the repo has stack changes this machine lacks.
# Not with --only naming pieces, or leaving out a tool this machine chose (the others may be behind), nor with
# no terminal and no --yes (every file that differs was kept): the line stays as it was, and the notice with it.
record_commit() {
  local m="$AGENTS_HOME/$MANIFEST" sha t
  [[ $DRY_RUN != 1 && -z $ONLY_PIECES && ($ASSUME_YES == 1 || -t 0) && -e $m ]] || return 0
  for t in $CHOSEN; do want "$t" || return 0; done
  sha="$(git -C "$REPO" rev-parse -q --verify HEAD 2>/dev/null)" || return 0
  awk '!/^at /' "$m" >"$m.new"
  printf 'at %s\t%s\n' "$REPO" "$sha" >>"$m.new"
  mv "$m.new" "$m"
}

# ours path: true when the manifest lists path. No manifest (--legacy-uninstall, or a dry run
# before the first install): true, so the uninstall goes by content alone, as older versions did.
ours() {
  local m="$AGENTS_HOME/$MANIFEST"
  [[ -e $m ]] || return 0
  # One process, not cut into grep -q: grep stops at the first match, and cut's SIGPIPE fails a pipe (pipefail) and trips an ERR trap.
  P="$1" awk 'substr($0, index($0, " ") + 1) == ENVIRON["P"] { f = 1; exit } END { exit !f }' "$m"
}

# forget path: a real uninstall drops path from the manifest once it is done with it. The emptied
# file stays, so the paths after it are still checked against it.
forget() {
  local m="$AGENTS_HOME/$MANIFEST"
  [[ $DRY_RUN != 1 && -e $m ]] || return 0
  # ENVIRON, not -v, so a backslash in the path stays as it is; mv next to it, so a kill leaves the old or the new list.
  P="$1" awk 'substr($0, index($0, " ") + 1) != ENVIRON["P"] && index($0, "from " ENVIRON["P"] "\t") != 1' "$m" >"$m.new"
  mv "$m.new" "$m"
}

# render origin dst: prints the repo file origin as the stack installs it at dst: as it is, unless the
# tool at work has its own format (<name>_render: Kiro steering).
render() {
  if declare -F "${TOOL}_render" >/dev/null; then "${TOOL}_render" "$1" "$2"; else cat "$1"; fi
}

# past_version file origin dst: true when file holds a committed version of the repo file origin,
# as installed at dst: an older copy of the stack, not the user's. No git checkout: false.
# shortcut: Ponytail is not in the repo, so an older pin's copy counts as the user's; fine until the pin moves often.
past_version() {
  local file=$1 origin=$2 dst=$3 sha rel was
  [[ -e $file && $origin == "$REPO"/* && -e $REPO/.git ]] && command -v git >/dev/null || return 1
  # --raw lists the blob before and after each commit that touched origin, now or at its path before shared/
  # existed (.md* finds the .mdc of a rule) or, in ai-stack, before bootstrap/ did. Not git log --follow: it
  # loses a file that the commit of the move also rewrote.
  rel="${origin#"$REPO/"}" && was="${rel/#bootstrap\/shared/bootstrap/cursor}*"
  for sha in $(git -C "$REPO" log --all --format= --raw --no-abbrev -- "$rel" "$was" "${was#bootstrap/}" 2>/dev/null | awk '{print $3; print $4}' | sort -u); do
    [[ $sha != 0000000000000000000000000000000000000000 ]] || continue
    git -C "$REPO" cat-file blob "$sha" >"$WORK/past" 2>/dev/null || continue
    if render "$WORK/past" "$dst" | cmp -s "$file" -; then rm -f "$WORK/past"; return 0; fi
  done
  rm -f "$WORK/past"
  return 1
}

# remove_file src dst origin: uninstall side of copy_file. Only a dst identical to src, or to an
# older committed version of origin, goes; its .bak comes back unless it is an older stack copy too.
remove_file() {
  local src=$1 dst=$2 origin=$3
  [[ -e $dst ]] || { forget "$dst"; return 0; }
  if ! ours "$dst"; then log "kept $dst: it was there before the stack"; forget "$dst"; return 0; fi
  # A file you changed is yours from now on, so the manifest forgets it too.
  if ! cmp -s "$src" "$dst" && ! past_version "$dst" "$origin" "$dst"; then log "kept $dst: it differs from the stack's copy"; forget "$dst"; return 0; fi
  if [[ -e $dst.bak ]] && past_version "$dst.bak" "$origin" "$dst"; then
    act "remove $dst and $dst.bak (an older copy of the stack, left by an upgrade)" rm_and_prune "$dst.bak" "$dst"
  elif [[ -e $dst.bak ]]; then
    act "restore $dst from $dst.bak" mv "$dst.bak" "$dst"
  else
    act "remove $dst" rm_and_prune "$dst"
  fi
  forget "$dst"
}

# copy_file src dst [origin]: copies when missing, skips when identical, asks when different
# and keeps the old file as dst.bak (none of the tools loads .mdc.bak, .md.bak or .json.bak),
# unless the old file is an older committed version of origin (the repo file src is made from) that
# the stack itself wrote there (in the manifest). Each write is recorded in the manifest before it
# happens, so a run killed in between leaves no stack file the manifest misses.
copy_file() {
  local src=$1 dst=$2 origin=${3:-$1} lost="" old=""
  if foreign "$dst"; then return 0; fi
  if [[ $MODE == adopt ]]; then adoptable "$src" "$dst" "$origin"; return 0; fi
  if [[ $MODE == switch ]]; then switch_candidate "$src" "$dst"; return 0; fi
  if linked "$dst"; then return 0; fi
  if [[ $MODE == uninstall ]]; then remove_file "$src" "$dst" "$origin"; return 0; fi
  if [[ ! -e $dst ]]; then
    if [[ $DRY_RUN == 1 ]]; then log "would install $dst"; return 0; fi
    mkdir -p "$(dirname "$dst")"
    record file "$dst"
    record_source "$dst"
    cp "$src" "$dst"
    log "installed $dst"
  elif cmp -s "$src" "$dst"; then
    log "unchanged $dst"
    if [[ $DRY_RUN != 1 ]]; then record_source "$dst"; fi
  else
    diff -u "$dst" "$src" || true
    if ours "$dst" && past_version "$dst" "$origin" "$dst"; then
      old=" (it is an older copy of the stack, so no .bak)"
    elif [[ -e $dst.bak ]] && ! cmp -s "$dst" "$dst.bak"; then
      # The first .bak is kept, so a version of dst that differs from it too is lost on overwrite.
      lost=" WARNING: $dst.bak already holds an older version, so the current $dst will NOT be kept; answer no and copy it first if you need it."
    fi
    if [[ $DRY_RUN == 1 ]]; then
      log "would ask to overwrite $dst with the diff above${old:- (old file kept as $dst.bak, unless a .bak exists)}${lost}"
    elif ask "Overwrite $dst with the diff above?${old}${lost}"; then
      if [[ -z $old ]]; then backup "$dst"; fi
      record file "$dst"
      record_source "$dst"
      cp "$src" "$dst"
      if [[ -n $old ]]; then log "updated $dst$old"; elif [[ -n $lost ]]; then log "updated $dst (the replaced version was not kept; $dst.bak is the older one)"; else log "updated $dst (backup: $dst.bak)"; fi
    else
      log "kept $dst"
    fi
  fi
}

# claude_md src dst: ~/.claude/CLAUDE.md holds the user's own instructions, so the stack only makes
# sure it has the import line of src (`@RTK.md`): created when missing, appended, never replaced.
# The uninstall takes out only that line, and only if the install added it (or made the file);
# the whole file goes only when it is the stack's copy.
claude_md() {
  local src=$1 dst=$2 line tmp
  [[ $MODE != adopt && $MODE != switch ]] || return 0
  line="$(<"$src")"
  if linked "$dst"; then return 0; fi
  if [[ ! -e $dst ]] || cmp -s "$src" "$dst"; then copy_file "$src" "$dst"; return 0; fi
  if [[ $MODE == uninstall ]]; then
    grep -qxF "$line" "$dst" || { forget "$dst"; return 0; }
    if ! ours "$dst"; then log "kept the line $line in $dst: it was there before the stack"; return 0; fi
    tmp="$(mktemp "$WORK/claude.XXXXXX")"
    grep -vxF "$line" "$dst" >"$tmp" || true
    act "remove the line $line from $dst" write_into "$tmp" "$dst"
    rm -f "$tmp"
    forget "$dst"
  elif grep -qxF "$line" "$dst"; then
    log "unchanged $dst (it has the line $line)"
  elif [[ $DRY_RUN == 1 ]]; then
    log "would ask to append the line $line to $dst (the rest of it stays)"
  elif ask "Append the line $line to $dst (the rest of it stays)?"; then
    record line "$dst"
    if [[ -n $(tail -c1 "$dst") ]]; then printf '\n' >>"$dst"; fi
    printf '%s\n' "$line" >>"$dst"
    log "appended $line to $dst"
  else
    log "kept $dst: add the line $line to it to load RTK.md"
  fi
}

# failed what: a remote step failed; the run goes on and main exits 1 at the end.
failed() {
  warn "$1 failed, continuing"
  [[ ", $FAILED, " == *", $1, "* ]] || FAILED+="${FAILED:+, }$1"
}

# run_installer url shell [VAR=value...]: runs an official installer after a yes, with those
# variables in its environment (it runs whatever the URL serves today); a dry run only prints it.
run_installer() {
  local url=$1 shell=$2 cmd
  shift 2
  cmd="curl -fsSL $url | ${*:+$* }$shell"
  if [[ $DRY_RUN == 1 ]]; then
    log "would run (after a yes): $cmd"
  elif ask "Run the remote installer: $cmd ?"; then
    curl -fsSL "$url" | env "$@" "$shell" || failed "$cmd"
  else
    log "skipped: run $cmd yourself, then re-run"
  fi
}

# A dry run does not start the tools (their --version may write config); it shows the path.
log_present() {
  if [[ $DRY_RUN == 1 ]]; then log "$1 present ($(command -v "$2"))"; else log "$1 present ($("$2" --version 2>/dev/null || echo unknown))"; fi
}

# install_cli name bin url doc: runs the official installer of an agent CLI whose bin is missing.
install_cli() {
  if command -v "$2" >/dev/null; then
    log_present "$1" "$2"
  else
    log "installing $1 ($4)"
    run_installer "$3" bash
  fi
}

install_rtk() {
  # `rtk gain` fails on the unrelated crates.io "rtk", so it doubles as an identity check.
  if [[ $DRY_RUN == 1 ]] && have_rtk; then
    log "RTK present ($(command -v rtk); identity checked in the real run)"
  elif have_rtk && rtk gain >/dev/null 2>&1; then
    log "RTK present ($(rtk --version))"
  else
    log "installing RTK (https://github.com/rtk-ai/rtk)"
    run_installer "$RTK_URL" sh "RTK_VERSION=$RTK_PIN" RTK_EDITION=oss
  fi
}

# hook_hint file add|remove expr [what]: a hook config that is a symlink is not written through (the
# uninstall's mv would replace the link); this prints the command to run on the file it points to.
hook_hint() {
  local target
  target="$(readlink -f "$1" 2>/dev/null || readlink "$1")" # -f fails when a folder on the way is missing
  warn "$2 the ${4:-RTK hook} yourself: jq '$3' '$target' >'$target.new' && mv '$target.new' '$target'"
}

# add_hook file present merge [what key]: adds one hook entry to a JSON config and keeps everything
# else in it. Done with jq instead of `rtk init -g`, so the change shows as a diff and asks first.
# what names the hook in messages (default: the RTK hook, which also needs rtk on the PATH); key is
# its manifest path (default: file), so two hooks in one file are undone one by one.
add_hook() {
  local file=$1 present=$2 merge=$3 what=${4:-RTK hook} key=${5:-$1} tmp
  if [[ -e $file ]]; then
    json_object "$file"
    if jq -e "$present" "$file" >/dev/null; then log "$what present in $file"; return 0; fi
  fi
  if linked "$file"; then hook_hint "$file" add "$merge" "$what"; return 0; fi
  if [[ $what == "RTK hook" ]]; then rtk_hook_ok "$file" || return 0; fi
  if [[ ! -e $file ]]; then
    if [[ $DRY_RUN == 1 ]]; then log "would install $file: $(jq -nc "$merge")"; return 0; fi
    mkdir -p "$(dirname "$file")"
    record made "$file#made"
    record hook "$key"
    jq -n "$merge" >"$file"
    log "installed $file"
  else
    tmp="$(mktemp "$WORK/hook.XXXXXX")"
    jq "$merge" "$file" >"$tmp"
    diff -u "$file" "$tmp" || true
    if [[ $DRY_RUN == 1 ]]; then
      log "would ask to add the $what to $file (diff above; old file kept as $file.bak, unless a .bak exists or the stack made the file)"
    elif ask "Add the $what to $file?"; then
      backup "$file"
      record hook "$key"
      write_into "$tmp" "$file"
      if [[ -e $file.bak ]]; then log "added $what (backup: $file.bak)"; else log "added $what (the stack made $file, so no backup)"; fi
    fi
    rm -f "$tmp"
  fi
}

# remove_hook file present remove merge [what key]: takes the entry out and keeps the rest. When that
# gives back the .bak, the .bak returns; a file that held only the entry goes. An entry the
# install did not add (rtk init -g, say) stays. what and key as in add_hook. The order of the
# removals does not matter: the .bak is the file from before the stack's first change, and a file
# the stack created has none, so whichever removal comes last meets the .bak or an empty file.
remove_hook() {
  local file=$1 present=$2 remove=$3 merge=$4 what=${5:-RTK hook} key=${6:-$1} tmp
  [[ -e $file ]] || { forget "$key"; forget_made "$file"; return 0; }
  json_object "$file"
  jq -e "$present" "$file" >/dev/null || { forget "$key"; forget_made "$file"; return 0; }
  if linked "$file"; then hook_hint "$file" remove "$remove" "$what"; return 0; fi
  if ! ours "$key"; then log "kept the $what in $file: it was there before the stack"; return 0; fi
  tmp="$(mktemp "$WORK/hook.XXXXXX")"
  jq "$remove" "$file" >"$tmp"
  if [[ -e $file.bak && $(jq -S . "$tmp") == "$(jq -S . "$file.bak" 2>/dev/null)" ]]; then
    act "restore $file from $file.bak (the $what was the only change)" mv "$file.bak" "$file"
  elif [[ $(jq -S . "$file") == "$(jq -nS "$merge")" ]]; then
    act "remove $file (it only held the $what)" rm_and_prune "$file"
  else
    diff -u "$file" "$tmp" || true
    act "remove the $what from $file (diff above)" write_into "$tmp" "$file"
  fi
  rm -f "$tmp"
  forget "$key"
  forget_made "$file"
}

# rm_guard_jq: the merge, exact-match and remove expressions of the rm guard entry. The command runs
# the installed file by its absolute path (CLAUDE_HOME need not be ~/.claude), quoted for the shell
# the hook runs in and embedded in jq as a JSON string.
rm_guard_jq() {
  local cmd q
  printf -v cmd 'python3 %q' "$CLAUDE_HOME/$RM_GUARD"
  q="$(jq -n --arg c "$cmd" '$c')"
  RM_GUARD_MERGE="${CLAUDE_RTK_HOOK_MERGE//'"rtk hook claude"'/"$q"}"
  RM_GUARD_EXACT="${CLAUDE_RTK_HOOK_PRESENT//'"rtk hook claude"'/"$q"}"
  RM_GUARD_REMOVE="${CLAUDE_RTK_HOOK_REMOVE//'"rtk hook claude"'/"$q"}"
}

# away_mode_jq: the merge, exact-match and remove expressions of the two away mode entries, built as
# rm_guard_jq builds the rm guard's. AWAY_OLD matches the tool entry of v2.1.x, which ran on every call.
away_mode_jq() {
  local cmd q
  printf -v cmd 'python3 %q' "$CLAUDE_HOME/$AWAY"
  q="$(jq -n --arg c "$cmd" '$c')"
  AWAY_PRE_MERGE='.hooks.PreToolUse = ((.hooks.PreToolUse // []) + [{"matcher": "Bash", "hooks": [{"type": "command", "if": "Bash(*git*push*)", "command": '"$q"'}]}])'
  AWAY_OLD='.hooks.PreToolUse[]? | select(.matcher == "*") | .hooks[]? | select(.command == '"$q"')'
  AWAY_PRE_EXACT="${CLAUDE_RTK_HOOK_PRESENT//'"rtk hook claude"'/"$q"}"
  AWAY_PRE_REMOVE="${CLAUDE_RTK_HOOK_REMOVE//'"rtk hook claude"'/"$q"}"
  AWAY_ASK_MERGE='.hooks.PermissionRequest = ((.hooks.PermissionRequest // []) + [{"matcher": "*", "hooks": [{"type": "command", "command": '"$q"'}]}])'
  AWAY_ASK_EXACT="${AWAY_PRE_EXACT//PreToolUse/PermissionRequest}"
  AWAY_ASK_REMOVE="${AWAY_PRE_REMOVE//PreToolUse/PermissionRequest}"
}

# claude_permissions add|remove: the rules of bootstrap/claude-code/permissions.json (permissions.allow,
# permissions.ask and permissions.deny) in ~/.claude/settings.json. Opt-in, like the personal rules: an
# allow rule widens what runs without a question, and the file is the user's. Only the rules it lacks
# are added, each recorded in the manifest as "<list> <settings.json>#<list>:<rule>" (list: allow, ask
# or deny), so the uninstall takes out those and keeps the user's.
claude_permissions() {
  local file="$CLAUDE_HOME/settings.json" src rules tmp k n
  src="$(stack_root)/claude-code/permissions.json"
  [[ -e $src ]] || return 0
  if [[ $1 == remove ]]; then
    [[ -e $AGENTS_HOME/$MANIFEST ]] || return 0 # only the manifest says which rules the stack added
    rules="$(F="$file#" awk '{ k = substr($0, 1, index($0, " ") - 1) } (k == "allow" || k == "ask" || k == "deny") && index($0, k " " ENVIRON["F"] k ":") == 1 { print k "\t" substr($0, 2 * length(k) + length(ENVIRON["F"]) + 3) }' "$AGENTS_HOME/$MANIFEST" |
      jq -Rsc 'split("\n") | map(select(. != "") | split("\t") | {key: .[0], value: .[1:] | join("\t")}) | group_by(.key) | map({key: .[0].key, value: map(.value)}) | from_entries')"
    [[ $rules != "{}" && -e $file ]] || return 0
    json_object "$file"
    if linked "$file"; then warn "remove the stack's permission rules yourself from $(readlink -f "$file"): $rules"; return 0; fi
    tmp="$(mktemp "$WORK/perms.XXXXXX")"
    jq --argjson r "$rules" 'reduce ($r | to_entries[]) as $e (.; .permissions[$e.key] = ((.permissions[$e.key] // []) - $e.value) | if .permissions[$e.key] == [] then del(.permissions[$e.key]) else . end) | if .permissions == {} then del(.permissions) else . end' "$file" >"$tmp"
    if [[ -e $file.bak && $(jq -S . "$tmp") == "$(jq -S . "$file.bak" 2>/dev/null)" ]]; then
      act "restore $file from $file.bak (the permission rules were the only change)" mv "$file.bak" "$file"
    elif [[ $(jq -c . "$tmp") == "{}" ]]; then
      act "remove $file (it only held the stack's permission rules)" rm_and_prune "$file"
    else
      diff -u "$file" "$tmp" || true
      act "remove the stack's permission rules from $file (diff above)" write_into "$tmp" "$file"
    fi
    rm -f "$tmp"
    while IFS=$'\t' read -r k n; do forget "$file#$k:$n"; done < <(jq -r 'to_entries[] | .key as $k | .value[] | "\($k)\t\(.)"' <<<"$rules")
    forget_made "$file"
    return 0
  fi
  if [[ -e $file ]]; then json_object "$file"; fi
  # The rules settings.json lacks, per list, in permissions.json's order. Both files go in by stdin: the
  # Windows jq cannot open the /proc path of <(...), and an argument would show settings.json, which may
  # hold a token, in the process list.
  rules="$({ if [[ -e $file ]]; then cat "$file"; else echo '{}'; fi; cat "$src"; } |
    jq -cs '.[0].permissions as $cur | .[1].permissions | with_entries(.value -= ($cur[.key] // [])) | with_entries(select(.value != []))')"
  if [[ $rules == "{}" ]]; then log "the rules of bootstrap/claude-code/permissions.json are present in $file"; return 0; fi
  if [[ $CLAUDE_PERMS == 0 ]]; then log "rules of bootstrap/claude-code/permissions.json not added (--claude-permissions adds them)"; return 0; fi
  if [[ $CLAUDE_PERMS != 1 && $ASSUME_YES == 1 && $DRY_RUN != 1 ]]; then log "permission rules skipped: --yes does not include them (add --claude-permissions)"; return 0; fi
  if linked "$file"; then warn "add the permission rules yourself to $(readlink -f "$file"): $rules"; return 0; fi
  tmp="$(mktemp "$WORK/perms.XXXXXX")"
  if [[ -e $file ]]; then cat "$file"; else echo '{}'; fi |
    jq --argjson r "$rules" 'reduce ($r | to_entries[]) as $e (.; .permissions[$e.key] = ((.permissions[$e.key] // []) + $e.value))' >"$tmp"
  if [[ -e $file ]]; then diff -u "$file" "$tmp" || true; else jq -c . "$tmp"; fi
  if [[ $DRY_RUN == 1 ]]; then
    if [[ $CLAUDE_PERMS == 1 ]]; then log "would add these permission rules to $file"; else log "would ask to add these permission rules to $file (--claude-permissions adds them without asking; --yes alone skips them)"; fi
  elif [[ $CLAUDE_PERMS == 1 ]] || ask "Add these permission rules (allow read-only commands, ask before git push, deny --output and --pre) to $file? With the RTK hook, the allowed reads (cat, grep...) also reach files outside the repo without a question, such as a token file in your home folder (${STACK_README}claude-code-permissions)."; then
    if [[ -e $file ]]; then backup "$file"; fi
    while IFS=$'\t' read -r k n; do record "$k" "$file#$k:$n"; done < <(jq -r 'to_entries[] | .key as $k | .value[] | "\($k)\t\(.)"' <<<"$rules")
    if [[ -e $file ]]; then write_into "$tmp" "$file"; else record made "$file#made" && mkdir -p "$(dirname "$file")" && cp "$tmp" "$file"; fi
    log "added $(jq '[.[] | length] | add' <<<"$rules") permission rules to $file"
  else
    log "kept $file without the permission rules"
  fi
  rm -f "$tmp"
}

# python3_ok hook: true when python3 runs and is 3.9 or later; else says that hook was not added. It is
# run, not only looked up: Windows has a python3 on the PATH that only points to the Microsoft Store.
python3_ok() {
  local why="is not on the PATH"
  # shortcut: no Python hook on native Windows. Other agents also run the hooks of ~/.claude/settings.json (grok
  # does) and, outside Git Bash, python3 cannot open the /c/ path: it exits 2, which blocks every command of theirs.
  # Write the path with cygpath -m when someone needs away mode there; the rm guard does nothing on Windows.
  if [[ $OSTYPE == msys* || $OSTYPE == cygwin* ]]; then log "$1 not added: not for native Windows"; return 1; fi
  if command -v python3 >/dev/null; then
    if python3 -c 'import sys; sys.exit(sys.version_info < (3, 9))' >/dev/null 2>&1; then return 0; fi
    why="on the PATH does not run, or is older than 3.9"
  fi
  warn "python3 $why: $1 not added to $CLAUDE_HOME/settings.json. Install Python 3.9 or later, then re-run."
  return 1
}

# rm_guard add|remove: the rm guard entry in ~/.claude/settings.json, added after its file is in
# place. It runs python3, so without a working one it is not added (it would fail on every
# shell command).
rm_guard() {
  local file="$CLAUDE_HOME/settings.json"
  rm_guard_jq
  if [[ $1 == remove ]]; then
    remove_hook "$file" "$RM_GUARD_EXACT" "$RM_GUARD_REMOVE" "$RM_GUARD_MERGE" "rm guard hook" "$file#rm-guard"
  elif python3_ok "rm guard hook" && [[ -e $CLAUDE_HOME/$RM_GUARD || $DRY_RUN == 1 ]]; then
    add_hook "$file" "$RM_GUARD_PRESENT" "$RM_GUARD_MERGE" "rm guard hook" "$file#rm-guard"
  fi
}

# away_mode add|remove: the two away mode entries in ~/.claude/settings.json, added after the hook file
# is in place and only with a working python3, as rm_guard does. Without the marker the hook does nothing.
away_mode() {
  local file="$CLAUDE_HOME/settings.json"
  away_mode_jq
  if [[ $1 == remove ]]; then
    remove_hook "$file" "$AWAY_ASK_EXACT" "$AWAY_ASK_REMOVE" "$AWAY_ASK_MERGE" "away mode prompt hook" "$file#away-mode-prompt"
    remove_hook "$file" "$AWAY_PRE_EXACT" "$AWAY_PRE_REMOVE" "$AWAY_PRE_MERGE" "away mode tool hook" "$file#away-mode-tool"
  elif python3_ok "away mode hooks" && [[ -e $CLAUDE_HOME/$AWAY || $DRY_RUN == 1 ]]; then
    # The old entry of the stack goes and the new one comes in one change, so a no leaves the old one working.
    if [[ -e $file ]] && ours "$file#away-mode-tool" && jq -e "$AWAY_OLD" "$file" >/dev/null; then
      add_hook "$file" false "$AWAY_PRE_REMOVE | $AWAY_PRE_MERGE" "narrower away mode tool hook (it ran on every call)" "$file#away-mode-tool"
    else
      add_hook "$file" "$AWAY_PRE_PRESENT" "$AWAY_PRE_MERGE" "away mode tool hook" "$file#away-mode-tool"
    fi
    add_hook "$file" "$AWAY_ASK_PRESENT" "$AWAY_ASK_MERGE" "away mode prompt hook" "$file#away-mode-prompt"
  fi
}

# matt_missing: adds the current tool to MATT when no folder it loads skills from has Matt's set.
# A set an older version left in ~/.agents/skills/ counts only for the tools that read that folder.
# A tool whose skills folder the stack does not write in (foreign) is not missing them: nothing could land.
matt_missing() {
  if [[ -d $T_SKILLS/setup-matt-pocock-skills || (-n $T_SHARED && -d $AGENTS_HOME/skills/setup-matt-pocock-skills) ]]; then return 0; fi
  if foreign "$T_SKILLS/x"; then return 0; fi
  MATT+=" $TOOL"
  MATT_DIRS+=" $T_SKILLS"
}

# matt_copy: copies the skills the CLI fetched into the current tool's skills folder, when it is one
# of MATT. A skill folder that is there already is the person's, or a newer one: it stays. Each goes in
# under a temporary name and is renamed, so a run killed half way leaves no half skill that the next
# run would keep; the skill matt_missing looks for goes last, so a set cut short is fetched again.
matt_copy() {
  local dir name
  [[ " $MATT " == *" $TOOL "* ]] || return 0
  mkdir -p "$T_SKILLS"
  rm -rf "$T_SKILLS"/.stack-tmp-*
  for dir in "$WORK"/matt/.claude/skills/*/ last; do
    name="$(basename "$dir")"
    if [[ $dir == last ]]; then name=setup-matt-pocock-skills; elif [[ $name == setup-matt-pocock-skills ]]; then continue; fi
    if [[ -e $T_SKILLS/$name ]]; then
      log "kept $T_SKILLS/$name: it was there already"
    elif [[ -L $T_SKILLS/$name ]]; then
      warn "skipped $T_SKILLS/$name: it is a broken link; remove it and run again to get that skill"
    else
      cp -R "$WORK/matt/.claude/skills/$name" "$T_SKILLS/.stack-tmp-$name"
      mv "$T_SKILLS/.stack-tmp-$name" "$T_SKILLS/$name"
    fi
  done
  log "installed Matt Pocock skills in $T_SKILLS"
}

# install_matt_skills: Matt's skills, as a copy in the skills folder of each chosen tool that lacks
# them. The skills CLI fetches them once, into a temporary HOME, and the copies come from there: asked
# to install for a tool, the CLI keeps one copy in ~/.agents/skills/ (for Cursor it has no other
# place), and a tool this machine did not choose would load them from there. Its lock file stays in
# the temporary HOME, so /update-stack updates the copies from a clone, not through the CLI.
# shortcut: the temporary HOME hides ~/.npmrc and ~/.gitconfig (a proxy, a mirror) from npx and git; pass them on when someone needs it.
install_matt_skills() {
  local cmd
  MATT="" MATT_DIRS=""
  for_tools matt_missing
  cmd="HOME=<a temporary folder> npx --yes $SKILLS_CLI add $MATT_SKILLS -g -a claude-code --copy -y"
  if [[ -z $MATT ]]; then
    log "Matt Pocock skills present (update them with /update-stack)"
  elif ! command -v npx >/dev/null; then
    warn "npx not found: install Node.js, then re-run to get Matt Pocock's skills in:$MATT_DIRS"
  elif [[ $DRY_RUN == 1 ]]; then
    log "would run (after a yes): $cmd, and then copy the skills it fetched into:$MATT_DIRS (a skill folder already there is kept)"
  elif ask "Install Matt Pocock's skills (https://github.com/mattpocock/skills at the pinned commit) into:$MATT_DIRS? It runs: $cmd"; then
    log "installing Matt Pocock skills (https://github.com/mattpocock/skills)"
    mkdir -p "$WORK/matt"
    # -u: the CLI follows CLAUDE_CONFIG_DIR (its skills) and XDG_STATE_HOME (its lock file) out of the temporary HOME.
    # USERPROFILE: on Windows, Node takes the home folder from it, not from HOME.
    if env -u CLAUDE_CONFIG_DIR -u XDG_STATE_HOME HOME="$WORK/matt" USERPROFILE="$WORK/matt" npx --yes "$SKILLS_CLI" add "$MATT_SKILLS" -g -a claude-code --copy -y && [[ -d $WORK/matt/.claude/skills/setup-matt-pocock-skills ]]; then
      for_tools matt_copy
    else
      failed "npx $SKILLS_CLI add $MATT_SKILLS"
    fi
    rm -rf "${WORK:?}/matt"
  else
    log "skipped Matt Pocock's skills: re-run and answer yes to get them"
  fi
}

# old_link name: true when the current tool's skills folder has the link an older version of the stack
# made to ~/.agents/skills/<name>, one of the repo's skills (Claude Code reads only its own folder).
# A link to one of Matt's skills is not one: it stays with them.
old_link() {
  local link="$T_SKILLS/$1"
  [[ -L $link && $(readlink "$link") == "$AGENTS_HOME/skills/$1" && -d $(stack_root)/shared/skills/$1 ]] && ours "$link"
}

# skill_link name: true when the current tool's skills folder has a link of that name: writing through
# it would change the folder it points to. An older version's link that still works (old_link) is left
# without a word, since old_skills_note covers it; any other gets one warning.
skill_link() {
  [[ -L $T_SKILLS/$1 ]] || return 1
  if [[ $MODE == install && $WARNED != *" $T_SKILLS/$1 "* ]] && ! { [[ -e $T_SKILLS/$1 ]] && old_link "$1"; }; then
    WARNED+=" $T_SKILLS/$1 "
    warn "skipped the skill $1 of $T_NAME: $T_SKILLS/$1 is a link to $(readlink "$T_SKILLS/$1"); remove the link to get the stack's own copy there"
  fi
}

# old_skills_note: older versions kept one copy of the repo's skills in ~/.agents/skills/, with a link
# each in ~/.claude/skills/. The install leaves those as they are, so the machine works as before, and
# says once how to move them: moving them by itself would take a skill away from a tool that cannot
# get its own copy in the same run.
old_skills_note() {
  local dir old
  [[ -e $AGENTS_HOME/$MANIFEST ]] || return 0
  for dir in "$(stack_root)"/shared/skills/*/; do
    old="$AGENTS_HOME/skills/$(basename "$dir")/SKILL.md"
    if [[ -e $old ]] && ours "$old"; then
      warn "an older version of the stack put its skills in $AGENTS_HOME/skills/. They still work there, but are no longer updated. To move them to each tool's own folder: ./install.sh --uninstall --only skills (see it first with --dry-run), then ./install.sh. A tool that this run says it skips, or that this repo has no folder for, would be left without them: solve that first"
      return 0
    fi
  done
}

# shared_skills: the skills every tool gets (shared/skills/), copied into the current tool's own skills
# folder. Not once into ~/.agents/skills/, as older versions did: Cursor, Kiro and others read that
# folder by themselves, so a tool this machine did not choose would load them.
shared_skills() {
  local dir name src stack
  stack="$(stack_root)"
  if foreign "$T_SKILLS/x"; then return 0; fi
  for dir in "$stack"/shared/skills/*/; do
    dir=${dir%/} # BSD find keeps the slash and prints dir//file
    name="$(basename "$dir")"
    # A tool that reads ~/.agents/skills/ and finds the skill there would load it twice.
    if [[ $MODE == install && -n $T_SHARED && -d $AGENTS_HOME/skills/$name ]]; then
      if ! { [[ -e $AGENTS_HOME/$MANIFEST ]] && ours "$AGENTS_HOME/skills/$name/SKILL.md"; }; then
        log "$T_NAME loads the skill $name from $AGENTS_HOME/skills/$name (yours: delete it to get the stack's copy), so no second copy goes to $T_SKILLS"
      fi
      continue
    fi
    while IFS= read -r -d '' src <&3; do
      skill_link "$name" || copy_file "$src" "$T_SKILLS/${src#"$stack/shared/skills/"}"
    done 3< <(find "$dir" -type f -not -path '*/__pycache__/*' -print0) # a skill's tests leave it in the checkout
  done
}

# tool_files: the files the current tool gets: the shared rules in its format, the shared skills and
# what its own folder holds.
tool_files() {
  local src name stack
  stack="$(stack_root)"
  if want rules; then
    for src in "$stack"/shared/rules/*.md; do
      [[ -e $src ]] || continue # a repo born without the personal rules may have none
      name="$(basename "$src" .md)"
      personal_ok "$name" || continue
      tool_do rule "$src" "$name"
    done
  fi
  if want skills; then
    if [[ $MODE == uninstall ]]; then old_links; fi
    shared_skills
  fi
  tool_do files
}

copy_stack_files() { for_tools tool_files; }

# steer origin dst: installs (or removes) the file the current tool renders from the repo file origin.
steer() {
  render "$1" "$2" >"$WORK/steer.md"
  copy_file "$WORK/steer.md" "$2" "$1"
  rm -f "$WORK/steer.md"
}

# old_shared_skills: the adoption lists, and the uninstall removes, the files of the shared skills
# where older versions put them, in ~/.agents/skills/ (MODE, as in copy_file).
old_shared_skills() {
  local src dst stack
  stack="$(stack_root)"
  [[ -d $AGENTS_HOME/skills ]] || return 0
  while IFS= read -r -d '' src <&3; do
    dst="$AGENTS_HOME/skills/${src#"$stack/shared/skills/"}"
    if [[ $MODE == adopt ]] || ours "$dst"; then copy_file "$src" "$dst"; fi
  done 3< <(find "$stack/shared/skills" -type f -not -path '*/__pycache__/*' -print0)
}

# old_links: the uninstall removes the links an older version made (old_link) from the current tool's
# skills folder.
old_links() {
  local link
  for link in "$T_SKILLS"/*; do
    old_link "$(basename "$link")" || continue
    act "remove link $link (an older version's, to $AGENTS_HOME/skills/)" rm_and_prune "$link"
    forget "$link"
  done
}

# ponytail_here: notes in PONYTAIL that the current tool has a Ponytail copy on disk (ponytail.mdc or ponytail.md).
ponytail_here() {
  if compgen -G "$T_HOME/*/ponytail.md*" >/dev/null; then PONYTAIL=1; fi
}

ponytail_installed() {
  PONYTAIL=0
  for_tools ponytail_here
  [[ $PONYTAIL == 1 ]]
}

# Ponytail is fetched from upstream, not vendored, so it always matches the original. The
# uninstall fetches it too, to remove only copies that still match; its plan (a dry run inside a
# real uninstall) already fetches, so the step count it asks about holds only the matching copies.
install_ponytail() {
  local src="$WORK/ponytail.mdc"
  want rules || return 0
  if [[ $MODE != install ]] && ! ponytail_installed; then return 0; fi
  if [[ $DRY_RUN == 1 && $MODE == adopt ]]; then
    log "Ponytail is on disk: the real run fetches $PONYTAIL_URL and offers to adopt the copies that match it too"
    return 0
  fi
  if [[ $DRY_RUN == 1 && $MODE == install ]]; then
    log "would fetch $PONYTAIL_URL and install it as the ponytail rule of each chosen tool, or show the diff"
    return 0
  fi
  # Not counted as a step: only the fetch tells whether a copy still matches.
  if [[ $DRY_RUN == 1 && $ASKED_DRY_RUN == 1 ]]; then
    log "would fetch $PONYTAIL_URL and remove the Ponytail copies that match it"
    return 0
  fi
  if [[ ! -s $src ]] && ! curl -fsSL "$PONYTAIL_URL" -o "$src"; then
    rm -f "$src"
    failed "fetching $PONYTAIL_URL (Ponytail skipped)"
    return 0
  fi
  for_tools tool_do rule "$src" ponytail
}

# model_note: the model ids are the owner's; an agent whose model the account lacks fails.
model_note() {
  local notes
  want rules || return 0
  notes="$(for_tools tool_do models)"
  [[ -n $notes ]] || return 0
  log "if your account does not have these models, change them (${STACK_README}model-slugs-are-examples):"
  sed 's/^/      /' <<<"$notes"
}

# workflow-preferences.mdc replaces model-slots.mdc; a .bak name keeps Cursor from loading it.
retire_model_slots() {
  local old="$CURSOR_HOME/rules/model-slots.mdc"
  [[ -e $old ]] || return 0
  if [[ $DRY_RUN == 1 ]]; then
    log "would ask to rename $old to model-slots.mdc.bak (replaced by workflow-preferences.mdc)"
  elif ask "Rename $old to model-slots.mdc.bak (replaced by workflow-preferences.mdc)?"; then
    mv "$old" "$old.bak"
    log "renamed $old"
  else
    warn "kept $old: it overlaps workflow-preferences.mdc"
  fi
}

# The tools. A tool is a name in TOOLS and, right below, its block of functions: the one place the
# shared steps reach it through, so no step names a tool. To add one: its folder at the stack root,
# its name here, its block (README, Add a tool). A helper that serves one tool (claude_md, rm_guard,
# retire_model_slots) is called only from that tool's block.
#   <name>_tool      Required. The facts the shared steps read, as T_ variables: T_HOME, its config
#                    folder, which the variable <NAME>_HOME moves (check.sh uses it); T_DIR, its folder at the stack root; T_NAME, T_BIN, T_URL and T_DOC, its CLI
#                    (name, binary, official installer, install docs); T_SKILLS, the folder it loads
#                    skills from; T_SHARED, 1 when it also loads skills from ~/.agents/skills/, else
#                    empty (a skill found there is not copied to T_SKILLS: the tool would load two).
#   <name>_rule      src name: installs one shared rule (shared/rules/, Ponytail) in the tool's format.
#   <name>_files     The files of its own folder, each through copy_file, which also serves the
#                    uninstall, the adoption and the repo switch (MODE).
#   <name>_settings  check|add|remove: its entries in a JSON file of the person (hooks, permissions).
#   <name>_models    Prints one line per installed file that holds a model id (model_note).
#   <name>_render    origin dst: prints the repo file origin as the tool gets it at dst (render).
# A step skips a function the tool does not have (tool_do).
TOOLS="cursor claude kiro"

cursor_tool() {
  T_HOME=$CURSOR_HOME T_DIR=cursor T_NAME="Cursor CLI" T_BIN=agent
  T_URL=https://cursor.com/install T_DOC=https://cursor.com/docs/cli/installation
  T_SKILLS=$CURSOR_HOME/skills T_SHARED=1
}

cursor_rule() { copy_file "$1" "$CURSOR_HOME/rules/$2.mdc"; }

# The rules only Cursor loads (CURSOR_ONLY); the shared ones go to every tool (tool_files).
cursor_files() {
  local name stack
  want rules || return 0
  stack="$(stack_root)"
  for name in $CURSOR_ONLY; do
    if [[ -e $stack/cursor/rules/$name.mdc ]] && personal_ok "$name"; then copy_file "$stack/cursor/rules/$name.mdc" "$CURSOR_HOME/rules/$name.mdc"; fi
  done
  if [[ $MODE == install ]]; then retire_model_slots; fi
}

cursor_settings() {
  local file="$CURSOR_HOME/hooks.json"
  want rtk || return 0
  case $1 in
    check) if [[ -e $file ]]; then json_object "$file"; fi ;;
    add) add_hook "$file" "$RTK_HOOK_PRESENT" "$RTK_HOOK_MERGE" ;;
    remove) remove_hook "$file" "$RTK_HOOK_PRESENT" "$RTK_HOOK_REMOVE" "$RTK_HOOK_MERGE" ;;
  esac
}

cursor_models() {
  printf '%s\n' "$CURSOR_HOME/rules/workflow-preferences.mdc: latest grok-*, Composer 2.5, claude-opus-5-5-medium"
  if personal_ok model-budget && [[ -e $(stack_root)/cursor/rules/model-budget.mdc ]]; then printf '%s\n' "$CURSOR_HOME/rules/model-budget.mdc: gemini-4-carbon"; fi
}

claude_tool() {
  T_HOME=$CLAUDE_HOME T_DIR=claude-code T_NAME="Claude Code" T_BIN=claude
  T_URL=https://claude.ai/install.sh T_DOC=https://code.claude.com/docs/en/setup
  T_SKILLS=$CLAUDE_HOME/skills T_SHARED=""
}

# Claude Code loads the shared rules unchanged; their frontmatter is Cursor's.
claude_rule() { copy_file "$1" "$CLAUDE_HOME/rules/$2.md"; }

claude_files() {
  local src rel name stack
  stack="$(stack_root)"
  while IFS= read -r -d '' src <&3; do
    rel="${src#"$stack/claude-code/"}"
    case $rel in
      "$AWAY") want away-mode || continue ;;
      permissions.json) continue ;; # merged into settings.json by claude_permissions, not copied
      rules/* | agents/* | hooks/*) want rules || continue ;;
      # Claude Code only (claude --bg, SendMessage): real folders, next to its copies of the shared skills.
      skills/*)
        name="${rel#skills/}" && name="${name%%/*}"
        if [[ " $EXTRAS " == *" $name "* ]]; then want "$name" || continue; else want skills || continue; fi
        ! skill_link "$name" || continue ;;
      # CLAUDE.md and RTK.md. RTK.md is never adopted: rtk init -g writes it too.
      *) { want rtk && [[ $MODE != adopt || $rel == CLAUDE.md ]]; } || continue ;;
    esac
    if [[ $rel == CLAUDE.md ]]; then claude_md "$src" "$CLAUDE_HOME/$rel"; else copy_file "$src" "$CLAUDE_HOME/$rel"; fi
  done 3< <(find "$stack/claude-code" -type f \( -name '*.md' -o -name '*.json' -o -name '*.py' \) -print0)
}

# The hook entries go in after the files they run are in place (rm_guard, away_mode). The uninstall
# takes the RTK hook out last, so its removal meets the .bak (remove_hook).
claude_settings() {
  local file="$CLAUDE_HOME/settings.json" name rest=""
  case $1 in
    check) if { want rtk || want rules || want away-mode; } && [[ -e $file ]]; then json_object "$file"; fi ;;
    add)
      if want rtk; then add_hook "$file" "$CLAUDE_RTK_HOOK_PRESENT" "$CLAUDE_RTK_HOOK_MERGE"; fi
      if want rules; then
        rm_guard add
        claude_permissions add
      fi
      if want away-mode; then away_mode add; fi
      for name in $EXTRAS; do
        if [[ -z $ONLY_PIECES && -d $(stack_root)/claude-code/skills/$name ]] && ! want "$name"; then rest+="${rest:+,}$name"; fi
      done
      if [[ -n $rest ]]; then log "optional pieces not on this machine: ${rest//,/, } (what they do: ${STACK_README}optional-pieces; to add: --only $rest)"; fi ;;
    remove)
      if want rules; then
        claude_permissions remove
        rm_guard remove
      fi
      if want away-mode; then away_mode remove; fi
      if want rtk; then remove_hook "$file" "$CLAUDE_RTK_HOOK_PRESENT" "$CLAUDE_RTK_HOOK_REMOVE" "$CLAUDE_RTK_HOOK_MERGE"; fi ;;
  esac
}

claude_models() { printf '%s\n' "$CLAUDE_HOME/agents/especialista.md: model: fable"; }

kiro_tool() {
  T_HOME=$KIRO_HOME T_DIR=kiro T_NAME="Kiro CLI" T_BIN=kiro-cli
  T_URL=https://cli.kiro.dev/install T_DOC=https://kiro.dev/docs/getting-started/installation/
  T_SKILLS=$KIRO_HOME/skills T_SHARED=1
}

# kiro_steering file: prints a rule as a Kiro steering file. Kiro reads `inclusion`, not
# Cursor's `alwaysApply`, so the Cursor frontmatter is replaced by `inclusion: always`.
kiro_steering() {
  printf -- '---\ninclusion: always\n---\n'
  awk 'NR == 1 && /^---$/ { fm = 1; next } fm && /^---$/ { fm = 0; next } !fm' "$1"
}

# Kiro steering gets its frontmatter swapped, and rtk.md its hook line.
kiro_render() {
  case $2 in
    "$KIRO_HOME"/steering/rtk.md)
      sed 's/by the Claude Code hook\./by the Kiro `PreToolUse` hook in `hooks\/rtk.json` (it reuses `rtk hook claude`, whose input and output Kiro accepts)./' "$1" | kiro_steering /dev/stdin ;;
    "$KIRO_HOME"/steering/*) kiro_steering "$1" ;;
    *) cat "$1" ;;
  esac
}

kiro_rule() { steer "$1" "$KIRO_HOME/steering/$2.md"; }

# kiro/ is copied as it is, plus rtk.md, made from Claude Code's RTK.md, the one source of the RTK
# instructions. rtk.md and the hook file are never adopted: rtk init -g writes those too.
kiro_files() {
  local src rel stack
  stack="$(stack_root)"
  if want rtk && [[ $MODE != adopt && -e $stack/claude-code/RTK.md ]]; then steer "$stack/claude-code/RTK.md" "$KIRO_HOME/steering/rtk.md"; fi
  while IFS= read -r -d '' src <&3; do
    rel="${src#"$stack/kiro/"}"
    case $rel in
      hooks/*) { want rtk && [[ $MODE != adopt ]] && rtk_hook_ok "$KIRO_HOME/$rel"; } || continue ;;
      *) want rules || continue ;;
    esac
    copy_file "$src" "$KIRO_HOME/$rel"
  done 3< <(find "$stack/kiro" -type f \( -name '*.md' -o -name '*.json' -o -name '*.yaml' \) -print0)
}

kiro_models() { printf '%s\n' "$KIRO_HOME/agents/*.md: model: claude-*-5.5 (paid plan), especialista gpt-5.6-sol"; }

# for_tools cmd...: runs cmd once per tool this run covers, with TOOL and its T_ facts set.
for_tools() {
  local t
  for t in $TOOLS; do
    want "$t" || continue
    TOOL=$t
    "${t}_tool"
    other_homes
    if foreign "$T_HOME/x"; then continue; fi
    "$@"
  done
  TOOL=""
}

# real_path dir: prints where dir really is, links followed. A part that does not exist yet is kept
# as written, after the real path of the last folder that does.
real_path() {
  local p=$1 tail="" r
  while [[ ! -d $p ]]; do
    tail="/$(basename "$p")$tail"
    p="$(dirname "$p")"
  done
  r="$(cd "$p" && pwd -P)"
  printf '%s%s\n' "${r%/}" "$tail"
}

# other_homes: fills OTHERS with the real path of each folder that is not the current tool's: the
# config folder of every other tool, chosen or not, and ~/.agents. One of those that is itself a link
# to the current tool's home is left out: the home is this tool's, and the other name only points at it.
other_homes() {
  local t h own
  own="$(real_path "$T_HOME")"
  OTHERS=""
  for t in $TOOLS -; do
    if [[ $t == - ]]; then h=$AGENTS_HOME; elif [[ $t == "$TOOL" ]]; then continue; else h="$(tool_fact "$t" T_HOME)"; fi
    if [[ -L $h && ! -L $T_HOME && $(real_path "$h") == "$own" ]]; then continue; fi
    OTHERS+="$(real_path "$h")"$'\n'
  done
}

# foreign dst: true, with one warning per folder, when the stack must not write dst for the current
# tool: the tool's home, or a folder in it (skills/, rules/), is a symlink into another tool's folder
# or into ~/.agents, or a symlink to a folder that does not exist. The stack writes only in the
# folders of the tools this machine chose, and through such a link it would configure the other one
# (or fail at mkdir). A link to any other folder that exists (a dotfiles repo) is the person's own
# layout and is followed. The uninstall still removes what the manifest lists.
foreign() {
  local d real root key why=""
  [[ -n $TOOL && $MODE != uninstall ]] || return 1
  d="$(dirname "$1")"
  while [[ ! -d $d ]]; do
    if [[ -L $d ]]; then why="$d is a link to $(readlink "$d"), which does not exist"; break; fi
    d="$(dirname "$d")"
  done
  if [[ -z $why ]]; then
    real="$(real_path "$d")"
    while IFS= read -r root; do
      if [[ -n $root && $real/ == "$root"/* ]]; then why="it leads into $root, the folder of another tool (or the one several tools read), and the stack writes only in the folders of the tools this machine chose"; break; fi
    done <<<"$OTHERS"
  fi
  [[ -n $why ]] || return 1
  key="${1#"$T_HOME"/}"
  if [[ $key == */* ]]; then key="$T_HOME/${key%%/*}"; else key=$T_HOME; fi
  if [[ $WARNED != *" $key "* ]]; then
    WARNED+=" $key "
    warn "skipped $key for $T_NAME: $why. Make it a folder of its own to get the stack's files there"
  fi
}

# tool_do verb args...: the current tool's <name>_<verb>, when it has one.
tool_do() {
  if declare -F "${TOOL}_$1" >/dev/null; then "${TOOL}_$1" "${@:2}"; fi
}

# tool_fact name var: prints one fact of a tool. In a subshell, so the T_ facts of the tool at work stay.
tool_fact() (
  "${1}_tool"
  printf '%s\n' "${!2}"
)

# tool_homes: prints the config folder of every tool, one per line.
tool_homes() {
  local t
  for t in $TOOLS; do tool_fact "$t" T_HOME; done
}

tool_cli() { install_cli "$T_NAME" "$T_BIN" "$T_URL" "$T_DOC"; }

# manifest_tools [links]: prints the tools the manifest lists a file or a hook entry of; with links,
# also a tool it lists only links of.
manifest_tools() {
  local m="$AGENTS_HOME/$MANIFEST" t out=""
  for t in $TOOLS; do
    if L="${1:-}" H="$(tool_fact "$t" T_HOME)/" awk '($1 != "link" || ENVIRON["L"] != "") && $1 != "at" && index($0, $1 " " ENVIRON["H"]) == 1 { f = 1 } END { exit !f }' "$m"; then out+=" $t"; fi
  done
  printf '%s\n' "${out# }"
}

# machine_tools: prints the tools this machine chose: the manifest's tools line. A manifest from
# before the choice was recorded has none: there, a tool counts as chosen when the manifest lists a
# file or a hook entry of it, so an update goes on as before and nobody has to answer again. Links do
# not count: the ones to Matt's skills outlive a full uninstall.
# shortcut: with no tools line left, a tool whose only lines are symlinks the uninstall kept counts as chosen again, when that is reported.
machine_tools() {
  local m="$AGENTS_HOME/$MANIFEST"
  [[ -e $m ]] || return 0
  if grep -q '^tools ' "$m"; then sed -n 's/^tools //p' "$m"; else manifest_tools; fi
}

# choose_tools: sets CHOSEN, the tools this run may touch, before anything is written. An install
# takes the tools the manifest remembers plus the ones named on the command line. With neither, it
# asks at a terminal and stops without one: a CLI on the PATH is shown as a hint and never taken as a
# choice, because a person who has their own Kiro config must not get the stack's steering, agents and
# permissions just because kiro-cli is installed. A tool that was not chosen gets no file, hook, CLI
# or question; the one line below names it, which is also how a tool added to the repo later shows up.
# A tool this repo has no folder for (a repo born with the copier answer drop) is not touched by a run
# from it, and stays remembered (REMEMBER): the choice is the machine's, whatever repo it follows.
# An uninstall covers the tools the manifest knows: its tools line, plus any tool it lists an entry
# of. A tool that was never chosen is not read, so a broken config of it cannot stop the uninstall.
# With no manifest (--legacy-uninstall) it goes by content alone, over every tool.
choose_tools() {
  local t stack named here="" hint="" rest="" m="$AGENTS_HOME/$MANIFEST"
  stack="$(stack_root)"
  CHOSEN="" REMEMBER=""
  for t in $TOOLS; do
    "${t}_tool" # no tool is at work yet, so its facts can be read in place
    if [[ -d $stack/$T_DIR ]]; then here+="${here:+ }$t"; fi
  done
  if [[ $MODE == uninstall ]]; then
    if [[ -e $m ]]; then named="$(machine_tools) $(manifest_tools links)"; else named=$here; fi
    for t in $here; do
      if [[ " $named " == *" $t "* ]]; then CHOSEN+="${CHOSEN:+ }$t"; fi
    done
    return 0
  fi
  named="$(machine_tools) $ASKED"
  if [[ -z ${named// /} ]]; then
    for t in $here; do
      if command -v "$(tool_fact "$t" T_BIN)" >/dev/null; then hint+=" $t"; fi
    done
    hint="${hint:+ On the PATH:$hint (a hint, not a choice).}"
    [[ -t 0 ]] || die "no tool chosen for this machine yet, and no terminal to ask at: nothing changed. Name the tools the person uses with --tools, e.g. --tools claude or --tools cursor,kiro (this repo has: $here).$hint Agents: ask the person which tools they use, do not pick for them."
    read -r -p "Which tools does this machine use? One or more of: $here, separated by spaces.$hint Only those are configured, the others are left alone: " named
    named="${named//,/ }"
    for t in $named; do [[ " $TOOLS " == *" $t "* ]] || die "unknown tool '$t' (this repo has: $here): nothing changed"; done
  fi
  for t in $TOOLS; do
    if [[ " $named " != *" $t "* ]]; then
      rest+="${rest:+, }$t"
      continue
    fi
    REMEMBER+="${REMEMBER:+ }$t"
    if [[ " $here " == *" $t "* ]]; then
      CHOSEN+="${CHOSEN:+ }$t"
    else
      warn "this repo has no $(tool_fact "$t" T_DIR)/ (it was born without that piece): nothing of $(tool_fact "$t" T_NAME) is installed or updated from here"
    fi
  done
  [[ -n $CHOSEN ]] || die "no tool chosen: nothing changed (this repo has: $here)"
  for t in $EXTRAS; do
    [[ " $ONLY_PIECES " == *" $t "* ]] || continue
    [[ -d $stack/claude-code/skills/$t ]] || die "this repo does not have the optional piece $t: nothing changed"
    want claude || die "$t is a piece of Claude Code, which is not among the tools of this run: nothing changed (to add both: --only claude,$t)"
  done
  log "tools of this machine: ${CHOSEN// /, }${rest:+ (left alone: $rest; --tools adds one)}"
}

# write_tools names: writes the choice to the manifest as its one line "tools <names>", so the next run
# (an update, --yes, /update-stack) keeps to it without a flag. With no names the line goes, so a full
# uninstall still leaves the manifest empty.
write_tools() {
  local m="$AGENTS_HOME/$MANIFEST"
  if [[ ! -e $m || $(sed -n 's/^tools //p' "$m") == "$1" ]]; then return 0; fi
  awk '!/^tools /' "$m" >"$m.new"
  if [[ -n $1 ]]; then printf 'tools %s\n' "$1" >>"$m.new"; fi
  mv "$m.new" "$m"
}

uninstall_steps() {
  COUNT=0
  copy_stack_files
  # What an older version left in ~/.agents/skills/ is of no single tool: it goes when the last tool does.
  if want skills && [[ -z $ONLY_TOOLS || (-z $LEFT && -e $AGENTS_HOME/$MANIFEST) ]]; then old_shared_skills; fi
  install_ponytail
  for_tools tool_do settings remove
}

# The plan is printed first (as a dry run), then applied after one yes.
uninstall() {
  local dry=$DRY_RUN m="$AGENTS_HOME/$MANIFEST" t
  # A second uninstall finds the emptied manifest, so only an older version's install has none.
  if [[ ! -e $m && $LEGACY != 1 ]]; then
    log "no $m, so nothing recorded to undo (nothing installed, or an install by an older version of the stack, without the manifest). For that last case --legacy-uninstall goes by content alone, and also removes a file you had before that matches the repo (an RTK.md and hook from rtk init -g, say)."
    return 0
  fi
  ASKED_DRY_RUN=$dry
  PERSONAL=1
  # A tool whose whole part goes (--only naming it and no piece, or no --only) is no longer chosen; one
  # this repo has no folder for stays, since nothing of it is undone from here. Read before the steps:
  # without a tools line, the tools come from the lines the steps drop.
  LEFT=""
  for t in $(machine_tools); do
    if [[ -n $ONLY_PIECES || " $CHOSEN " != *" $t "* || (-n $ONLY_TOOLS && " $ONLY_TOOLS " != *" $t "*) ]]; then LEFT+="${LEFT:+ }$t"; fi
  done
  log "uninstall: what the install recorded in $AGENTS_HOME/$MANIFEST goes (or gets its .bak back) if it still matches the repo, or an older committed version of it; what was there before stays, and so do CLIs, RTK and Matt's skills"
  DRY_RUN=1
  uninstall_steps
  # The dry run does not fetch Ponytail, so a copy on disk is a maybe, not "nothing".
  if ((COUNT == 0)) && ! { [[ $dry == 1 ]] && want rules && ponytail_installed; }; then
    log "nothing of the stack found"
    if [[ $dry != 1 && -z $ONLY_PIECES ]]; then write_tools "$LEFT"; fi
    return 0
  fi
  if [[ ! -e $m ]]; then
    warn "no $m (--legacy-uninstall): every file above that matches the repo goes, also one you had before the install (an RTK.md and hook from rtk init -g, say). Answer no if that is the case."
  fi
  if [[ $dry == 1 ]]; then log "dry run: nothing changed"; return 0; fi
  if ! ask "Apply the $COUNT uninstall steps above?"; then log "nothing changed"; return 0; fi
  DRY_RUN=0
  ASSUME_YES=1
  uninstall_steps
  if [[ -z $ONLY_PIECES ]]; then write_tools "$LEFT"; fi
  # A full legacy uninstall leaves the empty manifest too, so a later run neither goes by content nor adopts.
  if [[ -z $ONLY_TOOLS$ONLY_PIECES ]]; then
    mkdir -p "$AGENTS_HOME" && : >>"$m"
  fi
  # Nothing installed is left to be behind the repo: a full uninstall, or --only naming all there was.
  if [[ -e $m ]] && { [[ -z $ONLY_TOOLS$ONLY_PIECES ]] || ! grep -q '^from ' "$m"; }; then
    awk '!/^at /' "$m" >"$m.new" && mv "$m.new" "$m"
  fi
  if [[ -s $m ]]; then log "kept $m: it still lists what the uninstall left in place"; fi
  log "uninstalled. CLIs, RTK and Matt's skills stay: see ${STACK_README}uninstall"
}

# adoptable src dst origin: adds dst to ADOPT when it is a plain file identical to src or to an
# older committed version of origin. The RTK files never get here (<name>_files): rtk init -g writes those too.
adoptable() {
  if [[ -f $2 && ! -L $2 ]] && { cmp -s "$1" "$2" || past_version "$2" "$3" "$2"; }; then ADOPT+=("file $2"); fi
}

# adopt_scan: fills ADOPT with the stack files and skill links already on disk, for every piece of
# the chosen tools: what an install by a version without the manifest left, also in ~/.agents/skills/
# and as links to it. CLAUDE.md and the hook entries are skipped.
adopt_scan() {
  local MODE=adopt ONLY_TOOLS="" ONLY_PIECES="" PERSONAL=1
  copy_stack_files
  old_shared_skills
  install_ponytail
  for_tools adopt_links
}

adopt_links() {
  local link
  for link in "$T_SKILLS"/*; do
    if old_link "$(basename "$link")"; then ADOPT+=("link $link"); fi
  done
}

# start_manifest: a real install always leaves a manifest, even an empty one, so the uninstall knows
# that a file it does not list was there before. The first one offers, once, to adopt what an older
# version (without the manifest) installed.
start_manifest() {
  local m="$AGENTS_HOME/$MANIFEST" q
  [[ ! -e $m ]] || return 0
  ADOPT=()
  adopt_scan
  q="Adopt these ${#ADOPT[@]} files and links, already identical to the stack (an install by an older version), so --uninstall can remove them? Answer no if you had any of them before the stack."
  if [[ $DRY_RUN == 1 ]]; then
    log "would start $m (the list of changes the uninstall undoes)"
    if ((${#ADOPT[@]})); then printf '      %s\n' "${ADOPT[@]#* }"; log "would ask: $q"; fi
    return 0
  fi
  mkdir -p "$AGENTS_HOME"
  : >"$m"
  log "started $m: the uninstall undoes only the changes listed there; what is already in place counts as yours"
  ((${#ADOPT[@]})) || return 0
  printf '      %s\n' "${ADOPT[@]#* }"
  if ask "$q"; then
    printf '%s\n' "${ADOPT[@]}" >>"$m"
    log "adopted ${#ADOPT[@]} files and links: --uninstall removes them"
  else
    log "not adopted: those files and links count as yours, and --uninstall keeps them"
  fi
}

# switch_candidate src dst: adds dst to SWITCH when it differs from src and the manifest says it
# came from another repo.
switch_candidate() {
  local from
  [[ -f $2 && ! -L $2 ]] && ! cmp -s "$1" "$2" || return 0
  from="$(source_of "$2")"
  if [[ -n $from && $from != "$REPO" ]]; then SWITCH+=("$2 (from $from)"); fi
}

# switch_check: before any step. A machine follows one repo, the one its manifest names in the from
# lines; an install from another one (ai-stack, or another repo born from it) lists the files it would
# replace and asks once whether the machine moves. A no stops the run with nothing changed. --yes does
# not answer it: an agent runs with --yes, and would move the machine to a repo it picked by mistake.
# With no from line there is no other repo to compare with, so a repo that others are born from only
# says so.
switch_check() {
  local m="$AGENTS_HOME/$MANIFEST" others q
  if ! grep -q '^from ' "$m" 2>/dev/null; then
    # Only ai-stack and a Template repo have a copier.yml at the root; a Docs repo has none.
    if [[ -f $REPO/copier.yml ]]; then warn "no repo recorded on this machine yet, and $REPO is one that others are born from. If your team has one born from it (its LINEAGE.md says so), run that repo's install.sh instead: it installs this stack plus your team's pieces"; fi
    return 0
  fi
  others="$(R="$REPO" awk -F'\t' '/^from / && $2 != ENVIRON["R"] { print $2 }' "$m" | sort -u | paste -sd, -)"
  [[ -n $others ]] || return 0
  SWITCH=()
  local MODE=switch ONLY_TOOLS="" ONLY_PIECES="" PERSONAL=1 # the whole machine moves, whatever --only says
  copy_stack_files
  if ((${#SWITCH[@]})); then
    warn "installing from $REPO, but these ${#SWITCH[@]} files came from ${others//,/, } and differ from this repo's copies:"
    printf '      %s\n' "${SWITCH[@]}" >&2
  else
    warn "installing from $REPO, but this machine's files came from ${others//,/, } (none of them differs from this repo's copies today)"
  fi
  q="Move this machine to $REPO? From then on its updates come from there. Without --yes, a file that differs still shows its diff and asks before it is replaced."
  if [[ $DRY_RUN == 1 ]]; then log "would ask (--yes does not answer it, --switch-repo does): $q"; return 0; fi
  if [[ $SWITCH_REPO == 1 ]]; then log "yes (--switch-repo): $q"
  elif [[ $ASSUME_YES == 1 ]]; then die "nothing changed in your home folder: --yes does not answer this. Run install.sh from ${others//,/ or }, the repo this machine follows. Moving the machine to $REPO (also when it is the same repo at a new path) is the person's choice: an agent asks them, and adds --switch-repo only after they say yes"
  elif ! ask "$q"; then log "nothing changed in your home folder: run install.sh from ${others//,/ or } to keep those files"; return 1
  fi
  # The whole machine moves, also the files this run leaves alone: otherwise the next --yes from here would stop.
  # The at line goes: its commit is of the repo left behind.
  R="$REPO" awk -F'\t' '/^at / { next } /^from / { print $1 "\t" ENVIRON["R"]; next } { print }' "$m" >"$m.new"
  mv "$m.new" "$m"
}

# install_copier: copier, pinned, through uv (or pipx); asks first like the other installers.
install_copier() {
  local have cmd=()
  if command -v copier >/dev/null; then
    if [[ $DRY_RUN == 1 ]]; then log "copier present ($(command -v copier))"; return 0; fi
    have="$(copier --version 2>/dev/null | awk '{print $NF}')"
    if [[ $have == "$COPIER_PIN" ]]; then log "copier present ($have)"; else warn "copier ${have:-unknown} is not the pinned $COPIER_PIN: uv tool install --force copier==$COPIER_PIN"; fi
    return 0
  fi
  if command -v uv >/dev/null; then cmd=(uv tool install "copier==$COPIER_PIN")
  elif command -v pipx >/dev/null; then cmd=(pipx install "copier==$COPIER_PIN")
  else
    warn "copier not found, and neither uv nor pipx: install uv (https://docs.astral.sh/uv/getting-started/installation/), then run: uv tool install copier==$COPIER_PIN"
    return 0
  fi
  if [[ $DRY_RUN == 1 ]]; then
    log "would run (after a yes): ${cmd[*]}"
  elif ask "Install copier $COPIER_PIN (makes and updates docs repos, https://copier.readthedocs.io): ${cmd[*]} ?"; then
    "${cmd[@]}" || failed "${cmd[*]}"
  else
    log "skipped: run ${cmd[*]} yourself"
  fi
}

# hooks_path dir: turns on the versioned git hooks (.githooks/) of the repo that holds dir, which
# main passes as the folder of install.sh itself: ai-stack, or a docs repo with it in bootstrap/.
# Not the repo the shell is in: run from another repo, install.sh must not switch on that repo's
# hooks, code nobody asked to run. Git never runs a clone's hooks by itself (a clone must not run
# code without asking; running this repo's install.sh is that ask). Another core.hooksPath (a hooks
# manager, a global setting) stays as it is, with a warning: replacing it would switch its hooks off.
hooks_path() {
  local top cur
  top="$(git -C "$1" rev-parse --show-toplevel 2>/dev/null)" || return 0
  [[ -d $top/.githooks ]] || return 0
  cur="$(git -C "$top" config --get core.hooksPath)" || cur=
  if [[ $cur == .githooks ]]; then
    log "git hooks of $top already on (core.hooksPath .githooks)"
  elif [[ -n $cur ]]; then
    warn "core.hooksPath of $top is already $cur, so its .githooks/ stay off: left as is (point it at .githooks yourself if that is what you want)"
  elif [[ $DRY_RUN == 1 ]]; then
    log "would run: git -C $top config core.hooksPath .githooks"
  else
    # A failure (a leftover config.lock, a read-only .git) must not stop the install, which comes after this.
    if git -C "$top" config core.hooksPath .githooks; then log "git hooks of $top on: core.hooksPath .githooks"
    else warn "git hooks of $top not turned on (above): run git -C $top config core.hooksPath .githooks"; fi
  fi
}

# install_stack: the install, in order; each step skips what is already in place.
install_stack() {
  load_org_layer
  # Before switch_check: it is a setting of this clone, whichever repo the machine follows (ai-stack's own
  # clone needs its pre-push guard). Only in a full install: --only names the pieces to touch, and the git
  # hooks are none of them.
  if [[ -z $ONLY_TOOLS$ONLY_PIECES ]]; then hooks_path "$REPO"; fi
  switch_check || return 0
  if want cli; then for_tools tool_cli; fi
  start_manifest
  if [[ $DRY_RUN != 1 ]]; then write_tools "$REMEMBER"; fi
  if want skills; then old_skills_note; fi
  if want rtk; then install_rtk; fi
  if want skills; then install_matt_skills; fi
  if want cli; then install_copier; fi
  if want rules; then decide_personal; fi
  copy_stack_files
  for_tools tool_do settings add
  install_ponytail
  model_note
  record_commit
  if [[ $DRY_RUN == 1 ]]; then
    log "dry run done: nothing was written or downloaded"
  else
    log "done. Start a new session of each tool to load the rules."
  fi
}

main() {
  parse_args "$@"
  WORK="$(mktemp -d)"
  trap 'rm -rf "$WORK"' EXIT
  command -v jq >/dev/null ||
    die "jq is required: sudo apt install jq (Debian, Ubuntu), sudo dnf install jq (Fedora), brew install jq (macOS), winget install jqlang.jq (Windows)"
  # The manifest lives there: a dry run would print a plan that the real run cannot carry out.
  if [[ -L $AGENTS_HOME && ! -e $AGENTS_HOME ]]; then die "$AGENTS_HOME is a link to $(readlink "$AGENTS_HOME"), which does not exist: nothing changed. Make that folder, or remove the link, and run again"; fi
  # install.ps1 (Cursor on native Windows) writes C:\ paths, which never match the /c/ ones of Git Bash.
  if grep -q '^from [A-Za-z]:\\' "$AGENTS_HOME/$MANIFEST" 2>/dev/null; then
    die "$AGENTS_HOME/$MANIFEST is the one install.ps1 keeps for Cursor: nothing changed. Cursor is updated by install.ps1, in PowerShell. For Claude Code, use a manifest of its own and re-run: export AGENTS_HOME=\"\$HOME/.agents-claude\""
  fi
  left_in_cursor
  choose_tools
  if [[ ! -t 0 && $ASSUME_YES != 1 && $DRY_RUN != 1 ]]; then
    warn "stdin is not a terminal, so every question is answered no: remote installers, files that differ, hooks in existing files, personal rules and the uninstall are skipped. Run --dry-run, show its output to the user, then re-run with --yes."
  fi
  if [[ $DRY_RUN == 1 ]]; then log "dry run: nothing is written or downloaded"; fi
  check_json
  if [[ $MODE == uninstall ]]; then uninstall; else install_stack; fi
  if [[ -n $FAILED ]]; then warn "these steps failed: $FAILED. Fix the cause and re-run."; return 1; fi
}

# Sourcing (as check.sh does) loads the functions without running the install.
if [[ ${BASH_SOURCE[0]} == "$0" ]]; then main "$@"; fi
