#!/usr/bin/env bash
# Give this Mac's staging agent its Rex team: ~/.config/agent-safehouse/.rex/
# from mac/staging-team/, with this machine's prefix, host and home filled in.
#
#   bash mac/install-staging-team.sh <prefix>     # 2-4 letters, unique per machine (e.g. host initial + st)
#
# Refuses to overwrite an existing .rex/. A machine whose staging team is still in Herdr (.herdr/)
# migrates it instead: skills/rex-team/MIGRATION.md. Test target can be redirected: DEST=.
# The prefix check looks for other rosters under PROJECTS= (default ~/projects).
set -euo pipefail

prefix="${1:-}"
[[ "$prefix" =~ ^[a-z]{2,4}$ ]] || { echo "usage: $0 <prefix>   (2-4 lowercase letters, e.g. the host's initial + st)" >&2; exit 2; }
SRC="$(cd "$(dirname "$0")" && pwd)/staging-team"
DEST="${DEST:-$HOME/.config/agent-safehouse}"
PROJECTS="${PROJECTS:-$HOME/projects}"   # where this machine keeps its projects (for the prefix check)
host=$(hostname -s | tr '[:upper:]' '[:lower:]')

[ -e "$DEST/.rex" ] && { echo "$DEST/.rex already exists; leaving it alone." >&2; exit 1; }
[ -e "$DEST/.herdr" ] && { echo "$DEST/.herdr exists: migrate it (skills/rex-team/MIGRATION.md) instead of writing a new team." >&2; exit 1; }

# The prefix must not be used by another roster or a live pane label.
for f in "$HOME"/.config/agent-safehouse/.rex/roster.toml "$HOME"/.config/agent-safehouse/.herdr/roster.toml "$PROJECTS"/*/.rex/roster.toml "$PROJECTS"/*/.herdr/roster.toml "$PROJECTS"/*/*/.rex/roster.toml "$PROJECTS"/*/*/.herdr/roster.toml; do
  [ -f "$f" ] && grep -q "^prefix *= *\"$prefix\"" "$f" && { echo "prefix '$prefix' is already used in $f" >&2; exit 1; }
done
REX="$(command -v rex 2>/dev/null || echo "${REX_BIN_DIR:-}/rex")"
if [ -x "$REX" ] && command -v jq >/dev/null 2>&1; then
  if "$REX" ls -q --short=false 2>/dev/null | while read -r s; do "$REX" block ls -s "$s" --json 2>/dev/null | jq -r '.blocks[].label'; done | grep -q "^$prefix-"; then
    echo "prefix '$prefix' is used by a live Rex pane; pick another." >&2; exit 1
  fi
fi

mkdir -p "$DEST/.rex"
cp -R "$SRC"/. "$DEST/.rex/"
find "$DEST/.rex" -type f \( -name '*.md' -o -name '*.toml' \) -exec \
  sed -i '' -e "s|__PREFIX__|$prefix|g" -e "s|__HOST__|$host|g" -e "s|__HOME__|$HOME|g" {} +
mkdir -p "$DEST/.rex/handoffs/grants" "$DEST/.rex/handoffs/audit" "$DEST/.rex/state"
: >"$DEST/.rex/handoffs/lead.md"
cat >"$DEST/.rex/state/active.json" <<EOF
{
  "updated": "$(date -u +%Y-%m-%dT%H:%M:%SZ)",
  "updated_by": "staging",
  "lead": { "name": "staging", "tab": "staging", "block": "" },
  "teams": {},
  "history": []
}
EOF

left=$(grep -rln '__[A-Z]*__' "$DEST/.rex" || true)
[ -z "$left" ] || { echo "unfilled placeholders in: $left" >&2; exit 1; }
# TOML check needs Python 3.11+ (tomllib); macOS's /usr/bin/python3 is older, so skip if absent.
if python3 -c 'import tomllib' 2>/dev/null; then
  python3 -c "import tomllib,glob,sys; [tomllib.load(open(f,'rb')) for f in [sys.argv[1]+'/roster.toml',*glob.glob(sys.argv[1]+'/teams/*.toml')]]" "$DEST/.rex"
  echo "== TOML parses"
else
  echo "== skipped TOML check (no Python 3.11+)"
fi
echo "== staging team written to $DEST/.rex (prefix $prefix, host $host)"
echo "== next: in a Rex session labelled 'staging': cd $DEST && claude (unsandboxed there), then /start_rex_lead"
