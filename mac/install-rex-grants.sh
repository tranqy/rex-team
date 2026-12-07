#!/usr/bin/env bash
# Let agents inside Agent Safehouse use Rex: pass the REX_* variables through the sandbox and
# grant read+exec on `rex`/`rex-tell` and connect to Rex's server socket.
#
# Run OUTSIDE Safehouse, in a plain shell in a Rex pane (so REX_BLOCK and REX_SERVER are set):
#   bash mac/install-rex-grants.sh            install, verify, log
#   bash mac/install-rex-grants.sh --check    report only, change nothing
#
# Idempotent. It replaces its own marked block in local-overrides.sb, adds missing names to the
# SAFEHOUSE_ENV_PASS line of `safe` in place (it never rewrites the launcher, so flags added to it
# by hand survive), adds one marked line to ~/.zshenv, and adds the names in place to any line in
# ~/.zshrc that sets SAFEHOUSE_ENV_PASS to a fixed list (zshrc runs after zshenv, so such a line
# would drop them). It backs everything up, verifies in a new sandbox (and through the safe()
# function too, when ~/.zshrc defines one: in an interactive zsh that function, not the launcher,
# is what `safe` and a `claude()` wrapper run), restores the backups if verification fails, and
# logs to ROSTER.md.
#
# What it opens: an agent that can connect to Rex's socket can start programs OUTSIDE the
# sandbox (`rex run`). Members need that to report to their lead; it is the same gap herdr-core
# has. It is the machine owner's decision; record it in ROSTER.md (this script does).
#
# Overrides, to try it on scratch copies first (see mac/README.md):
#   SB=  policy file      (default ~/.config/agent-safehouse/local-overrides.sb)
#   SAFE= launcher        (default ~/.local/bin/safe)
#   ZENV= shell env file  (default ~/.zshenv)
#   ZRC= interactive rc   (default ~/.zshrc; the safe() check runs only for the default)
#   ROSTER= grant log     (default ~/.config/agent-safehouse/ROSTER.md)
#   REQUESTER= who asked, for the log
# Optional:
#   SAFE_COPY= a file kept as a copy of the launcher (e.g. a setup folder's tools/safe); after a
#              successful install it is overwritten with the edited launcher, so a reinstall from
#              it doesn't drop the names again
set -euo pipefail

SB="${SB:-$HOME/.config/agent-safehouse/local-overrides.sb}"
SAFE="${SAFE:-$HOME/.local/bin/safe}"
ZENV="${ZENV:-$HOME/.zshenv}"
ZRC="${ZRC:-$HOME/.zshrc}"
SAFE_COPY="${SAFE_COPY:-}"
ROSTER="${ROSTER:-$HOME/.config/agent-safehouse/ROSTER.md}"
REQUESTER="${REQUESTER:-rex-team mac/install-rex-grants.sh, run by the machine owner}"
BEGIN=";; >>> rex grants (install-rex-grants.sh) >>>"
END=";; <<< rex grants <<<"
ZMARK="# Rex passthrough for Agent Safehouse (install-rex-grants.sh)"
NAMES=(REX_BLOCK REX_SESSION REX_CLIENT REX_SERVER REX_RUNTIME_DIR REX_BIN_DIR REX_CONFIG REX_TERM)
CHECK=0
case "${1:-}" in
  --check) CHECK=1 ;;
  "") ;;
  -h|--help) sed -n '2,33p' "$0"; exit 0 ;;
  *) echo "unknown option: $1 (see --help)" >&2; exit 2 ;;
esac

say() { printf '%s\n' "$*"; }
die() { printf '!! %s\n' "$*" >&2; exit 1; }
PASS=$(IFS=,; echo "${NAMES[*]}")

# --- preconditions ----------------------------------------------------------
[ -n "${REX_BLOCK:-}" ] || die "REX_BLOCK is empty: run this from a plain shell in a Rex pane."
[ -n "${REX_SERVER:-}" ] || die "REX_SERVER is empty: run this from a plain shell in a Rex pane."
REX="$(command -v rex 2>/dev/null || true)"
[ -n "$REX" ] || REX="${REX_BIN_DIR:-}/rex"
[ -x "$REX" ] || die "can't find rex (not on PATH, not in REX_BIN_DIR)."
SAFEHOUSE_BIN="$(command -v safehouse 2>/dev/null || echo /opt/homebrew/bin/safehouse)"
if [ ! -f "$SAFE" ] || [ ! -f "$SB" ]; then
  [ -x "$SAFEHOUSE_BIN" ] || die "Agent Safehouse is not installed (brew install eugene1g/safehouse/agent-safehouse)."
  [ $CHECK = 0 ] || die "no launcher at $SAFE or no policy at $SB; run without --check to create them."
  if [ ! -f "$SB" ]; then
    mkdir -p "$(dirname "$SB")"
    printf ';; Machine-specific grants for Agent Safehouse, appended to every policy by %s.\n;; Only the staging agent edits this file. Log every change in ROSTER.md.\n' "$SAFE" >"$SB"
    say "== created $SB"
  fi
  if [ ! -f "$SAFE" ]; then
    # An executable, not a shell function: Rex runs `safe claude ...` directly, not through a shell.
    mkdir -p "$(dirname "$SAFE")"
    printf '#!/usr/bin/env bash\n# Run a command in Agent Safehouse with this machine'"'"'s grants (written by rex-team mac/install-rex-grants.sh).\nexec %s --append-profile="%s" "$@"\n' "$SAFEHOUSE_BIN" "$SB" >"$SAFE"
    chmod 755 "$SAFE"
    say "== created $SAFE"
  fi
fi
if [ $CHECK = 0 ]; then
  # Safehouse makes the policy read-only inside the sandbox; appending nothing proves we're outside.
  ( : >>"$SB" ) 2>/dev/null || die "can't write $SB: you seem to be inside Safehouse. Run this from a plain shell."
fi

# --- this machine's paths ---------------------------------------------------
case "$REX_SERVER" in
  unix://*) SOCK=$(/usr/bin/python3 -c 'import sys,urllib.parse; print(urllib.parse.unquote(sys.argv[1][len("unix://"):]))' "$REX_SERVER") ;;
  *) die "REX_SERVER is not a unix socket ($REX_SERVER); this script only knows the local socket." ;;
esac
[ -S "$SOCK" ] || die "Rex socket not found at $SOCK"

bins=(); dirs=()
add_bin() {   # a command and, if it is a link, its real file and that file's folder
  local p="$1" t
  [ -e "$p" ] || return 0
  bins+=("$p")
  t=$(readlink -f "$p")
  if [ "$t" != "$p" ]; then bins+=("$t"); fi
  dirs+=("$(dirname "$t")")
}
add_bin "$HOME/.local/bin/rex"
[ "$REX" = "$HOME/.local/bin/rex" ] || add_bin "$REX"
add_bin "$HOME/.local/bin/rex-tell"
uniq_lines() { printf '%s\n' "$@" | awk 'NF && !seen[$0]++'; }

block=$(
  say "$BEGIN"
  say ";; Rex: sandboxed agents read their pane (REX_BLOCK), run rex and rex-tell, and talk to the Rex server."
  say ";; Connecting to the socket lets an agent start programs outside the sandbox (rex run); accepted, like herdr-core."
  say ";; Generated $(date '+%Y-%m-%d %H:%M') by rex-team mac/install-rex-grants.sh."
  # Never emit an allow with no filter: that would allow the operation everywhere.
  say "(allow file-read* process-exec"
  uniq_lines "${bins[@]}" | while read -r p; do printf '    (literal "%s")\n' "$p"; done
  say ")"
  say "(allow file-read*"
  uniq_lines "${dirs[@]}" | while read -r d; do printf '    (subpath "%s")\n' "$d"; done
  say ")"
  say "(allow file-read-metadata (literal \"$HOME/.local\") (literal \"$HOME/.local/bin\"))"
  say "(allow network-outbound (literal \"$SOCK\"))"
  say "$END"
)

# --- report -----------------------------------------------------------------
has_block() { grep -qxF "$BEGIN" "$SB"; }
safe_missing() {   # names not yet on the launcher's SAFEHOUSE_ENV_PASS line
  local line; line=$(grep -m1 'SAFEHOUSE_ENV_PASS=' "$SAFE" || true)
  for n in "${NAMES[@]}"; do case "$line" in *"$n"*) ;; *) printf '%s ' "$n" ;; esac; done
}
zrc_lists() {   # "<line>: <missing names|ok>" for each ZRC line that sets SAFEHOUSE_ENV_PASS to a fixed list
  [ -f "$ZRC" ] || return 0
  /usr/bin/python3 - "$ZRC" "${NAMES[@]}" <<'PY'
import re,sys
path,names=sys.argv[1],sys.argv[2:]
for i,l in enumerate(open(path).read().split('\n'),1):
    m=re.match(r'''^\s*(?:export\s+)?SAFEHOUSE_ENV_PASS=(["']?)([^"'$\s]*)\1\s*(?:#.*)?$''',l)
    if m:
        miss=[n for n in names if n not in m.group(2).split(',')]
        print(f"{i}: {' '.join(miss) if miss else 'ok'}")
PY
}
zrc_needs_names() { zrc_lists | grep -qv ': ok$'; }
zrc_safe_fn() { [ -f "$ZRC" ] && grep -qE '^[[:space:]]*(function[[:space:]]+)?safe[[:space:]]*\(\)' "$ZRC"; }
verify_zsh() {   # through a fresh interactive zsh, which is what `safe ...` or a claude() wrapper typed in a pane runs
  local out
  out=$(env -u SAFEHOUSE_ENV_PASS zsh -ic 'safe bash -c "echo REX_BLOCK=\$REX_BLOCK"' </dev/null 2>/dev/null | grep '^REX_BLOCK=' | tail -1) || true
  say "   interactive zsh safe(): ${out:-no output}"
  [ "$out" = "REX_BLOCK=$REX_BLOCK" ] || { say "   -> safe() in an interactive zsh does not pass REX_BLOCK (see SAFEHOUSE_ENV_PASS and safe() in $ZRC)"; return 1; }
}
verify_all() {
  local ok=0
  verify || ok=1
  if [ "$ZRC" = "$HOME/.zshrc" ] && zrc_safe_fn; then verify_zsh || ok=1; fi
  return $ok
}
verify() {   # prints the sandbox's view; returns 0 when the sandbox sees this pane and reaches Rex
  local out
  out=$("$SAFE" bash -c 'echo "REX_BLOCK=$REX_BLOCK"; r=$(command -v rex) || r="$REX_BIN_DIR/rex"; echo "rex=$r"; "$r" whoami --json' 2>&1) || true
  printf '%s\n' "$out" | sed 's/^/   /' | head -8
  printf '%s\n' "$out" | grep -qxF "REX_BLOCK=$REX_BLOCK" || { say "   -> REX_BLOCK is not passed through"; return 1; }
  printf '%s\n' "$out" | grep -q "\"block_id\": *\"$REX_BLOCK\"" || { say "   -> rex whoami did not answer from inside the sandbox"; return 1; }
}

say "== Rex: $REX"
say "== socket: $SOCK"
m=$(safe_missing); if [ -n "$m" ]; then say "== $SAFE passes REX_*: MISSING $m"; else say "== $SAFE passes REX_*: yes"; fi
grep -qF "$ZMARK" "$ZENV" 2>/dev/null && say "== $ZENV: has the Rex line" || say "== $ZENV: no Rex line"
has_block && say "== $SB: has the rex block" || say "== $SB: no rex block"
zl=$(zrc_lists)
if [ -n "$zl" ]; then
  say "== $ZRC sets SAFEHOUSE_ENV_PASS to a fixed list (line: REX_* names it lacks):"; printf '%s\n' "$zl" | sed 's/^/   /'
else
  say "== $ZRC: sets no fixed SAFEHOUSE_ENV_PASS list"
fi
zrc_safe_fn && say "== $ZRC defines safe(): in an interactive zsh it runs instead of $SAFE, so it is verified too"
if [ $CHECK = 1 ]; then
  say "== the block this machine needs:"; say "$block"
  say "== verify (current state): safe bash -c 'echo \$REX_BLOCK; rex whoami --json'"
  if verify_all; then say "== OK: sandboxed agents can use Rex."; else say "== NOT OK: run without --check to install."; exit 1; fi
  exit 0
fi

# --- install ----------------------------------------------------------------
ts=$(date +%Y%m%d%H%M%S)
sb_bak="$SB.bak.$ts"; safe_bak="$SAFE.bak.$ts"
cp "$SB" "$sb_bak"; cp -p "$SAFE" "$safe_bak"
zrc_bak=""
if zrc_needs_names; then zrc_bak="$ZRC.bak.$ts"; cp -p "$ZRC" "$zrc_bak"; fi
restore() { cp "$sb_bak" "$SB"; cp -p "$safe_bak" "$SAFE"; [ -z "$zrc_bak" ] || cp -p "$zrc_bak" "$ZRC"; }

# 1. launcher: add missing names to its SAFEHOUSE_ENV_PASS export, in place.
if grep -q '^export SAFEHOUSE_ENV_PASS=' "$SAFE"; then
  /usr/bin/python3 - "$SAFE" "${NAMES[@]}" <<'PY'
import re,sys
path,names=sys.argv[1],sys.argv[2:]
lines=open(path).read().split('\n')
for i,l in enumerate(lines):
    if l.startswith('export SAFEHOUSE_ENV_PASS='):
        m=re.match(r'^(export SAFEHOUSE_ENV_PASS=")(.*)(")\s*$',l)
        if not m: sys.exit("can't parse the SAFEHOUSE_ENV_PASS line in "+path)
        miss=[n for n in names if n not in m.group(2)]
        if miss: lines[i]=m.group(1)+m.group(2)+','+','.join(miss)+m.group(3)
        break
open(path,'w').write('\n'.join(lines))
PY
else
  # no passthrough line yet: put one just before the line that execs safehouse
  /usr/bin/python3 - "$SAFE" "$PASS" <<'PY'
import sys
path,pas=sys.argv[1],sys.argv[2]
lines=open(path).read().split('\n')
i=next((i for i,l in enumerate(lines) if l.lstrip().startswith('exec ') and 'safehouse' in l),None)
if i is None: sys.exit("no 'exec ... safehouse' line in "+path+"; add the passthrough by hand")
lines.insert(i,'export SAFEHOUSE_ENV_PASS="${SAFEHOUSE_ENV_PASS:+$SAFEHOUSE_ENV_PASS,}'+pas+'"')
open(path,'w').write('\n'.join(lines))
PY
fi
say "== $SAFE now: $(grep -m1 'SAFEHOUSE_ENV_PASS=' "$SAFE")"

# 2. plain `safehouse` launches from a shell get the same names.
if ! grep -qF "$ZMARK" "$ZENV" 2>/dev/null; then
  printf '\n%s\nexport SAFEHOUSE_ENV_PASS="${SAFEHOUSE_ENV_PASS:+$SAFEHOUSE_ENV_PASS,}%s"\n' "$ZMARK" "$PASS" >>"$ZENV"
  say "== added the Rex line to $ZENV"
fi

# 2b. ~/.zshrc runs after ~/.zshenv, so a line there that sets a fixed list drops the names
#     again: add them to that list in place.
if [ -n "$zrc_bak" ]; then
  /usr/bin/python3 - "$ZRC" "${NAMES[@]}" <<'PY'
import re,sys
path,names=sys.argv[1],sys.argv[2:]
lines=open(path).read().split('\n')
for i,l in enumerate(lines):
    m=re.match(r'''^(\s*(?:export\s+)?SAFEHOUSE_ENV_PASS=)(["']?)([^"'$\s]*)(\2)(\s*(?:#.*)?)$''',l)
    if m:
        have=[n for n in m.group(3).split(',') if n]
        miss=[n for n in names if n not in have]
        if miss: lines[i]=m.group(1)+m.group(2)+','.join(have+miss)+m.group(4)+m.group(5)
open(path,'w').write('\n'.join(lines))
PY
  zsh -n "$ZRC" || { restore; die "$ZRC no longer parses; restored the backups."; }
  say "== $ZRC: REX_* names added in place (backup $zrc_bak):"; zrc_lists | sed 's/^/   /'
fi

# 3. policy: replace our block.
awk -v b="$BEGIN" -v e="$END" '$0==b{skip=1} !skip{print} $0==e{skip=0}' "$sb_bak" >"$SB"
printf '\n%s\n' "$block" >>"$SB"
say "== installed block (backups: $sb_bak, $safe_bak):"; say "$block"

# 4. verify in a new sandbox.
say "== verify: safe bash -c 'echo \$REX_BLOCK; rex whoami --json'"
if ! verify_all; then
  restore
  die "verification failed; restored $SB, $SAFE and $ZRC from the backups (the $ZENV line, if added, is kept)."
fi
if [ -n "$SAFE_COPY" ]; then
  cp -p "$SAFE_COPY" "$SAFE_COPY.bak.$ts" 2>/dev/null || true
  cp -p "$SAFE" "$SAFE_COPY"; say "== copied the launcher to $SAFE_COPY"
fi

# 5. log.
[ -f "$ROSTER" ] || printf '# Agent Safehouse roster\n\nGrant log for local-overrides.sb. Newest last.\n' >"$ROSTER"
{
  printf '\n### %s: Rex access for sandboxed agents, INSTALLED and verified\n' "$(date '+%Y-%m-%d %H:%M')"
  printf -- '- Requested by: %s\n' "$REQUESTER"
  printf -- '- Launcher: `%s` SAFEHOUSE_ENV_PASS += %s (edited in place); same export added to `%s`\n' "$SAFE" "$PASS" "$ZENV"
  [ -z "$zrc_bak" ] || printf -- '- `%s`: the names added in place to its SAFEHOUSE_ENV_PASS list (backup `%s`)\n' "$ZRC" "$zrc_bak"
  [ -z "$SAFE_COPY" ] || printf -- '- Launcher copied to `%s`\n' "$SAFE_COPY"
  printf -- '- Opens: connect to the Rex socket, so a sandboxed agent can start programs outside the sandbox with `rex run` (accepted, like herdr-core).\n'
  printf -- '- Verified: `safe bash -c` sees REX_BLOCK and `rex whoami` answers with this pane%s.\n' "$(zrc_safe_fn && [ "$ZRC" = "$HOME/.zshrc" ] && echo '; so does safe() in a fresh interactive zsh')"
  printf -- '- Backups: `%s`, `%s`\n- Block:\n```scheme\n%s\n```\n' "$sb_bak" "$safe_bak" "$block"
} >>"$ROSTER"
say "== logged in $ROSTER. Only NEW sandbox sessions get this: restart running agents (and 'exec zsh' in open shells)."
