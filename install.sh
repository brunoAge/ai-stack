#!/usr/bin/env bash
# Installs the personal Cursor CLI and Claude Code stack, plus Kiro CLI when `kiro-cli` is
# present or `--kiro` is passed. Runs from ai-stack (tool folders at its root) or from any repo
# born from it (tool folders under bootstrap/). Safe to re-run: it skips what is already in place and asks
# before overwriting a file that differs and before each remote installer. `--dry-run` shows the plan, `--uninstall` undoes it.
# `./install.sh --help` lists the options.
set -euo pipefail

REPO="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
CURSOR_HOME="${CURSOR_HOME:-$HOME/.cursor}"
AGENTS_HOME="${AGENTS_HOME:-$HOME/.agents}"
CLAUDE_HOME="${CLAUDE_HOME:-${CLAUDE_CONFIG_DIR:-$HOME/.claude}}"
KIRO_HOME="${KIRO_HOME:-$HOME/.kiro}"
WITH_KIRO="${WITH_KIRO:-0}" # test-only env (check.sh); users pass --kiro
DRY_RUN="${DRY_RUN:-0}"
ASSUME_YES="${ASSUME_YES:-0}"
PERSONAL="${PERSONAL:-}" # 1 installs the personal rules, 0 skips them, empty asks; test-only env, users pass --personal-rules
CLAUDE_PERMS="${CLAUDE_PERMS:-}" # 1 adds Claude Code's permission rules, 0 skips them, empty asks; test-only env, users pass --claude-permissions
MODE=install
SWITCH_REPO=0 # --switch-repo: this machine moves to this repo, answered apart from --yes (switch_check)
LEGACY=0 # --legacy-uninstall: an uninstall without a manifest goes by content alone
ONLY_TOOLS=""
ONLY_PIECES=""
COUNT=0
ASKED_DRY_RUN=0 # the user's --dry-run, apart from the dry-run plan a real uninstall prints first
WORK="${WORK:-}" # temp dir of this run; main creates it and removes it on exit; test-only env (check.sh, which sources the functions)
FAILED="" # remote steps that failed; the run goes on and exits non-zero at the end
export PATH="$HOME/.local/bin:$PATH"
# The install manifest, in AGENTS_HOME: one line "<kind> <path>" (kind: file, hook, line, link,
# allow, ask, deny; made for a hook config the stack created) per change the install made, so the
# uninstall undoes only those and keeps what was there before. Two more kinds undo nothing: from
# (record_source) and at (record_commit).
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
RTK_PIN=v0.45.0
RTK_URL=https://raw.githubusercontent.com/rtk-ai/rtk/b34be37caf3796b69a50952a28e60e32b5daad43/install.sh
# The owner's habits (acronyms in Portuguese, language, time zone, shell, sudo, Cursor model budget); installed only on request.
# A repo born with the copier answer `drop: personal-rules` has none of them, and a rule its Org layer file lists is not one.
PERSONAL_RULES="abbreviaturas pt-br horarios shell-zsh sudo-pkexec model-budget"
# The Org layer file of a Template repo, at the stack root (bootstrap/ in a repo born from ai-stack), so a
# Template repo declares its Org layer without an Override of this script: one piece per line,
# "required <path>" or "optional <path>", the path under the stack root (cursor/skills/aws-login).
# A rule listed there is the organization's: it installs by default, without the personal rules
# question, even when its name is in PERSONAL_RULES. Optional means a team may leave the piece out when
# its repo is born (a `drop` choice in the Template repo's copier.yml); a required piece has no such choice.
ORG_LAYER=org-layer.txt
ORG_RULES="" # the rules the Org layer file lists (only cursor/rules/<name>.mdc: the other tools get their rules from there), filled by load_org_layer
# Rules in cursor/rules/ that only Cursor loads: Claude Code and Kiro have their own workflow-preferences.
CURSOR_ONLY="workflow-preferences model-budget"
TOOLS="cursor claude kiro"
PIECES="cli rtk skills rules"
RTK_HOOK_PRESENT='.hooks.preToolUse[]? | select(.command == "rtk hook cursor")'
RTK_HOOK_MERGE='.version //= 1 | .hooks.preToolUse = ((.hooks.preToolUse // []) + [{"command": "rtk hook cursor", "matcher": "Shell"}])'
RTK_HOOK_REMOVE='.hooks.preToolUse |= map(select(.command != "rtk hook cursor")) | if .hooks.preToolUse == [] then del(.hooks.preToolUse) else . end | if .hooks == {} then del(.hooks) else . end'
CLAUDE_RTK_HOOK_PRESENT='.hooks.PreToolUse[]?.hooks[]? | select(.command == "rtk hook claude")'
CLAUDE_RTK_HOOK_MERGE='.hooks.PreToolUse = ((.hooks.PreToolUse // []) + [{"matcher": "Bash", "hooks": [{"type": "command", "command": "rtk hook claude"}]}])'
CLAUDE_RTK_HOOK_REMOVE='.hooks.PreToolUse |= map(if (.hooks | type) == "array" then (.hooks |= map(select(.command != "rtk hook claude")) | select(.hooks != [])) else . end) | if .hooks.PreToolUse == [] then del(.hooks.PreToolUse) else . end | if .hooks == {} then del(.hooks) else . end'
# The rm guard (claude-code/hooks/rm-fora-do-temp.py): a Claude Code hook that asks before an rm outside
# Claude Code's temp folder. Any entry that runs a file of that name counts as present, so an install
# by hand is not doubled; rm_guard_jq builds the rest, since the command names the file by its path.
RM_GUARD=hooks/rm-fora-do-temp.py
RM_GUARD_PRESENT='.hooks.PreToolUse[]?.hooks[]? | select((.command // "") | test("rm-fora-do-temp\\.py"))'
# Away mode (claude-code/hooks/away_mode.py): while ~/.claude/away-mode exists, it denies every approval
# prompt (PermissionRequest) and every git push and change to the switch or the settings (PreToolUse).
# Two entries, both matcher "*", recorded apart; present as the rm guard is, by the file name.
AWAY=hooks/away_mode.py
AWAY_PRE_PRESENT='.hooks.PreToolUse[]?.hooks[]? | select((.command // "") | test("away_mode\\.py"))'
AWAY_ASK_PRESENT="${AWAY_PRE_PRESENT//PreToolUse/PermissionRequest}"

log() { printf '==> %s\n' "$*"; }
warn() { printf 'WARN: %s\n' "$*" >&2; }
die() { printf 'ERROR: %s\n' "$*" >&2; exit 1; }

# stack_root: the folder with cursor/, claude-code/ and kiro/, by folder convention: the root in
# ai-stack, bootstrap/ in a repo born from it.
stack_root() {
  if [[ ! -d $REPO/cursor && -d $REPO/bootstrap/cursor ]]; then printf '%s\n' "$REPO/bootstrap"; else printf '%s\n' "$REPO"; fi
}

usage() {
  cat <<'EOF'
Usage: ./install.sh [options]

  -n, --dry-run      Show what would change; write nothing, download nothing.
  --only LIST        Only these parts, comma-separated. Tools: cursor, claude, kiro.
                     Pieces: cli (the agent CLIs and copier), rtk (RTK, its hooks, RTK.md,
                     the @RTK.md line in CLAUDE.md, Kiro's rtk.md),
                     skills (Matt Pocock's skills, update-stack, troglodita, Claude links,
                     Claude Code's sessoes and away-mode),
                     rules (rules, steering, agents, Ponytail, Kiro permissions,
                     Claude Code's rm guard and away mode hooks).
                     A tool alone gets all pieces; a piece alone goes to all tools;
                     both: only that piece for those tools. kiro implies --kiro.
  --kiro             Also install and configure Kiro CLI (configured anyway if
                     kiro-cli is on the PATH).
  --personal-rules   Also install the owner's personal rules (abbreviaturas, pt-br,
                     horarios, shell-zsh, sudo-pkexec, model-budget) without asking.
  --claude-permissions
                     Also add claude-code/permissions.json (allow read-only commands,
                     ask before git push, deny --output and --pre) to permissions in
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
                     The manifest stays (emptied by a full uninstall, still listing the
                     rest after --only). Without one it changes nothing.
  --legacy-uninstall For an install by an older version (no manifest): --uninstall going by
                     content alone, so a file you had before that matches the repo goes too.
  -h, --help         This help.

The first install without a manifest offers, once, to adopt the stack files and links
already on disk and identical to the repo (an older version's install), so --uninstall can
remove them; CLAUDE.md, the RTK files and the hook entries are never adopted (RTK's own
global init writes those too). No terminal answers no; --yes adopts.

Run from ai-stack or from a repo born from it (its tool folders are under bootstrap/): the
manifest notes which repo the files came from, and an install from another repo lists the files
it would replace and asks first (--yes does not answer it; --switch-repo does). A machine takes the
stack from one repo, the closest to its team: that one carries the pieces of the ones above it.

Env: CURSOR_HOME, CLAUDE_HOME (default $CLAUDE_CONFIG_DIR, else ~/.claude), KIRO_HOME,
AGENTS_HOME point at other folders; ASSUME_YES=1 is --yes, DRY_RUN=1 is --dry-run.
A remote installer that fails is reported and the run goes on; the exit code is then 1.
EOF
}

set_only() {
  local part
  [[ -n $1 ]] || die "--only needs a list, e.g. --only claude,rules"
  for part in ${1//,/ }; do
    if [[ " $TOOLS " == *" $part "* ]]; then
      ONLY_TOOLS+=" $part"
      if [[ $part == kiro ]]; then WITH_KIRO=1; fi
    elif [[ " $PIECES " == *" $part "* ]]; then
      ONLY_PIECES+=" $part"
    else
      die "unknown part '$part' in --only (tools: $TOOLS; pieces: $PIECES)"
    fi
  done
}

parse_args() {
  while (($#)); do
    case $1 in
      --dry-run | -n) DRY_RUN=1 ;;
      --yes | -y) ASSUME_YES=1 ;;
      --kiro) WITH_KIRO=1 ;;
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
}

# want part...: true when every named part (tool or piece) is selected. Kiro also needs --kiro or kiro-cli.
want() {
  local part
  for part; do
    if [[ " $TOOLS " == *" $part "* ]]; then
      [[ -z $ONLY_TOOLS || " $ONLY_TOOLS " == *" $part "* ]] || return 1
      [[ $part != kiro || $WITH_KIRO == 1 ]] || return 1
    else
      [[ -z $ONLY_PIECES || " $ONLY_PIECES " == *" $part "* ]] || return 1
    fi
  done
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
    if [[ $path == cursor/rules/*.mdc ]]; then ORG_RULES+=" $(basename "$path" .mdc)"; fi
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
    if [[ -e $stack/cursor/rules/$name.mdc && " $ORG_RULES " != *" $name "* ]]; then here+="${here:+ }$name"; fi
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
check_json() {
  if want rtk cursor && [[ -e $CURSOR_HOME/hooks.json ]]; then json_object "$CURSOR_HOME/hooks.json"; fi
  if want claude && { want rtk || want rules; } && [[ -e $CLAUDE_HOME/settings.json ]]; then json_object "$CLAUDE_HOME/settings.json"; fi
}

# json_object file: stops the run, before any temp file or write, when file is not a JSON object.
json_object() {
  jq -e 'type == "object"' "$1" >/dev/null 2>&1 ||
    die "$1 is not a valid JSON object; fix it (jq . '$1' shows the error) and re-run. Nothing was written to it."
}

# prune_dirs dir: removes dir and its parents while empty, stopping below the tool home.
prune_dirs() {
  local dir=$1 home stop=""
  for home in "$CURSOR_HOME" "$CLAUDE_HOME" "$KIRO_HOME" "$AGENTS_HOME"; do
    if [[ $dir == "$home" || $dir == "$home"/* ]]; then stop=$home; fi
  done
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
# Not with --only naming pieces, or leaving out a tool this machine has (the others may be behind), nor with
# no terminal and no --yes (every file that differs was kept): the line stays as it was, and the notice with it.
record_commit() {
  local m="$AGENTS_HOME/$MANIFEST" sha
  [[ $DRY_RUN != 1 && -z $ONLY_PIECES && ($ASSUME_YES == 1 || -t 0) && -e $m ]] || return 0
  if [[ -n $ONLY_TOOLS ]]; then
    want cursor || ! grep -qF "from $CURSOR_HOME/" "$m" || return 0
    want claude || ! grep -qF "from $CLAUDE_HOME/" "$m" || return 0
    want kiro || ! grep -qF "from $KIRO_HOME/" "$m" || return 0
  fi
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
  # Not a pipe: grep -q stops at the first match, and with pipefail cut's SIGPIPE would fail the test.
  grep -qxF "$1" < <(cut -d' ' -f2- "$m")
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

# render origin dst: prints the repo file origin as the stack installs it at dst (Kiro steering
# gets its frontmatter swapped, and rtk.md its hook line).
render() {
  case $2 in
    "$KIRO_HOME"/steering/rtk.md)
      sed 's/by the Claude Code hook\./by the Kiro `PreToolUse` hook in `hooks\/rtk.json` (it reuses `rtk hook claude`, whose input and output Kiro accepts)./' "$1" | kiro_steering /dev/stdin ;;
    "$KIRO_HOME"/steering/*) kiro_steering "$1" ;;
    *) cat "$1" ;;
  esac
}

# past_version file origin dst: true when file holds a committed version of the repo file origin,
# as installed at dst: an older copy of the stack, not the user's. No git checkout: false.
# shortcut: Ponytail is not in the repo, so an older pin's copy counts as the user's; fine until the pin moves often.
past_version() {
  local file=$1 origin=$2 dst=$3 sha
  [[ -e $file && $origin == "$REPO"/* && -e $REPO/.git ]] && command -v git >/dev/null || return 1
  # --raw lists the blob before and after each commit that touched origin.
  for sha in $(git -C "$REPO" log --all --format= --raw --no-abbrev -- "${origin#"$REPO/"}" 2>/dev/null | awk '{print $3; print $4}' | sort -u); do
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
    run_installer "$RTK_URL" sh "RTK_VERSION=$RTK_PIN"
  fi
}

# hook_hint file add|remove expr [what]: a hook config that is a symlink is not written through (the
# uninstall's mv would replace the link); this prints the command to run on the file it points to.
hook_hint() {
  local target
  target="$(readlink -f "$1")"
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
# rm_guard_jq builds the rm guard's, with matcher "*" (every tool) and, for the second, PermissionRequest.
away_mode_jq() {
  local cmd q
  printf -v cmd 'python3 %q' "$CLAUDE_HOME/$AWAY"
  q="$(jq -n --arg c "$cmd" '$c')"
  AWAY_PRE_MERGE="${CLAUDE_RTK_HOOK_MERGE//'"rtk hook claude"'/"$q"}"
  AWAY_PRE_MERGE="${AWAY_PRE_MERGE//'"Bash"'/'"*"'}"
  AWAY_PRE_EXACT="${CLAUDE_RTK_HOOK_PRESENT//'"rtk hook claude"'/"$q"}"
  AWAY_PRE_REMOVE="${CLAUDE_RTK_HOOK_REMOVE//'"rtk hook claude"'/"$q"}"
  AWAY_ASK_MERGE="${AWAY_PRE_MERGE//PreToolUse/PermissionRequest}"
  AWAY_ASK_EXACT="${AWAY_PRE_EXACT//PreToolUse/PermissionRequest}"
  AWAY_ASK_REMOVE="${AWAY_PRE_REMOVE//PreToolUse/PermissionRequest}"
}

# claude_permissions add|remove: the rules of claude-code/permissions.json (permissions.allow,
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
  # The rules settings.json lacks, per list, in permissions.json's order.
  rules="$(jq -c --slurpfile cur <(if [[ -e $file ]]; then cat "$file"; else echo '{}'; fi) '.permissions | with_entries(.value -= ($cur[0].permissions[.key] // [])) | with_entries(select(.value != []))' "$src")"
  if [[ $rules == "{}" ]]; then log "the rules of claude-code/permissions.json are present in $file"; return 0; fi
  if [[ $CLAUDE_PERMS == 0 ]]; then log "rules of claude-code/permissions.json not added (--claude-permissions adds them)"; return 0; fi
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

# rm_guard add|remove: the rm guard entry in ~/.claude/settings.json, added after its file is in
# place. It runs python3, so without python3 on the PATH it is not added (it would fail on every
# shell command).
rm_guard() {
  local file="$CLAUDE_HOME/settings.json"
  rm_guard_jq
  if [[ $1 == remove ]]; then
    remove_hook "$file" "$RM_GUARD_EXACT" "$RM_GUARD_REMOVE" "$RM_GUARD_MERGE" "rm guard hook" "$file#rm-guard"
  elif ! command -v python3 >/dev/null; then
    warn "python3 is not on the PATH: rm guard hook not added to $file. Install Python 3.9 or later, then re-run."
  elif [[ -e $CLAUDE_HOME/$RM_GUARD || $DRY_RUN == 1 ]]; then
    add_hook "$file" "$RM_GUARD_PRESENT" "$RM_GUARD_MERGE" "rm guard hook" "$file#rm-guard"
  fi
}

# away_mode add|remove: the two away mode entries in ~/.claude/settings.json, added after the hook file
# is in place and only with python3 on the PATH, as rm_guard does. Without the marker the hook does nothing.
away_mode() {
  local file="$CLAUDE_HOME/settings.json"
  away_mode_jq
  if [[ $1 == remove ]]; then
    remove_hook "$file" "$AWAY_ASK_EXACT" "$AWAY_ASK_REMOVE" "$AWAY_ASK_MERGE" "away mode prompt hook" "$file#away-mode-prompt"
    remove_hook "$file" "$AWAY_PRE_EXACT" "$AWAY_PRE_REMOVE" "$AWAY_PRE_MERGE" "away mode tool hook" "$file#away-mode-tool"
  elif ! command -v python3 >/dev/null; then
    warn "python3 is not on the PATH: away mode hooks not added to $file. Install Python 3.9 or later, then re-run."
  elif [[ -e $CLAUDE_HOME/$AWAY || $DRY_RUN == 1 ]]; then
    add_hook "$file" "$AWAY_PRE_PRESENT" "$AWAY_PRE_MERGE" "away mode tool hook" "$file#away-mode-tool"
    add_hook "$file" "$AWAY_ASK_PRESENT" "$AWAY_ASK_MERGE" "away mode prompt hook" "$file#away-mode-prompt"
  fi
}

install_matt_skills() {
  if [[ -d $AGENTS_HOME/skills/setup-matt-pocock-skills || -d $CURSOR_HOME/skills/setup-matt-pocock-skills ]]; then
    log "Matt Pocock skills present (update them with /update-stack)"
  elif ! command -v npx >/dev/null; then
    warn "npx not found: install Node.js, then run: npx $SKILLS_CLI add $MATT_SKILLS -g -a cursor"
  elif [[ $DRY_RUN == 1 ]]; then
    log "would run (after a yes): npx --yes $SKILLS_CLI add $MATT_SKILLS -g -a cursor -y"
  elif ask "Install Matt Pocock's skills (https://github.com/mattpocock/skills at the pinned commit): npx --yes $SKILLS_CLI add $MATT_SKILLS -g -a cursor -y ?"; then
    log "installing Matt Pocock skills (https://github.com/mattpocock/skills)"
    npx --yes "$SKILLS_CLI" add "$MATT_SKILLS" -g -a cursor -y || failed "npx $SKILLS_CLI add $MATT_SKILLS"
  else
    log "skipped: run npx --yes $SKILLS_CLI add $MATT_SKILLS -g -a cursor -y yourself"
  fi
}

copy_stack_files() {
  local src name rel stack
  stack="$(stack_root)"
  if want rules; then
    for src in "$stack"/cursor/rules/*.mdc; do
      name="$(basename "$src" .mdc)"
      personal_ok "$name" || continue
      if want cursor; then copy_file "$src" "$CURSOR_HOME/rules/$name.mdc"; fi
      # Claude Code loads the shared .mdc rules unchanged as .md.
      if want claude && [[ " $CURSOR_ONLY " != *" $name "* ]]; then copy_file "$src" "$CLAUDE_HOME/rules/$name.md"; fi
    done
  fi
  if want skills; then
    while IFS= read -r -d '' src <&3; do
      copy_file "$src" "$AGENTS_HOME/skills/${src#"$stack/cursor/skills/"}"
    done 3< <(find "$stack/cursor/skills" -type f -not -path '*/__pycache__/*' -print0) # a skill's tests leave it in the checkout
  fi
  if want claude; then
    while IFS= read -r -d '' src <&3; do
      rel="${src#"$stack/claude-code/"}"
      case $rel in
        permissions.json) continue ;; # merged into settings.json by claude_permissions, not copied
        rules/* | agents/* | hooks/*) want rules || continue ;;
        # Claude Code only (claude --bg, SendMessage): copied into ~/.claude/skills/, not ~/.agents/skills/, which Cursor and Kiro read.
        skills/*)
          want skills || continue
          name="${rel#skills/}" && name="${name%%/*}"
          # A link there is a shared skill of the same name (~/.agents/skills/): writing through it would change that one.
          if [[ -L $CLAUDE_HOME/skills/$name ]]; then
            if [[ $MODE == install ]]; then warn "skipped $CLAUDE_HOME/$rel: $CLAUDE_HOME/skills/$name is a link to $(readlink "$CLAUDE_HOME/skills/$name"); remove the link to get Claude Code's own $name"; fi
            continue
          fi ;;
        *) want rtk || continue ;; # CLAUDE.md and RTK.md
      esac
      if [[ $rel == CLAUDE.md ]]; then claude_md "$src" "$CLAUDE_HOME/$rel"; else copy_file "$src" "$CLAUDE_HOME/$rel"; fi
    done 3< <(find "$stack/claude-code" -type f \( -name '*.md' -o -name '*.json' -o -name '*.py' \) -print0)
  fi
}

# kiro_steering file: prints a rule as a Kiro steering file. Kiro reads `inclusion`, not
# Cursor's `alwaysApply`, so the Cursor frontmatter is replaced by `inclusion: always`.
kiro_steering() {
  printf -- '---\ninclusion: always\n---\n'
  awk 'NR == 1 && /^---$/ { fm = 1; next } fm && /^---$/ { fm = 0; next } !fm' "$1"
}

# steer origin dst: installs (or removes) the Kiro steering file made from the repo file origin.
steer() {
  render "$1" "$2" >"$WORK/steer.md"
  copy_file "$WORK/steer.md" "$2" "$1"
  rm -f "$WORK/steer.md"
}

# Kiro gets the shared rules and RTK.md as steering, generated from the same sources, plus kiro/.
# Skills need nothing: Kiro CLI 3.7.1+ reads ~/.agents/skills/ itself.
copy_kiro_files() {
  local src rel name stack
  want kiro || return 0
  stack="$(stack_root)"
  # A repo born with the Kiro piece left out (copier question drop) has no kiro/.
  if [[ ! -d $stack/kiro ]]; then log "no kiro/ in $stack: Kiro part skipped"; return 0; fi
  if want rules; then
    for src in "$stack"/cursor/rules/*.mdc; do
      name="$(basename "$src" .mdc)"
      [[ " $CURSOR_ONLY " != *" $name "* ]] || continue
      personal_ok "$name" || continue
      steer "$src" "$KIRO_HOME/steering/$name.md"
    done
  fi
  if want rtk; then steer "$stack/claude-code/RTK.md" "$KIRO_HOME/steering/rtk.md"; fi
  while IFS= read -r -d '' src <&3; do
    rel="${src#"$stack/kiro/"}"
    case $rel in
      hooks/*) { want rtk && rtk_hook_ok "$KIRO_HOME/$rel"; } || continue ;;
      *) want rules || continue ;;
    esac
    copy_file "$src" "$KIRO_HOME/$rel"
  done 3< <(find "$stack/kiro" -type f \( -name '*.md' -o -name '*.json' -o -name '*.yaml' \) -print0)
}

# Claude Code reads ~/.claude/skills/; the skills CLI and this repo write ~/.agents/skills/.
# One link per skill, not the whole folder: ~/.claude/skills/ also holds real folders (claude.ai's synced/).
link_claude_skills() {
  local dir name stack
  stack="$(stack_root)"
  if [[ $DRY_RUN != 1 ]]; then mkdir -p "$CLAUDE_HOME/skills"; fi
  # A dry run has not copied the repo's skills yet, so it lists them too.
  for dir in "$AGENTS_HOME"/skills/*/ "$stack"/cursor/skills/*/; do
    [[ -d $dir ]] || continue
    name="$(basename "$dir")"
    [[ $dir == "$stack"/* && -d $AGENTS_HOME/skills/$name ]] && continue
    [[ -e $CLAUDE_HOME/skills/$name || -L $CLAUDE_HOME/skills/$name ]] && continue
    if [[ $DRY_RUN == 1 ]]; then
      log "would link $CLAUDE_HOME/skills/$name"
    elif [[ -d $AGENTS_HOME/skills/$name ]]; then
      record link "$CLAUDE_HOME/skills/$name"
      ln -s "$AGENTS_HOME/skills/$name" "$CLAUDE_HOME/skills/$name"
      log "linked $CLAUDE_HOME/skills/$name"
    fi
  done
}

# unlink_claude_skills: removes the links link_claude_skills made whose skill is gone, or is
# one of the repo's skills about to be removed. Links to Matt's skills stay with them.
unlink_claude_skills() {
  local link name target stack
  stack="$(stack_root)"
  for link in "$CLAUDE_HOME"/skills/*; do
    [[ -L $link ]] || continue
    name="$(basename "$link")"
    target="$(readlink "$link")"
    [[ $target == "$AGENTS_HOME/skills/$name" ]] || continue
    if [[ -e $target ]] && ! { [[ -d $stack/cursor/skills/$name ]] && diff -rq -x __pycache__ "$stack/cursor/skills/$name" "$target" >/dev/null 2>&1; }; then
      continue
    fi
    if ! ours "$link"; then log "kept $link: it was there before the stack"; continue; fi
    act "remove link $link" rm_and_prune "$link"
    forget "$link"
  done
}

ponytail_installed() { [[ -e $CURSOR_HOME/rules/ponytail.mdc || -e $CLAUDE_HOME/rules/ponytail.md || -e $KIRO_HOME/steering/ponytail.md ]]; }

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
    log "would fetch $PONYTAIL_URL and install it as ponytail.mdc (Cursor), ponytail.md (Claude Code, Kiro steering), or show the diff"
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
  if want cursor; then copy_file "$src" "$CURSOR_HOME/rules/ponytail.mdc"; fi
  if want claude; then copy_file "$src" "$CLAUDE_HOME/rules/ponytail.md"; fi
  if want kiro; then
    kiro_steering "$src" >"$WORK/ponytail.kiro.md"
    copy_file "$WORK/ponytail.kiro.md" "$KIRO_HOME/steering/ponytail.md"
  fi
}

# model_note: the model ids are the owner's; an agent whose model the account lacks fails.
model_note() {
  local notes=()
  if want rules cursor; then notes+=("$CURSOR_HOME/rules/workflow-preferences.mdc: latest grok-*, Composer 2.5, claude-opus-5-5-medium"); fi
  if want rules cursor && personal_ok model-budget && [[ -e $(stack_root)/cursor/rules/model-budget.mdc ]]; then notes+=("$CURSOR_HOME/rules/model-budget.mdc: gemini-4-carbon"); fi
  if want rules claude; then notes+=("$CLAUDE_HOME/agents/especialista.md: model: fable"); fi
  if want rules kiro; then notes+=("$KIRO_HOME/agents/*.md: model: claude-*-5.5 (paid plan), especialista gpt-5.6-sol"); fi
  ((${#notes[@]})) || return 0
  log "if your account does not have these models, change them (${STACK_README}model-slugs-are-examples):"
  printf '      %s\n' "${notes[@]}"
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

uninstall_steps() {
  COUNT=0
  if want skills claude; then unlink_claude_skills; fi
  copy_stack_files
  copy_kiro_files
  install_ponytail
  if want rtk cursor; then remove_hook "$CURSOR_HOME/hooks.json" "$RTK_HOOK_PRESENT" "$RTK_HOOK_REMOVE" "$RTK_HOOK_MERGE"; fi
  if want rules claude; then claude_permissions remove; fi
  if want rules claude; then rm_guard remove; fi
  if want rules claude; then away_mode remove; fi
  if want rtk claude; then remove_hook "$CLAUDE_HOME/settings.json" "$CLAUDE_RTK_HOOK_PRESENT" "$CLAUDE_RTK_HOOK_REMOVE" "$CLAUDE_RTK_HOOK_MERGE"; fi
}

# The plan is printed first (as a dry run), then applied after one yes.
uninstall() {
  local dry=$DRY_RUN m="$AGENTS_HOME/$MANIFEST"
  # A second uninstall finds the emptied manifest, so only an older version's install has none.
  if [[ ! -e $m && $LEGACY != 1 ]]; then
    log "no $m, so nothing recorded to undo (nothing installed, or an install by an older version of the stack, without the manifest). For that last case --legacy-uninstall goes by content alone, and also removes a file you had before that matches the repo (an RTK.md and hook from rtk init -g, say)."
    return 0
  fi
  ASKED_DRY_RUN=$dry
  WITH_KIRO=1
  PERSONAL=1
  log "uninstall: what the install recorded in $AGENTS_HOME/$MANIFEST goes (or gets its .bak back) if it still matches the repo, or an older committed version of it; what was there before stays, and so do CLIs, RTK and Matt's skills"
  DRY_RUN=1
  uninstall_steps
  # The dry run does not fetch Ponytail, so a copy on disk is a maybe, not "nothing".
  if ((COUNT == 0)) && ! { [[ $dry == 1 ]] && want rules && ponytail_installed; }; then log "nothing of the stack found"; return 0; fi
  if [[ ! -e $m ]]; then
    warn "no $m (--legacy-uninstall): every file above that matches the repo goes, also one you had before the install (an RTK.md and hook from rtk init -g, say). Answer no if that is the case."
  fi
  if [[ $dry == 1 ]]; then log "dry run: nothing changed"; return 0; fi
  if ! ask "Apply the $COUNT uninstall steps above?"; then log "nothing changed"; return 0; fi
  DRY_RUN=0
  ASSUME_YES=1
  uninstall_steps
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
# older committed version of origin. The RTK files are left out: rtk init -g writes those too.
adoptable() {
  case $2 in "$CLAUDE_HOME"/RTK.md | "$KIRO_HOME"/steering/rtk.md | "$KIRO_HOME"/hooks/*) return 0 ;; esac
  if [[ -f $2 && ! -L $2 ]] && { cmp -s "$1" "$2" || past_version "$2" "$3" "$2"; }; then ADOPT+=("file $2"); fi
}

# adopt_scan: fills ADOPT with the stack files and skill links already on disk, for every part:
# what an install by a version without the manifest left. CLAUDE.md and the hook entries are skipped.
adopt_scan() {
  local MODE=adopt ONLY_TOOLS="" ONLY_PIECES="" WITH_KIRO=1 PERSONAL=1 link name stack
  stack="$(stack_root)"
  copy_stack_files
  copy_kiro_files
  install_ponytail
  for link in "$CLAUDE_HOME"/skills/*; do
    name="$(basename "$link")"
    if [[ -L $link && $(readlink "$link") == "$AGENTS_HOME/skills/$name" && -d $stack/cursor/skills/$name ]]; then ADOPT+=("link $link"); fi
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
  local MODE=switch ONLY_TOOLS="" ONLY_PIECES="" WITH_KIRO=1 PERSONAL=1 # the whole machine moves, whatever --only says
  copy_stack_files
  copy_kiro_files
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
  # Before the kiro-cli check, so it fires only for --kiro (or --only kiro), not for kiro-cli on the PATH.
  if [[ $WITH_KIRO == 1 && ! -d $(stack_root)/kiro ]]; then warn "this repo has no Kiro files (it was born without the kiro piece): --kiro or --only kiro only installs the Kiro CLI"; fi
  if command -v kiro-cli >/dev/null; then WITH_KIRO=1; fi
  if [[ $WITH_KIRO != 1 && (-z $ONLY_TOOLS) ]]; then log "Kiro CLI not found, Kiro part skipped (--kiro installs it)"; fi
  load_org_layer
  # Before switch_check: it is a setting of this clone, whichever repo the machine follows (ai-stack's own
  # clone needs its pre-push guard). Only in a full install: --only names the pieces to touch, and the git
  # hooks are none of them.
  if [[ -z $ONLY_TOOLS$ONLY_PIECES ]]; then hooks_path "$REPO"; fi
  switch_check || return 0
  if want cli cursor; then install_cli "Cursor CLI" agent https://cursor.com/install https://cursor.com/docs/cli/installation; fi
  if want cli claude; then install_cli "Claude Code" claude https://claude.ai/install.sh https://code.claude.com/docs/en/setup; fi
  # Kiro is optional: configured when kiro-cli is installed, installed only with --kiro.
  if want cli kiro; then install_cli "Kiro CLI" kiro-cli https://cli.kiro.dev/install https://kiro.dev/docs/getting-started/installation/; fi
  start_manifest
  if want rtk; then install_rtk; fi
  if want rtk cursor; then add_hook "$CURSOR_HOME/hooks.json" "$RTK_HOOK_PRESENT" "$RTK_HOOK_MERGE"; fi
  if want rtk claude; then add_hook "$CLAUDE_HOME/settings.json" "$CLAUDE_RTK_HOOK_PRESENT" "$CLAUDE_RTK_HOOK_MERGE"; fi
  if want skills; then install_matt_skills; fi
  if want cli; then install_copier; fi
  if want rules; then decide_personal; fi
  copy_stack_files
  if want rules claude; then rm_guard add; fi
  if want rules claude; then away_mode add; fi
  if want rules claude; then claude_permissions add; fi
  copy_kiro_files
  install_ponytail
  if want skills claude; then link_claude_skills; fi
  if want rules cursor; then retire_model_slots; fi
  model_note
  record_commit
  if [[ $DRY_RUN == 1 ]]; then
    log "dry run done: nothing was written or downloaded"
  else
    log "done. Start a new agent chat, Claude Code or Kiro session to load the rules."
  fi
}

main() {
  parse_args "$@"
  WORK="$(mktemp -d)"
  trap 'rm -rf "$WORK"' EXIT
  command -v jq >/dev/null ||
    die "jq is required: sudo apt install jq (Debian, Ubuntu), sudo dnf install jq (Fedora), brew install jq (macOS)"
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
