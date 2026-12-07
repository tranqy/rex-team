# Mac setup: Safehouse, `safe`, Rex access, and an unsandboxed `staging` agent

> **One machine owner's setup, kept as a worked example.** The team standard needs only what the top-level README's "The sandbox launcher" asks for. This folder is how the author meets that on macOS with Agent Safehouse, plus a `staging` agent that owns the sandbox policy. The scripts edit `~/.zshrc`, `~/.zshenv`, `~/.local/bin/safe` and the Safehouse policy: read them before you run them, and try them on scratch copies first (last section). Skip the folder if you use another sandbox.

In this setup every agent on the Mac runs inside [Agent Safehouse](https://github.com/eugene1g/agent-safehouse) (a `sandbox-exec` policy), except one: the **`staging`** agent, which owns the machine's sandbox policy (`~/.config/agent-safehouse/local-overrides.sb`) and answers every other agent's permission requests. It runs outside the sandbox, because Safehouse makes the policy files it loads read-only to the agents inside it.

A Rex team needs one thing from the sandbox: a member started as `safe claude ...` must see its own pane (`REX_BLOCK`) and reach the Rex server, or it can't learn where it is or `rex-tell` its lead. Safehouse passes neither through by default. `install-rex-grants.sh` adds both.

| Script | What it does |
|---|---|
| `install-rex-grants.sh [--check]` | Adds the `REX_*` names to `SAFEHOUSE_ENV_PASS` in `~/.local/bin/safe` (edited in place, so hand-added flags survive) and `~/.zshenv`, and to any fixed `SAFEHOUSE_ENV_PASS` list in `~/.zshrc` (which runs later and would drop them); grants read+exec on `rex`/`rex-tell` and their real files, and connect to Rex's server socket; verifies in a new sandbox, and through a `safe()` function if `~/.zshrc` defines one (restores the backups on failure); logs to `ROSTER.md`. `SAFE_COPY=<file>` also refreshes a kept copy of the launcher. Writes `safe` and an empty policy first if the Mac has neither. `--check` reports and verifies, changing nothing. |
| `configure-claude-wrapper.sh` | Puts a `claude()` function in `~/.zshrc`: no sandbox in `~/.config/agent-safehouse` and below (staging), `safe claude --dangerously-skip-permissions` everywhere else. Only for an unsandboxed staging; see [Staging inside the sandbox](#staging-inside-the-sandbox). |
| `install-staging-team.sh <prefix>` | Writes the staging agent's Rex team (`.rex/` from `staging-team/`) with this machine's prefix, host and home. Refuses if `.rex/` or `.herdr/` exists. |

All three are safe to re-run, back up what they change, and take env overrides (`SB=`, `SAFE=`, `ZENV=`, `ZRC=`, `ROSTER=`, `RC=`, `DEST=`) so they can be tried on scratch copies first. See [Trying a change on scratch copies](#trying-a-change-on-scratch-copies).

## Steps

Run these in a **plain shell in a Rex pane**, not inside `safe` or `safehouse`: step 3 needs `REX_BLOCK` and `REX_SERVER`, which only a Rex pane sets.

These steps are for a fresh Mac. If the Mac already runs agents in Herdr with a `staging` agent, read [A Mac that already runs Herdr](#a-mac-that-already-runs-herdr) first: some steps change or are skipped.

1. **Install the tools.** Rex (then `rex skill setup`), and the lines below. `RT` is where you keep the clone; set it in every shell that runs the commands on this page. The command blocks here carry no `#` comments, because zsh without `setopt interactivecomments` runs a pasted `#` as a command, and `RT=… # note` then never sets `RT`.

   ```sh
   brew install jq eugene1g/safehouse/agent-safehouse
   RT=~/projects/rex-team
   git clone https://github.com/tranqy/rex-team.git "$RT"
   ```

2. **Pick the machine's prefix.** 2 to 4 letters, different on every machine, e.g. the host's initial plus `st`.

3. **Grant Rex, and write `safe` if it is missing.** This lets every sandboxed agent start programs outside the sandbox through Rex (see below), so it is the machine owner's decision:

   The first line reports what it would do, and exits with an error until the grant is in:

   ```sh
   bash "$RT"/mac/install-rex-grants.sh --check
   bash "$RT"/mac/install-rex-grants.sh
   ```

   It must end with the verify step printing this pane's `REX_BLOCK` and `rex whoami` JSON from inside the sandbox. Read the printed block: it holds this machine's real paths. If `~/.zshrc` defines a `safe()` function, the verify also runs it in a fresh interactive zsh: that function, not `~/.local/bin/safe`, is what a `claude` typed in a pane runs, so a lead started by hand depends on it.

   If you keep a copy of the launcher elsewhere (a setup folder's `tools/safe`, say), pass it so it gets the same edit: `SAFE_COPY=<file> bash "$RT"/mac/install-rex-grants.sh`.

4. **Split the `claude` launcher** (skip if `~/.zshrc` already has the marked `claude wrapper` block, and skip it if staging runs [inside the sandbox](#staging-inside-the-sandbox)):

   ```sh
   bash "$RT"/mac/configure-claude-wrapper.sh
   ```

5. **Reload every open shell:** `exec zsh`. A shell opened before steps 3 and 4 has the old `claude()` and the old `SAFEHOUSE_ENV_PASS`, and agents started from it don't get `REX_BLOCK`. Running agents keep their old sandbox until restarted.

6. **Give staging its team and install the standard.** If `~/.config/agent-safehouse/.herdr/` exists, don't run the first command: migrate it (`skills/rex-team/MIGRATION.md`, done by `/start_rex_lead`).

   `install.sh` adds the skills, `rex-tell` and the CLAUDE.md sections; its check now covers step 3.

   ```sh
   bash "$RT"/mac/install-staging-team.sh <prefix>
   "$RT"/install.sh
   ```

7. **Keep staging in prompting mode:**

   ```sh
   mkdir -p ~/.config/agent-safehouse/.claude
   [ -f ~/.config/agent-safehouse/.claude/settings.json ] || printf '{\n  "permissions": {\n    "defaultMode": "default"\n  }\n}\n' > ~/.config/agent-safehouse/.claude/settings.json
   ```

8. **Start staging.** In any Rex tab: `cd ~/.config/agent-safehouse && claude`, then `/start_rex_lead`. On start the lead labels its pane and tab `staging` and moves its tab into a session labelled `staging` (`LEAD-PROTOCOL.md`, On start). Every other agent finds it by that session and pane label, so both must be exactly `staging`.

## Check it worked

From the staging pane. Expect, line by line: a block ID; `unsandboxed` (or `Operation not permitted` if staging runs [inside the sandbox](#staging-inside-the-sandbox)); this pane's ID; `sandbox -> Rex: ok`.

```sh
echo "$REX_BLOCK"
touch ~/.local/bin/.w && rm ~/.local/bin/.w && echo unsandboxed
rex block ls -s staging --json | jq -r '.blocks[] | select(.label=="staging") | .block_id'
"$RT"/install.sh --check | grep 'sandbox -> Rex'
```

From another project's Claude session (started with `claude`, so sandboxed). Expect the same ID twice, then `Operation not permitted`, as it should be:

```sh
echo "$REX_BLOCK"; rex whoami --json | jq -r .block_id
touch ~/.local/bin/.w
```

## What we learned

- **The Rex grant was missing on a second Mac even though the docs said "the Mac has it".** It had been granted by hand on the first machine and never written down as a script. Grants a team depends on live here as scripts, so every machine can repeat them; `install.sh --check` tests the result from a Rex pane.
- **`SAFEHOUSE_ENV_PASS` has no wildcard.** Each `REX_*` name is listed in `install-rex-grants.sh`. When Rex adds one that members need, add it there and re-run.
- **Don't rewrite `safe`.** Machines add flags to it by hand (one has `--add-dirs-ro=$HOME/projects`). Installers add names to its `SAFEHOUSE_ENV_PASS` line in place. herdr-team's `install-herdr-core-grants.sh` rewrites it whole; don't re-run that after hand edits.
- **`safe` must be an executable.** Rex runs `safe claude ...` directly, not through a shell, so a `safe()` function in `~/.zshrc` is invisible to it.
- **A `safe()` function hides the executable in zsh.** In an interactive zsh, `safe` (and any `claude()` wrapper that calls it) runs the function, which uses the shell's own `SAFEHOUSE_ENV_PASS`. If `~/.zshrc` sets that to a fixed list, it overwrites the `~/.zshenv` line, and agents started by hand get no `REX_BLOCK` while members started by Rex do. `install-rex-grants.sh` adds the names to such a list in place and verifies through the function.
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
: >"$S/zenv"; cp ~/.zshrc "$S/zrc"
SB="$S/sb" SAFE="$S/safe" ZENV="$S/zenv" ZRC="$S/zrc" ROSTER="$S/roster" bash "$RT"/mac/install-rex-grants.sh
```

Pass `ZRC=` as well, or the run edits the live `~/.zshrc`. With a scratch `ZRC` the interactive `safe()` check is skipped. Run it twice to prove it is idempotent, and once with `REX_BLOCK=block:bogus` to see it restore the backups.

## Staging inside the sandbox

The steps above run staging outside the sandbox, with Claude's permission prompts as its only guard. The other design keeps staging sandboxed like every other agent. It can't write the policy then, so it applies grants through a plain `zsh -i` helper shell that it drives from outside:

- Skip step 4, and keep whatever `claude()` wrapper sandboxes every folder. Skip step 7 (prompting mode matters only for an unsandboxed agent).
- Give the staging team a `policy` team with one `shell` member: in `.rex/roster.toml`, `[agents.shell]` with `command = ["zsh", "-i"]`; in `.rex/teams/policy.toml`, a member `<prefix>-policy-shell` with `agent = "shell"`. The lead opens it in its own `<prefix>-policy` tab (`rex run --label <prefix>-policy-shell --focus=false -c ~/.config/agent-safehouse --json -- zsh -i`), never in the lead's tab, and drives it with `rex send -b <block> '<cmd>; echo DONE' && rex send-key -b <block> enter`, then `rex capture -b <block> --trim --unwrap | tail`.
- That shell is outside the sandbox and runs only what the lead types: tools that back up the policy, append a snippet and check it still compiles (`safe -- /usr/bin/true`), and test a candidate rule with `safe --append-profile=<candidate.sb> -- <failing command>`. Close it when the grant work is done.
- The lead's brief says it is sandboxed: it can't write `local-overrides.sb`, read `~/.zshrc`, or run `log show`, so those go through the shell.

The trade: an unsandboxed staging is simpler, but one mistaken edit lands on the live policy behind a single prompt. A sandboxed staging can only act through a shell whose every command the lead typed and the log shows.

## A Mac that already runs Herdr

If the Mac already has agents in Herdr, a `staging` agent there, and a Safehouse setup built for herdr-core, the steps above mostly hold. These change:

1. **Step 3 is the first change, and it only adds.** Herdr agents keep working: the `HC_*` names and the herdr-core grant stay. Pass `SAFE_COPY=` if the setup folder keeps a master copy of `safe`, or update that copy by hand; otherwise the next reinstall from it drops the `REX_*` names. Restart agents to give them the grant.
2. **Step 4: decide first.** If staging runs sandboxed today with a helper shell, keep that ([above](#staging-inside-the-sandbox)) and skip step 4, which would make it unsandboxed.
3. **Step 6: migrate, don't install.** `install-staging-team.sh` refuses when `.herdr/` exists. Start `/start_rex_lead` in `~/.config/agent-safehouse` from a Rex tab; it follows `skills/rex-team/MIGRATION.md`. In `roster.toml` a helper-shell team keeps its `[agents.shell]`; move its tab from the lead's own tab to `<prefix>-policy`.
4. **While teams are split between Herdr and Rex,** agents still in Herdr look staging up with `hc ls --label agent=staging` and find nothing once it has moved. Two routes cover the gap:
   - A Herdr agent started after step 3 has the Rex grant, so it can type into the Rex staging pane directly. The CLI may not be on its `PATH` outside a Rex pane:
     `r=$(command -v rex || echo "/Applications/Rex.app/Contents/Helpers/Rex Server.rex/Contents/MacOS/rex"); "$r" send -s staging -b staging "Permission request from $HC_TERMINAL_ID (<name>): … Reply with hc send $HC_TERMINAL_ID." && "$r" send-key -s staging -b staging enter`
     Add this as the fallback to the Herdr staging section of `~/.claude/CLAUDE.md` for the switchover. Staging, still able to run `hc`, replies with `hc send`.
   - An agent started before step 3 has no grant: the user relays its request.
   Move the team that most needs staging last, or keep staging in Herdr until it has moved.
5. **Things outside the repos that message a lead with `hc send`** (cron jobs, Hermes jobs, launchd scripts) move with that lead's project: `MIGRATION.md`, "Before touching anything", step 3.
6. **When no team is left in Herdr, retire it:** remove the herdr-core grant block from `local-overrides.sb` (it is a second way out of the sandbox), the `HC_*`/`HERDR_*` names from `safe`, its copy and `~/.zshrc`, the Herdr sections of `~/.claude/CLAUDE.md`, and the Herdr skill links. Log each in `ROSTER.md`.
