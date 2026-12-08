## Sandbox permissions in Rex: reaching the `staging` agent

The `staging` agent owns `~/.config/agent-safehouse` and its grants. **Don't edit those files yourself.** In Rex it runs in the session labelled `staging`.

When you hit a sandbox denial (`Operation not permitted`, `deny(1)`, missing binary or path, blocked socket/port), or need a new tool or credential path allowed, write the request out: the exact path, binary, socket, port or variable; the access (read, write, exec, network); why; and the failing command with its error.

- **Inside Rex, and `staging` has a pane labelled `staging`** (`rex block ls -s staging --json | jq -r '.blocks[] | select(.label=="staging") | .block_id'` prints one ID): send it there. Its reply arrives in your pane as `<rex from="staging" …>` input:
  `rex-tell -s staging staging "Permission request from <your pane label>: <the request>. Reply with rex-tell $REX_BLOCK."`
  Keep working on something else while you wait for the reply.
- **Otherwise** (not in Rex, no `staging` session, or no pane with that label): ask the user to pass the request to the staging agent.

Grants take effect only in **new** safehouse sessions, because the policy is built at launch. After `staging` confirms a grant, ask the user to restart your session, or continue without the grant. `staging` keeps its roster and a log of every grant in `~/.config/agent-safehouse/ROSTER.md`.

If `REX_BLOCK` is empty inside a Rex pane, or `rex` can't be found, your sandbox lacks the Rex grant or predates it: ask the user to restart your session, and ask staging (through the user) for the grant if a restart doesn't help. Scripts that may run in an older sandbox call `rex` as `"$REX_BIN_DIR/rex"` when `command -v rex` fails.
