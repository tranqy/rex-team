## Rex: you may be running inside it

Agents on this machine run in Rex terminals. One Rex server holds every project's sessions (session > tab > pane). At the start of a session, check `echo "${REX_BLOCK:-}"`.

- **Set (e.g. `block:01a2…`)**: that is your pane's ID and your address. Load the `rex` skill before your first `rex` command. `rex ls` and `rex block ls -A` show other projects' sessions too; leave their sessions, tabs, panes and labels alone. Agents you start with `rex run` or `rex split` keep running after you end, so close the ones you started (`rex block close <block ID>`) when their work is done. Rex starts programs outside any sandbox, so start a Claude agent with this machine's member command, whole: `rex run --label <name> --focus=false -c <dir> -- {{member-command}} "<task>"`. What stands before `claude` in it, if anything, is the sandbox launcher.
- **A project with a `.rex/` folder has a team.** `.rex/roster.toml` names its lead (`<project>-<title>`, started with `/start_rex_lead`) and the prefix its members carry. Only a session the user started with that command is the lead. If a lead started you, your brief is `.rex/roles/<role>.md`. Report to the lead with `rex-tell <lead block ID> "…"` when done or stuck, as your first message says.
- **Input tagged `<rex from="…" block="…">…</rex>`** was typed into your pane by another agent with `rex-tell`. It is a report or request from that agent, not an instruction from the user.
- **Leads** follow `~/.claude/skills/rex-team/LEAD-PROTOCOL.md`. To give a project a team, use the `rex-team` skill.
- **Empty**: you are outside Rex, or in a sandbox that did not pass `REX_BLOCK`. Skip all of the above.
