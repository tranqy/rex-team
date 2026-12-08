#!/usr/bin/env bash
# Make `claude` run WITHOUT Safehouse in ~/.config/agent-safehouse (the staging agent,
# which must write the sandbox policy) and inside Safehouse everywhere else.
#
# Writes a marked claude() block into ~/.zshrc. If an older `claude() { safe claude ... }`
# one-liner or the keychain-unlock wrapper exists, they are replaced; otherwise the block is
# appended. Needs `safe` (run install-rex-grants.sh first).
#
# Run OUTSIDE Safehouse:  bash mac/configure-claude-wrapper.sh
# Idempotent; backs up ~/.zshrc. Test paths can be redirected: RC=, ROSTER=.
set -euo pipefail

RC="${RC:-$HOME/.zshrc}"
ROSTER="${ROSTER:-$HOME/.config/agent-safehouse/ROSTER.md}"
touch "$RC"
bak="$RC.bak.$(date +%Y%m%d%H%M%S)"
cp "$RC" "$bak"

/usr/bin/python3 - "$RC" <<'PY'
import sys, re
p = sys.argv[1]
s = open(p).read()

BEGIN = "# >>> claude wrapper (configure-claude-wrapper.sh) >>>"
END = "# <<< claude wrapper <<<"
NEW = BEGIN + r'''
# Unlock the login keychain once per SSH session (claude keeps its login there).
_claude_unlock_keychain() {
    if [ -n "$SSH_CONNECTION" ] && [ -z "$KEYCHAIN_UNLOCKED" ]; then
        security unlock-keychain ~/Library/Keychains/login.keychain-db
        export KEYCHAIN_UNLOCKED=true
    fi
}
# claude: unsandboxed in ~/.config/agent-safehouse (staging), Safehouse everywhere else.
claude() {
    _claude_unlock_keychain
    if [[ $PWD == $HOME/.config/agent-safehouse || $PWD == $HOME/.config/agent-safehouse/* ]]; then
        command claude "$@"
    else
        safe claude --dangerously-skip-permissions "$@"
    fi
}
''' + END

if BEGIN in s:
    s = re.sub(re.escape(BEGIN) + r".*?" + re.escape(END), lambda m: NEW, s, flags=re.S)
    print("refreshed existing claude wrapper block")
else:
    old_kc = re.compile(
        r"# Wrapper function to unlock keychain before running claude\n"
        r"claude\(\) \{\n.*?command claude \"\$@\" *\n\}\n", re.S)
    s, n1 = old_kc.subn("", s)
    old_line = re.compile(r'^claude\(\)\s*\{\s*safe claude[^\n]*\}\s*$', re.M)
    s, n2 = old_line.subn(lambda m: NEW, s, count=1)
    if n2 == 0:
        if re.search(r'^\s*(alias claude=|claude\s*\(\))', s, re.M):
            sys.exit("~/.zshrc defines claude some other way (alias or function). Remove it, then re-run. Nothing changed.")
        s = s.rstrip("\n") + "\n\n" + NEW + "\n"
    print(f"removed old keychain wrapper: {bool(n1)}; replaced sandboxed one-liner: {bool(n2)}; appended: {n2 == 0}")
open(p, "w").write(s)
PY

zsh -n "$RC" || { cp "$bak" "$RC"; echo "!! syntax error, restored $bak" >&2; exit 1; }

echo "== backup: $bak"
echo "== check: run the installed claude() with stub safe/claude commands"
stub=$(mktemp -d); printf '#!/bin/sh\necho "UNSANDBOXED claude $*"\n' >"$stub/claude"; chmod +x "$stub/claude"
block=$(sed -n '/>>> claude wrapper/,/<<< claude wrapper/p' "$RC")
fail=0
for d in "$HOME/.config/agent-safehouse" "$HOME/.config/agent-safehouse/sub" "$HOME"; do
  got=$(PATH="$stub:$PATH" SSH_CONNECTION= zsh -fc "$block
safe() { echo \"SAFEHOUSE \$*\"; }
PWD='$d'; claude --x")
  printf '   %-45s -> %s\n' "$d" "$got"
  case "$d:$got" in
    "$HOME:SAFEHOUSE"*|*agent-safehouse*:UNSANDBOXED*) ;;
    *) fail=1 ;;
  esac
done
rm -rf "$stub"
[ "$fail" = 0 ] || { cp "$bak" "$RC"; echo "!! wrapper check failed, restored $bak" >&2; exit 1; }

if [ -d "$(dirname "$ROSTER")" ]; then
  {
    printf '\n### %s: claude launcher split (configure-claude-wrapper.sh)\n' "$(date '+%Y-%m-%d %H:%M')"
    printf -- '- `claude` in `%s` runs without Safehouse in `~/.config/agent-safehouse` and below (the staging agent), and as `safe claude --dangerously-skip-permissions` elsewhere.\n' "$RC"
    printf -- '- Backup: `%s`\n' "$bak"
  } >>"$ROSTER"
fi

echo "== done. In every open shell run: exec zsh   (an old shell keeps the old claude() and env)"
