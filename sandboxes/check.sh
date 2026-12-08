#!/usr/bin/env bash
# Test a sandbox launcher against the rex-team sandbox contract (sandboxes/README.md).
#   sandboxes/check.sh <launcher> [launcher flags...]     e.g. sandboxes/check.sh safe
#   sandboxes/check.sh                                    no launcher: tests the unsandboxed case
# Run it from a Rex pane, in a shell that is not itself sandboxed. It starts a shell through the
# launcher in a scratch git worktree under ~/.cache (a private /tmp would hide one made there)
# and prints one line per test. It changes nothing else and removes the scratch folder.
# Exit: 0 every test passed, 1 a test failed, 3 not checked (no Rex pane, or already sandboxed).
set -euo pipefail
case "${1:-}" in -h|--help) sed -n '2,8p' "$0"; exit 0 ;; esac
NAMES=(REX_BLOCK REX_SESSION REX_CLIENT REX_SERVER REX_RUNTIME_DIR REX_BIN_DIR REX_CONFIG REX_TERM)

[ -n "${REX_BLOCK:-}" ] || { echo "not checked: REX_BLOCK is empty (run this from a Rex pane)"; exit 3; }
if [ $# -gt 0 ]; then
  command -v "$1" >/dev/null 2>&1 || { echo "FAIL launcher (1): '$1' is not an executable on PATH"; exit 1; }
  # A launcher run from inside a sandbox tests the outer sandbox, or does not start at all.
  mkdir -p "$HOME/.local/bin" 2>/dev/null || true
  if ! ( : >>"$HOME/.local/bin/.rex-team-probe" ) 2>/dev/null; then
    echo "not checked: this shell is itself sandboxed (it cannot write ~/.local/bin)"; exit 3
  fi
  rm -f "$HOME/.local/bin/.rex-team-probe"
fi

cache="${XDG_CACHE_HOME:-$HOME/.cache}"; mkdir -p "$cache"
S=$(mktemp -d "$cache/rex-team-check.XXXXXX"); trap 'rm -rf "$S"' EXIT
git -c init.defaultBranch=main init -q "$S/main"
git -C "$S/main" -c user.name=check -c user.email=check@localhost commit -q --allow-empty -m base
git -C "$S/main" worktree add -q "$S/wt" -b check
skill="$HOME/.claude/skills/rex-team/LEAD-PROTOCOL.md"

# Runs inside the sandbox. Prints KEY=value lines; nothing here may abort early.
inner='
for n in "$@"; do eval "v=\${$n-}"; echo "env.$n=$v"; done
r=$(command -v rex 2>/dev/null) || r="${REX_BIN_DIR:-}/rex"
echo "rex=$("$r" whoami --json 2>/dev/null | tr -d " \n" | grep -o "\"block_id\":\"[^\"]*\"" | head -1)"
echo "rextell=$(command -v rex-tell 2>/dev/null)"
echo "jq=$(command -v jq 2>/dev/null)"
( : >probe ) 2>/dev/null && echo "write=yes"
git add probe 2>/dev/null && git -c user.name=check -c user.email=check@localhost commit -q -m probe 2>/dev/null && echo "commit=yes"
[ -r "__SKILL__" ] && echo "skill=yes"
exit 0
'
# The skill path goes into the script text: a launcher may drop variables it does not know.
inner=${inner//__SKILL__/$skill}
out=$(cd "$S/wt" && "$@" bash -c "$inner" check "${NAMES[@]}" 2>"$S/err") || {
  echo "FAIL launcher (1): '$*' did not run a command (exit $?)"; sed 's/^/  /' "$S/err" | head -5; exit 1; }
got() { printf '%s\n' "$out" | sed -n "s/^$1=//p" | head -1; }

fail=0
ok()  { echo "ok   $*"; }
bad() { echo "FAIL $*"; fail=1; }

missing=()
for n in "${NAMES[@]}"; do
  eval "want=\${$n-}"
  [ -z "$want" ] || [ "$(got "env.$n")" = "$want" ] || missing+=("$n")
done
[ ${#missing[@]} -eq 0 ] && ok "variables (2): every REX_* variable set here is set inside" \
                         || bad "variables (2): not passed through: ${missing[*]}"
[ "$(got rex)" = "\"block_id\":\"$REX_BLOCK\"" ] && ok "rex (3, 4): runs inside, reaches the server, and sees this pane" \
                         || bad "rex (3, 4): 'rex whoami' inside did not return this pane (rex not runnable, socket not reachable, or REX_BLOCK missing)"
[ -n "$(got rextell)" ] && ok "rex-tell (3): on PATH inside" || bad "rex-tell (3): not on PATH inside"
[ -n "$(got jq)" ]      && ok "jq (3): on PATH inside"       || bad "jq (3): not on PATH inside"
[ "$(got write)" = yes ]  && ok "work folder (5): writable"  || bad "work folder (5): the folder the launcher starts in is not writable"
[ "$(got commit)" = yes ] && ok "git (5): a commit in a linked worktree works" \
                          || bad "git (5): could not commit in a linked worktree (is the main checkout's .git writable inside?)"
if [ -r "$skill" ]; then
  [ "$(got skill)" = yes ] && ok "skills (6): ~/.claude/skills/rex-team readable inside" \
                           || bad "skills (6): ~/.claude/skills/rex-team is not readable inside (it links into the rex-team clone)"
else
  echo "skip skills (6): rex-team skill not installed yet (run install.sh)"
fi
exit $fail
