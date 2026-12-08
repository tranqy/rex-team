---
name: rex-team
description: Set up a project's Rex agent team - the `.rex/` folder, a named lead, and a roster. Use when the user asks to set up or standardize a Rex team, lead, or roster in a folder.
argument-hint: "[lead title, default: lead]"
---

# Rex team setup

Gives the current project the machine's standard Rex team: one **lead** the user talks to, and a roster the lead staffs from. `/start_rex_lead` starts whichever lead the project defines. Every project uses the same shape, so any agent can find any project's lead and rules.

The lead's operating rules live in one place, [`LEAD-PROTOCOL.md`](LEAD-PROTOCOL.md), which every project's lead reads on start. This skill only creates the project files that point at it.

## The standard

| Thing | Rule | Example (`~/projects/shop-api`, title `ceo`) |
|---|---|---|
| Folder | `.rex/` at the project root | `.rex/roster.toml` |
| Slug | project folder name, lowercased, `[a-z0-9-]` | `shop-api` |
| Session label | the slug; the project's only session, holding the lead, its teams and its services | `shop-api` |
| Title | the lead's role word; `lead` unless the user picks another | `ceo` |
| Lead name: the label of its tab and its pane | `<slug>-<title>` | `shop-api-ceo` |
| Start command | `/start_rex_lead`, the same in every project | reads `[lead]` from `.rex/roster.toml` |
| Prefix | 2 to 4 letters, unique among `.rex/roster.toml` files on this machine | `sa` |
| Team tab label | `<prefix>-<team>` | `sa-core` |
| Member name: its pane label | `<prefix>-<team>-<role>` | `sa-core-dev` |
| Service tab, and its panes | `<prefix>-svc`; `<prefix>-svc-<service>` | `sa-svc`, `sa-svc-web` |

Keep names to 1 to 32 of `a-z 0-9 - _`. Rex accepts any label and does not keep labels unique, so the slug and prefix are what keep names from colliding. How labels, tabs and block IDs work at run time is in [`LEAD-PROTOCOL.md`](LEAD-PROTOCOL.md).

```
.rex/
  roster.toml          lead, prefix, agent kinds, defaults
  lead.md              the lead's project brief: mission, what is the user's to decide, outputs, project rules
  roles/<role>.md      one brief per member role
  teams/<team>.toml    purpose, outputs, cwd, members
  handoffs/lead.md     what the last lead left; handoffs/<team>/<date>.md per team
  state/active.json    which teams, members and services are open now
```

Rex reads nothing from a project folder (its config is `~/.config/rex/init.lua`), so `.rex/` is ours alone.

## Steps

1. **Read the project.** Read the README and any `CLAUDE.md` / `AGENTS.md`. Look for an existing team: `.rex/`, `.agents/team/roster.json`, `roster/`, `.claude/commands/*lead*`, `.claude/skills/{lead,ceo,cmo}*`, `.claude/agents/`. An existing `.rex/` means the project already has this team: stop and tell the user instead of overwriting it. Any of the others is a team of another shape: tell the user what you found, ask whether the new team replaces it, and if it does, carry its roles and briefs into your proposal in step 3 and leave its files for the user to remove. Done when you can say what the project is for and what team, if any, it already has.

2. **Fix the names.** Slug from the folder; title from the argument or `lead`; prefix by proposing one and checking it is free:

   ```bash
   PROJECTS=~/projects   # configuration: the folder this machine keeps its projects in
   grep -hs '^prefix' "$PROJECTS"/*/.rex/roster.toml "$PROJECTS"/*/*/.rex/roster.toml
   rex ls -q --short=false | while read -r s; do rex block ls -s "$s" --json | jq -r '.blocks[].label'; done | sort -u
   rex ls --json | jq -r '.sessions[].label'
   ```

   The listings only see what is running. Agents the machine messages by name are taken even while they are stopped; check the global instructions too:

   ```bash
   grep -ohE '(agent=|-b )[a-z0-9_-]+' ~/.claude/CLAUDE.md | sort -u
   ```

   Done when `<slug>-<title>` and the prefix collide with no roster file, no live pane or session label and no name the global instructions use.

3. **Propose the roster to the user** before writing: the lead's mission in two sentences, three to six roles, and the teams the project's real work calls for (derive them from the README and recent git history, not from a generic list). Each team names its output location. Done when the user has agreed or adjusted it.

4. **Write the files** from [`templates/`](templates/): `roster.toml`, `lead.md`, one `roles/<role>.md` per role, one `teams/<team>.toml` per team, an empty `handoffs/lead.md`, and `state/active.json`. Fill every `<placeholder>`; `grep -rn '<[a-z-]*>' .rex` returns nothing when done.

   `<sandbox>` and `<launcher>` in `roster.toml` are the machine's, from the `sandbox:` line of this (the installed skill is a link into the rex-team repo, wherever it was cloned):

   ```bash
   "$(cd -P ~/.claude/skills/rex-team/../.. && pwd)/install.sh" --check | grep '^sandbox'
   ```

   - `sandbox: <name> (launcher: <command>, …)`: use that name, and put the launcher's words at the front of each `command` as separate strings.
   - `sandbox: none`: write `sandbox = "none"` and delete the `"<launcher>"` element, so each `command` starts at the agent.
   - `NOT CONFIGURED` or `MISSING`: stop and show the user the line. Whether members run sandboxed is their decision.

5. **Note it in the README.** Add the section from `templates/readme-section.md` to the project README (create a README if there is none). If the project has a `CLAUDE.md` or `AGENTS.md`, add the two-line pointer from the same template so members started there find their brief.

6. **Decide what git sees.** Check `git remote -v` and `git log --format=%an | sort | uniq -c`.
   - The user's own repo: leave the files for them to commit.
   - A repo other people commit to: ask the user whether the team is shared. If it is personal, add `.rex/` to `.git/info/exclude` and tell them the README section is the only visible change (offer to leave it out too).

7. **Verify and hand over.** `python3 -c "import tomllib,sys,glob; [tomllib.load(open(f,'rb')) for f in ['.rex/roster.toml',*glob.glob('.rex/teams/*.toml')]]"` parses clean. Tell the user: the lead name, the prefix, and the teams.

Leave starting the lead to the user: they run `/start_rex_lead` in the pane they want as the lead tab.
