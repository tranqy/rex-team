# Mac setup: Safehouse, `safe`, Rex access, and an unsandboxed `staging` agent

> **One machine owner's setup, kept as a worked example.** The team standard needs only what the top-level README's "The sandbox launcher" asks for. This folder is how the author meets that on macOS with Agent Safehouse, plus a `staging` agent that owns the sandbox policy. The scripts edit `~/.zshrc`, `~/.zshenv`, `~/.local/bin/safe` and the Safehouse policy: read them before you run them, and try them on scratch copies first (last section). Skip the folder if you use another sandbox.

In this setup every agent on the Mac runs inside [Agent Safehouse](https://github.com/eugene1g/agent-safehouse) (a `sandbox-exec` policy), except one: the **`staging`** agent, which owns the machine's sandbox policy (`~/.config/agent-safehouse/local-overrides.sb`) and answers every other agent's permission requests. It runs outside the sandbox, because Safehouse makes the policy files it loads read-only to the agents inside it.

A Rex team needs one thing from the sandbox: a member started as `safe claude ...` must see its own pane (`REX_BLOCK`) and reach the Rex server, or it can't learn where it is or `rex-tell` its lead. Safehouse passes neither through by default. `install-rex-grants.sh` adds both.

| Script | What it does |
|---|---|
| `install-rex-grants.sh [--check]` | Adds the `REX_*` names to `SAFEHOUSE_ENV_PASS` in `~/.local/bin/safe` (edited in place, so hand-added flags survive) and `~/.zshenv`; grants read+exec on `rex`/`rex-tell` and their real files, and connect to Rex's server socket; verifies in a new sandbox (restores the backups on failure); logs to `ROSTER.md`. Writes `safe` and an empty policy first if the Mac has neither. `--check` reports and verifies, changing nothing. |
| `configure-claude-wrapper.sh` | Puts a `claude()` function in `~/.zshrc`: no sandbox in `~/.config/agent-safehouse` and below (staging), `safe claude --dangerously-skip-permissions` everywhere else. |
| `install-staging-team.sh <prefix>` | Writes the staging agent's Rex team (`.rex/` from `staging-team/`) with this machine's prefix, host and home. Refuses if `.rex/` or `.herdr/` exists. |

All three are safe to re-run, back up what they change, and take env overrides (`SB=`, `SAFE=`, `ZENV=`, `ROSTER=`, `RC=`, `DEST=`) so they can be tried on scratch copies first. See [Trying a change on scratch copies](#trying-a-change-on-scratch-copies).

## Steps

Run these in a **plain shell in a Rex pane**, not inside `safe` or `safehouse`: step 3 needs `REX_BLOCK` and `REX_SERVER`, which only a Rex pane sets.

1. **Install the tools.** Rex (then `rex skill setup`), and:

   ```sh
   brew install jq eugene1g/safehouse/agent-safehouse
   RT=~/projects/rex-team            # configuration: where you keep the clone; set it in every shell that runs the commands below
   git clone https://github.com/tranqy/rex-team.git "$RT"
   ```

2. **Pick the machine's prefix.** 2 to 4 letters, different on every machine, e.g. the host's initial plus `st`.

3. **Grant Rex, and write `safe` if it is missing.** This lets every sandboxed agent start programs outside the sandbox through Rex (see below), so it is the machine owner's decision:

   ```sh
   bash "$RT"/mac/install-rex-grants.sh --check   # what it would do
   bash "$RT"/mac/install-rex-grants.sh
   ```

   It must end with the verify step printing this pane's `REX_BLOCK` and `rex whoami` JSON from inside the sandbox. Read the printed block: it holds this machine's real paths.

4. **Split the `claude` launcher** (skip if `~/.zshrc` already has the marked `claude wrapper` block):

   ```sh
   bash "$RT"/mac/configure-claude-wrapper.sh
   ```

5. **Reload every open shell:** `exec zsh`. A shell opened before steps 3 and 4 has the old `claude()` and the old `SAFEHOUSE_ENV_PASS`, and agents started from it don't get `REX_BLOCK`. Running agents keep their old sandbox until restarted.

6. **Give staging its team and install the standard.** If `~/.config/agent-safehouse/.herdr/` exists, don't run the first command: migrate it (`skills/rex-team/MIGRATION.md`, done by `/start_rex_lead`).

   ```sh
   bash "$RT"/mac/install-staging-team.sh <prefix>
   "$RT"/install.sh       # skills, rex-tell, CLAUDE.md sections; its check now covers step 3
   ```

7. **Keep staging in prompting mode:**

   ```sh
   mkdir -p ~/.config/agent-safehouse/.claude
   [ -f ~/.config/agent-safehouse/.claude/settings.json ] || printf '{\n  "permissions": {\n    "defaultMode": "default"\n  }\n}\n' > ~/.config/agent-safehouse/.claude/settings.json
   ```

8. **Start staging.** In any Rex tab: `cd ~/.config/agent-safehouse && claude`, then `/start_rex_lead`. On start the lead labels its pane and tab `staging` and moves its tab into a session labelled `staging` (`LEAD-PROTOCOL.md`, On start). Every other agent finds it by that session and pane label, so both must be exactly `staging`.

## Check it worked

From the staging pane:

```sh
echo "$REX_BLOCK"                                        # set
touch ~/.local/bin/.w && rm ~/.local/bin/.w && echo unsandboxed
rex block ls -s staging --json | jq -r '.blocks[] | select(.label=="staging") | .block_id'   # this pane
"$RT"/install.sh --check | grep 'sandbox -> Rex'                               # ok
```

From another project's Claude session (started with `claude`, so sandboxed):

```sh
echo "$REX_BLOCK"; rex whoami --json | jq -r .block_id   # the same ID
touch ~/.local/bin/.w                                    # Operation not permitted, as it should be
```

## What we learned

- **The Rex grant was missing on a second Mac even though the docs said "the Mac has it".** It had been granted by hand on the first machine and never written down as a script. Grants a team depends on live here as scripts, so every machine can repeat them; `install.sh --check` tests the result from a Rex pane.
- **`SAFEHOUSE_ENV_PASS` has no wildcard.** Each `REX_*` name is listed in `install-rex-grants.sh`. When Rex adds one that members need, add it there and re-run.
- **Don't rewrite `safe`.** Machines add flags to it by hand (one has `--add-dirs-ro=$HOME/projects`). Installers add names to its `SAFEHOUSE_ENV_PASS` line in place. herdr-team's `install-herdr-core-grants.sh` rewrites it whole; don't re-run that after hand edits.
- **`safe` must be an executable.** Rex runs `safe claude ...` directly, not through a shell, so a `safe()` function in `~/.zshrc` is invisible to it.
- **The socket path has a space** (`~/Library/Application Support/rex/server.sock`), and `REX_SERVER` holds it URL-encoded (`%20`). The installer decodes it; a hand-written grant must use the decoded path.
- **Without the grant, `sh`/`bash` scripts can't find `rex` on `PATH`** inside the sandbox even when the agent's own shell can. With it, `command -v rex` works; `rex-tell` keeps its `$REX_BIN_DIR/rex` fallback for older sandboxes.
- **Rex is a way out of the sandbox.** Anything that can connect to its socket can `rex run` a program outside it. The team standard needs that (members report through it), so it's a known gap, not a bug; the staging team's `audit` brief lists it. herdr-core is the same.
- **Look outside the repo for things that message the lead.** On one Mac a weekly launchd job (a script in `~/.local/bin`, a plist in `~/Library/LaunchAgents`) alerted staging with `hc send`. It now tries the Rex pane labelled `staging` first. `MIGRATION.md` step 3 greps `~/.local/bin` and `~/Library/LaunchAgents` for this.
- **Staging must run in default (prompting) mode, not auto mode.** Outside the sandbox, the permission prompts are its only guard. Auto mode replaces them with an automatic check that refuses edits to the sandbox policy as "undermining oversight", with no prompt to override, so staging can't do its job. Put `{"permissions": {"defaultMode": "default"}}` in `~/.config/agent-safehouse/.claude/settings.json`; step 7 assumes it.
- **Safehouse gives read-write access to the folder you start in.** `safe claude` started from `~` can write the whole home folder. Start agents from their project folder.

## Trying a change on scratch copies

The verify step runs the real Safehouse, so a scratch launcher that points at a scratch policy tests a grant end to end without touching the live files:

```sh
S=$(mktemp -d)
cp ~/.config/agent-safehouse/local-overrides.sb "$S/sb"
sed "s#$HOME/.config/agent-safehouse/local-overrides.sb#$S/sb#" ~/.local/bin/safe >"$S/safe"; chmod 755 "$S/safe"
: >"$S/zenv"
SB="$S/sb" SAFE="$S/safe" ZENV="$S/zenv" ROSTER="$S/roster" bash "$RT"/mac/install-rex-grants.sh
```

Run it twice to prove it is idempotent, and once with `REX_BLOCK=block:bogus` to see it restore the backups.
