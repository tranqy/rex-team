---
name: start_rex_lead
description: Become the Rex lead this project defines in .rex/roster.toml.
disable-model-invocation: true
argument-hint: "[what the user wants to work on, optional]"
---

# Start the Rex lead role

1. **Find the roster.** Run exactly this; it prints the project root or nothing:

   ```bash
   d="$PWD"; while [ "$d" != "/" ]; do [ -f "$d/.rex/roster.toml" ] && echo "$d" && break; d="$(dirname "$d")"; done
   ```

   Work from the root it prints.
   - **Nothing printed:** the project has no Rex team yet. Invoke the `rex-team` skill now to create one (it migrates a `.herdr/` team if it finds one), asking the user only what that skill says to ask. When it finishes, continue at step 2 in this same session.
2. **Load the `rex` skill.**
3. **Read** `~/.claude/skills/rex-team/LEAD-PROTOCOL.md` and the brief `[lead].brief` names (normally `.rex/lead.md`).
4. **Do the protocol's On start steps in order,** taking the name in `[lead].name`.

The user's request for this session, if any: $ARGUMENTS
