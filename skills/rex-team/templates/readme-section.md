<!-- README.md section -->

## Agent team (Rex)

This project is run by a Rex lead named **`<slug>-<title>`**. Start it by opening a Claude session in a Rex tab at the project root and typing `/start_rex_lead`. The user talks to the lead; the lead opens one tab per team (`<prefix>-<team>`), one pane per member (labelled `<prefix>-<team>-<role>`), and closes them when their work is done.

| Team | Purpose | Members |
|---|---|---|
| `<team>` | <purpose> | <roles> |

The roster, role briefs, handoffs, and current state are in `.rex/`. The rules every lead follows are in `~/.claude/skills/rex-team/LEAD-PROTOCOL.md`.

<!-- CLAUDE.md / AGENTS.md pointer -->

## Agent team

The lead here is `<slug>-<title>` (started with `/start_rex_lead`); see `.rex/roster.toml`. If a lead started you as a member, your brief is `.rex/roles/<role>.md`, your team is `.rex/teams/<team>.toml`, and you report with `rex-tell` to the lead.
