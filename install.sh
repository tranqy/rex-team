#!/usr/bin/env bash
# Install the Rex team standard on this machine. Safe to run again.
#   ./install.sh                  link the team skills and rex-tell, and write the Rex sections
#                                 into ~/.claude/CLAUDE.md
#   ./install.sh --check          report what is installed, change nothing
#   --claude-md FILE              write the sections into FILE (the source, when the live
#                                 ~/.claude/CLAUDE.md is a copy of a file kept elsewhere)
#   --sandbox NAME|none           the sandbox members run in: an adapter in sandboxes/, a name of
#                                 your own, or none. Default: worked out from the machine
#                                 (sandboxes/README.md, "Where the choice is recorded")
#   --launcher "CMD"              the launcher command that goes in front of `claude`. Default: safe
#   --staging-md FILE|none        a section telling agents how to ask this machine's escalation agent
#                                 for sandbox permissions (sandboxes/ESCALATION.md); none skips it.
#                                 Default: none, or mac/claude-md-staging.md with agent-safehouse
# Settings a machine always needs go in ~/.config/rex-team/install.env as KEY=value lines (CLAUDE_MD=,
# SANDBOX=, SANDBOX_LAUNCHER=, STAGING_MD=), so a plain re-run does the right thing. Flags win over it.
# It leaves other sections of CLAUDE.md alone.
set -euo pipefail
ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
SKILLS="$HOME/.claude/skills"
AGENTS_SKILLS="$HOME/.agents/skills"      # shared skills folder other agent CLIs read, if present
BIN="$HOME/.local/bin"
LIVE_MD="$HOME/.claude/CLAUDE.md"
CLAUDE_MD="$LIVE_MD"
STAGING_MD=                               # optional; see --staging-md. Empty: the sandbox's default
SANDBOX=                                  # see --sandbox. Empty: worked out below
LAUNCHER=                                 # see --launcher
MACHINE_ENV="$HOME/.config/rex-team/install.env"
CHECK=0

expand() { case "$1" in "~/"*) printf '%s\n' "$HOME/${1#\~/}" ;; *) printf '%s\n' "$1" ;; esac; }
# A sandbox can hide a path: it then reads as missing, but the error says "not permitted".
hidden() {   # ls fails either way, so read its message, not its status (pipefail is on)
  local err; [ ! -e "$1" ] && err=$(LC_ALL=C ls -d "$1" 2>&1 || true)
  case "${err:-}" in *"not permitted"*) return 0 ;; *) return 1 ;; esac
}
present() { [ -e "$1" ] || hidden "$1"; }
ENV_HIDDEN=0
hidden "$MACHINE_ENV" && ENV_HIDDEN=1
if [ -f "$MACHINE_ENV" ]; then   # KEY=value lines, read as data (never sourced)
  while IFS='=' read -r key val; do
    case "$key" in
      CLAUDE_MD) CLAUDE_MD="$(expand "$val")" ;;
      STAGING_MD) [ "$val" = none ] && STAGING_MD=none || STAGING_MD="$(expand "$val")" ;;
      SANDBOX) SANDBOX="$val" ;;
      SANDBOX_LAUNCHER) LAUNCHER="$val" ;;
      ''|'#'*) ;;
      *) echo "install.env: unknown key $key" >&2; exit 2 ;;
    esac
  done < "$MACHINE_ENV"
fi
while [ $# -gt 0 ]; do
  case "$1" in
    --check) CHECK=1 ;;
    --claude-md) CLAUDE_MD="$(expand "${2:?--claude-md needs a file}")"; shift ;;
    --staging-md) v="${2:?--staging-md needs a file or none}"; [ "$v" = none ] && STAGING_MD=none || STAGING_MD="$(expand "$v")"; shift ;;
    --sandbox) SANDBOX="${2:?--sandbox needs a name or none}"; shift ;;
    --launcher) LAUNCHER="${2:?--launcher needs a command}"; shift ;;
    -h|--help) sed -n '2,17p' "$0"; exit 0 ;;
    *) echo "unknown option: $1 (see --help)" >&2; exit 2 ;;
  esac
  shift
done

say() { printf '%s\n' "$*"; }
have() { command -v "$1" >/dev/null 2>&1; }

# --- the programs -----------------------------------------------------------
# Inside a sandbox bash may not find rex on PATH; Rex puts its folder in REX_BIN_DIR.
REX=rex
have rex || { [ -n "${REX_BIN_DIR:-}" ] && REX="$REX_BIN_DIR/rex"; }
if "$REX" version >/dev/null 2>&1; then
  say "rex: $("$REX" version | head -1)"
  say "rex skill (installed and updated by Rex itself; 'rex skill setup' installs it):"
  "$REX" skill status 2>&1 | sed 's/^/  /' || true
else
  say "rex: NOT INSTALLED (install Rex from https://www.superlogical.com/rex; then run 'rex skill setup')"
fi
have jq   && say "jq: present" || say "jq: MISSING (leads and rex-tell use it to read rex JSON; install it with your package manager)"

# --- links: this repo's skills and rex-tell, so git pull updates them -------
link() {   # what source dest
  local what="$1" src="$2" dest="$3"
  if [ -L "$dest" ] && [ "$(readlink "$dest")" = "$src" ]; then
    say "$what: linked ($dest)"
  elif [ -e "$dest" ] || [ -L "$dest" ]; then
    say "$what: EXISTS and is not this repo's link; move it aside and re-run ($dest)"
  elif [ $CHECK = 1 ]; then
    say "$what: not linked ($dest)"
  else
    mkdir -p "$(dirname "$dest")"; ln -s "$src" "$dest"; say "$what: linked now ($dest)"
  fi
}
for base in "$SKILLS" "$AGENTS_SKILLS"; do
  [ "$base" = "$AGENTS_SKILLS" ] && [ ! -d "$AGENTS_SKILLS" ] && continue
  for s in rex-team start_rex_lead; do link "skill $s" "$ROOT/skills/$s" "$base/$s"; done
done
link "rex-tell" "$ROOT/bin/rex-tell" "$BIN/rex-tell"

# --- the sandbox members run in (sandboxes/README.md) -------------------------
[ $ENV_HIDDEN = 0 ] || say "install.env: $MACHINE_ENV exists but this shell can't read it (a sandbox hides it), so its settings are not applied here; the lines below are worked out from what this shell can see"
# After the links, because the check looks for rex-tell and the skill through them.
# Not set: an Agent Safehouse folder means that adapter; else a `safe` on PATH is the launcher.
if [ -z "$SANDBOX" ]; then
  if present "$HOME/.config/agent-safehouse"; then SANDBOX=agent-safehouse
  elif [ -n "$LAUNCHER" ]; then SANDBOX=custom
  elif have safe; then grep -qs bwrap "$(command -v safe)" && SANDBOX=bubblewrap || SANDBOX=custom
  fi
fi
case "$SANDBOX" in
  none) LAUNCHER= ;;
  '') ;;
  *) [ -n "$LAUNCHER" ] || LAUNCHER=safe ;;
esac
read -ra LAUNCH <<<"$LAUNCHER" || true
MEMBER_COMMAND="${LAUNCHER:+$LAUNCHER }claude --dangerously-skip-permissions"
if [ -z "$STAGING_MD" ]; then
  STAGING_MD=none
  [ "$SANDBOX" = agent-safehouse ] && present "$HOME/.config/agent-safehouse" && STAGING_MD="$ROOT/mac/claude-md-staging.md"
fi

if [ "$SANDBOX" = none ]; then
  say "sandbox: none (members run with your user's full rights; sandboxes/none/README.md)"
  say "sandbox -> Rex: not needed (sandbox: none)"
elif [ -z "$SANDBOX" ]; then
  say "sandbox: NOT CONFIGURED (no SANDBOX in $MACHINE_ENV and no 'safe' on PATH). Members would run with your user's full rights. To choose that, add SANDBOX=none; for a sandbox, see $ROOT/sandboxes/README.md"
  say "sandbox -> Rex: not checked (no sandbox configured)"
elif ! have "${LAUNCH[0]}"; then
  say "sandbox: $SANDBOX, launcher '${LAUNCH[0]}' MISSING from PATH. Members start as '$MEMBER_COMMAND ...'. See $ROOT/sandboxes/$([ -d "$ROOT/sandboxes/$SANDBOX" ] && echo "$SANDBOX/")README.md"
  say "sandbox -> Rex: not checked (no launcher)"
else
  say "sandbox: $SANDBOX (launcher: $LAUNCHER, $(command -v "${LAUNCH[0]}"))"
  # Can a member started through the launcher see its pane, reach Rex and work in its folder?
  rc=0; report=$(bash "$ROOT/sandboxes/check.sh" "${LAUNCH[@]}" 2>&1) || rc=$?
  case $rc in
    0) say "sandbox -> Rex: ok (a member started through '$LAUNCHER' meets the sandbox contract)" ;;
    3) say "sandbox -> Rex: ${report}; run install.sh --check from an unsandboxed shell in a Rex pane" ;;
    *) say "sandbox -> Rex: NOT OK. A member started through '$LAUNCHER' fails the sandbox contract ($ROOT/sandboxes/README.md):"
       printf '%s\n' "$report" | grep -v '^ok ' | sed 's/^/  /'
       [ "$SANDBOX" = agent-safehouse ] && say "  For Agent Safehouse: bash $ROOT/mac/install-rex-grants.sh --check, then without --check (the machine owner's decision; see mac/README.md)" ;;
  esac
fi


# --- ~/.claude/CLAUDE.md: each section file replaces its own '## ' section ---
# {{member-command}} in a section becomes this machine's member command, launcher included.
sync_section() {   # section file
  local src="$1" mode; mode=$([ $CHECK = 1 ] && echo check || echo write)
  python3 - "$src" "$CLAUDE_MD" "$mode" "$MEMBER_COMMAND" <<'PY'
import sys, pathlib, re
src, dst, mode = pathlib.Path(sys.argv[1]), pathlib.Path(sys.argv[2]), sys.argv[3]
new = src.read_text().strip().replace("{{member-command}}", sys.argv[4]) + "\n"
heading = new.splitlines()[0]
old = dst.read_text() if dst.exists() else ""
m = re.search(r"(?m)^" + re.escape(heading) + r"\n(?:(?!## ).*\n?)*", old)
if m and m.group(0).strip() == new.strip():
    print(f"CLAUDE.md '{heading[3:]}': current"); sys.exit()
if mode == "check":
    print(f"CLAUDE.md '{heading[3:]}': {'DIFFERS from ' + src.name if m else 'missing'}"); sys.exit()
if m:
    out = old[:m.start()] + new + ("\n" if old[m.end():].strip() else "") + old[m.end():]
else:
    out = old + ("\n" if old.strip() else "") + new
dst.parent.mkdir(parents=True, exist_ok=True); dst.write_text(out)
print(f"CLAUDE.md '{heading[3:]}': {'replaced' if m else 'appended'}")
PY
}
[ "$CLAUDE_MD" = "$LIVE_MD" ] || say "CLAUDE.md: sections go to the source file $CLAUDE_MD"
sync_section "$ROOT/claude-md-section.md"
if [ "$STAGING_MD" = none ]; then
  say "CLAUDE.md staging section: skipped (none set for this machine)"
elif [ -f "$STAGING_MD" ]; then
  sync_section "$STAGING_MD"
else
  say "CLAUDE.md staging section: $STAGING_MD not found"; exit 2
fi
if [ "$CLAUDE_MD" != "$LIVE_MD" ] && ! cmp -s "$CLAUDE_MD" "$LIVE_MD"; then
  say "CLAUDE.md: $LIVE_MD differs from $CLAUDE_MD; copy it live the way this machine does"
fi

say "Next: open a Claude session in a Rex tab and run /start_rex_lead in a project."
