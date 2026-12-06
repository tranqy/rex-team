# Migrating a Herdr team to Rex

For a project whose team runs in Herdr: it has a `.herdr/` folder written for herdr-core (`hc`) and `herdr-app`. The goal is the standard in [`SKILL.md`](SKILL.md), in `.rex/`, with nothing the old lead knew lost.

A project on an older shape (`roster/`, `.agents/team/`, a lead command, or a `.herdr/` with `start_args`) needs the file moves in herdr-team's guide first (`~/.claude/skills/herdr-team/MIGRATION.md`, or `skills/herdr-team/MIGRATION.md` in the herdr-team repo). Follow its move tables, writing `.rex/` wherever it says `.herdr/` and the Rex commands below wherever it says `hc`, then finish with [Done when](#done-when) here.

Agents running in herdr-core cannot be moved into Rex. Each one ends with a handoff, and the new lead reopens what is still needed.

## What changes, and what does not

The folder layout, the naming standard (`<slug>-<title>`, `<prefix>-<team>`, `<prefix>-<team>-<role>`), the handoffs and the shutdown rules stay the same. These change:

| Herdr | Rex |
|---|---|
| `.herdr/` | `.rex/` |
| `/start_lead_role`, `/herdr-team` | `/start_rex_lead`, `/rex-team` |
| space | session, labelled with the slug |
| a member is a named `hc` terminal with `agent=` and `team=` labels | a member is a pane whose one label is its name; the team is its tab's label |
| names are unique and fixed at launch | labels are not unique and can be changed; the lead checks a name is free and records block IDs in `active.json` |
| members end when the lead ends | members keep running; the lead's sweep is the only cleanup |
| reports arrive as `<hc from="…">` input | reports arrive as `<rex from="…" block="…">` input typed by `rex-tell`, with no receipt |
| `hc wait --children any` | a status poll loop (see `LEAD-PROTOCOL.md`) |

## Before touching anything

1. **Stop the old team.** Ask the user to have the Herdr lead sweep, write `.herdr/handoffs/lead.md`, and stop. A Rex pane can still run `hc`, so with their go-ahead you can ask the old lead yourself (`hc send <its address> "…"`), wait until the file is written and its status is no longer `working`, and check with `hc ls`. Don't move the folder while it is still writing. Proceed when the handoff is fresh and no agent of this project is `working` in Herdr. If Herdr is already gone, the handoff on disk is all you have; say so.
2. **Check git.** `git status --short .herdr`. Uncommitted roster work stays as is through the move.
3. **Find every reference** to the old folder, the old commands and the lead's name, in and out of the repo:

   ```bash
   grep -rnI --exclude-dir=.git --exclude-dir=node_modules -e '\.herdr' -e 'start_lead_role' -e 'herdr-team' -e '\bhc \(run\|send\|ls\|get\|read\|kill\|rm\|label\|wait\)' -e 'herdr-app' -e 'HC_TERMINAL_ID' . | grep -v '/handoffs/'
   # scheduled jobs that message the lead. Configuration: list the places this machine keeps them
   # (here a Hermes agent's scripts and cron, personal scripts, and macOS launchd jobs).
   grep -rnI '<lead name>\|<project path>/.herdr' ~/.hermes/scripts ~/.hermes/cron 2>/dev/null
   grep -lI 'hc send\|agent=<lead name>' ~/.local/bin/* ~/Library/LaunchAgents/*.plist 2>/dev/null
   ```

   Old handoffs are history: leave their text alone.
4. **Check the sandbox reaches Rex.** `"$(cd -P ~/.claude/skills/rex-team/../.. && pwd)/install.sh" --check | grep 'sandbox -> Rex'` must say `ok` (the installed skill is a link into the rex-team repo, wherever it was cloned). If it says `NOT OK`, members of the new team won't see their pane or be able to report. Tell the user; the fix is a grant in the machine's sandbox (the README's "The sandbox launcher"; for Agent Safehouse on a Mac, `mac/install-rex-grants.sh`), which is their decision. The folder move can go ahead, but list it as the new lead's first job in `handoffs/lead.md`.

## The move

1. **Move the folder.** `git mv .herdr .rex` (plain `mv` if it is not tracked). If `.herdr/` is listed in `.git/info/exclude`, change that line to `.rex/`.
2. **`roster.toml`:**
   - In `[defaults]`, rename `space` to `session`. Keep the value if it is the slug.
   - Each `[agents.<kind>].command` keeps its argv; it still starts with `safe`. Drop `--no-daemon` from a Codex command only after a Codex member has started cleanly under Rex without it.
   - Fix the comments: copy the comment lines from [`templates/roster.toml`](templates/roster.toml).
3. **Every other file in `.rex/` except history** (`lead.md`, `roles/`, `teams/`, watch playbooks, helper scripts such as `bin/roster`): replace Herdr commands using the table below, and `.herdr/` paths with `.rex/`. In each `roles/<role>.md`, the reporting paragraph becomes the one in [`templates/role.md`](templates/role.md). Old handoffs, old member briefs (`briefs/`) and `history` entries are history; leave them alone.
4. **`state/active.json`:** every team in it is closed now. Set `"teams": {}`, add `"block": ""` to `lead`, and add a `history` entry: `"<date> moved to Rex; teams <names> closed with Herdr"`. Keep the `tab` and `task` notes for the teams worth reopening in `handoffs/lead.md`.
5. **README and `CLAUDE.md` / `AGENTS.md`:** replace the Herdr team section and pointer with the ones in [`templates/readme-section.md`](templates/readme-section.md).
6. **Everything else step 3 of "Before touching anything" found:** helper scripts, watcher playbooks and cron scripts that prompt the lead by name. A script that sent to the lead with `hc send` now needs the lead's session and pane label: `rex-tell -s <slug> <slug>-<title> "…"` from inside a Rex pane, or `rex send -s <slug> -b <slug>-<title> "…" && rex send-key -s <slug> -b <slug>-<title> enter` from outside one. Run each once to prove it works; if the target pane doesn't exist yet (the new lead hasn't started), make the script try Rex first and fall back to Herdr, and list the untested route in `handoffs/lead.md`. If one can't move now, stop and tell the user; don't leave two rosters.

| Herdr | Rex |
|---|---|
| `HC_TERMINAL_ID` is set | `REX_BLOCK` is set |
| `$HC_TERMINAL_ID` (`t7`) | `$REX_BLOCK` (a full block ID) |
| your space and tab from `hc get` labels and `herdr-app ls` | `rex whoami --json` (`.session_id`, `.window_id`) |
| `hc label "$HC_TERMINAL_ID" agent=<name> team=<name>` (lead) | `rex block rename "$REX_BLOCK" <name>` |
| `herdr-app do tab.rename --id <tab> --name <label>` | `rex window rename <window> <label>` |
| `hc run --bg --name <name> --cwd <dir> --label … --label herdr.space=<space> -- <command> "<task>"` (first member of a team) | `rex run --label <name> --focus=false -c <dir> --json -- <command> "<task>"`, then `rex window rename <window_id> <prefix>-<team>` |
| the same with `--label herdr.tab=<tab>` (further members) | `rex split -b <a live pane of the tab> --split=right --label <name> --focus=false -c <dir> --json -- <command> "<task>"` |
| `--outlive-parent` | nothing: every member outlives the lead |
| `hc run --bg --outlive-parent --keep` (a service: bridge, server) | a pane `<prefix>-svc-<service>` in the `<prefix>-svc` tab of the project's session, recorded under `services` in `active.json` (`LEAD-PROTOCOL.md`); never a separate session |
| `hc send <name> "…"` | `rex-tell <block ID or label> "…"` |
| `hc send --wait` | `rex-tell`, then the status poll loop in `LEAD-PROTOCOL.md` |
| `hc ls --label agent=<name> --json \| jq -r '.terminals[0].address'` | `rex block ls --json \| jq -r --arg n <name> '.blocks[] \| select(.label==$n) \| .block_id'` |
| `hc read <name> --lines N` | `rex capture -b <block> --trim --unwrap \| tail -n N` |
| `hc get <name>`: `status` | `rex block call -b <block> program_status \| jq -r '.records[0].state // "none"'` |
| `hc get <name>`: `foreground` | `rex block call -b <block> process \| jq '.foreground'` |
| `hc ls` | `rex block ls` (your session); `rex block ls -A` (every session, no `--json`) |
| `hc kill <name>; hc rm <name>` | `rex block close <block>` (a tab closes with its last pane) |
| `hc wait --children any` | the status poll loop in `LEAD-PROTOCOL.md` |
| `<hc from="t7 <name>">…</hc>` input | `<rex from="<name>" block="<block ID>">…</rex>` input |

## Done when

- `grep -rnI --exclude-dir=.git -e '\.herdr' -e 'start_lead_role' -e 'HC_TERMINAL_ID' -e 'herdr-app' .` shows only history (old handoffs, changelogs).
- `grep -rnE '\bhc (run|send|ls|get|read|kill|rm|label|wait)' .rex bin 2>/dev/null | grep -v -e handoffs/ -e briefs/` prints nothing.
- No `.herdr/` folder remains, and `.rex/roster.toml` has a `[lead]` with `name` and `brief` and a `[defaults].session`. The TOML parses (step 7 of `SKILL.md`).
- Any helper tool runs clean: e.g. `bin/roster status`.
- You have told the user which watcher or cron jobs outside the repo you changed, and which need them (a gateway restart, a cron re-create).
- You have listed for the user every file you deleted, and any Herdr agent of this project that is still running for them to close.

Return to step 6 of `SKILL.md`.
