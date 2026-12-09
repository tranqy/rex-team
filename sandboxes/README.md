# Sandboxes

Rex starts every program outside any sandbox, and the standard starts members with Claude's permission prompts off. What stands between a member and the rest of your machine is whatever you put in front of `claude` in the member command: a **launcher**. The standard does not pick one. It defines what a launcher must allow (the contract below), ships notes for the ones its author uses, and treats "no sandbox" as a choice you can make on purpose.

| Adapter | For | Launcher |
|---|---|---|
| [`none`](none/README.md) | members run with your own rights | none |
| [`bubblewrap`](bubblewrap/README.md) | Linux | a wrapper script you write around `bwrap` |
| [`agent-safehouse`](agent-safehouse/README.md) | macOS, [Agent Safehouse](https://github.com/eugene1g/agent-safehouse) | `safe`, written by the adapter's script |
| your own | anything else (a container, a VM, another user account) | [Write your own](#write-your-own) |

## Where the choice is recorded

| Where | What | Read by |
|---|---|---|
| `~/.config/rex-team/install.env` | `SANDBOX=<adapter name or none>` and `SANDBOX_LAUNCHER=<the launcher command>` (default `safe`; unused with `none`) | `install.sh`: its check, the member command in the `CLAUDE.md` section, and what `/rex-team` writes into a new roster |
| a project's `.rex/roster.toml` | `[agents.<kind>].command`, the whole argv that starts a member, launcher first; and `[defaults].sandbox`, the adapter's name or `"none"` | the project's lead |

The roster keeps the whole argv rather than a launcher name the lead would expand. The lead runs exactly what is written, so there is one place to read what a member starts as, a project can give one agent kind extra launcher flags, and a roster written before this page (`command = ["safe", "claude", …]`, no `[defaults].sandbox`) works unchanged.

With neither line in `install.env`, `install.sh` works it out: a folder `~/.config/agent-safehouse` means `agent-safehouse`; otherwise a `safe` on `PATH` is the launcher, named `bubblewrap` if the file mentions `bwrap` and `custom` if not; otherwise nothing is configured, and the check says so until you set `SANDBOX=none` or install a launcher. Run from inside a sandbox, a path the sandbox hides (`install.env` itself, or the Safehouse folder) counts as present, and the check says when it could not read `install.env`: grant read access to that one file if sandboxed agents should see its settings.

## The contract

A member is started as `<launcher> claude --dangerously-skip-permissions "<task>"` by `rex run`, in the team's `cwd`. For the team standard to work, the launcher must:

1. **Be an executable on `PATH`.** Rex runs the command directly, so a shell function or alias is invisible to it. It runs its arguments inside the sandbox, keeps the terminal attached, and returns their exit status. If the sandbox kills its contents when its parent dies (bubblewrap's `--die-with-parent`), start it as a child of the launcher, never with `exec`: [`bubblewrap/README.md`](bubblewrap/README.md#known-gaps) says why.
2. **Pass through every `REX_*` variable that is set**: `REX_BLOCK REX_SESSION REX_CLIENT REX_SERVER REX_RUNTIME_DIR REX_BIN_DIR REX_CONFIG REX_TERM`. `REX_BLOCK` is how a member knows which pane it is in. Other variables may be dropped; nothing in the standard relies on them crossing the launcher.
3. **Let the member run `rex`, `rex-tell`, `jq` and a shell.** `rex` is found on `PATH` or as `$REX_BIN_DIR/rex`. `rex-tell` is a link into this repo's clone.
4. **Let the member connect to the Rex server's socket** (`REX_SERVER` when set; otherwise Rex's folder in the user's runtime directory). Members report through it.
5. **Make the folder it is started in writable, and let `git` work there.** A team's `cwd` is often a linked git worktree, whose index, refs and objects live under the main checkout's `.git`, so that folder must be writable too.
6. **Give Claude Code what it needs to run**: its state (`~/.claude`, `~/.claude.json`) read-write, the network, and read access to this repo's clone, because `~/.claude/skills/rex-team` and `start_rex_lead` are links into it.

Optional, and yours to decide: read access to the rest of the project when the member works in a worktree, other projects, credentials (git hosting tokens, SSH), a display, containers.

**What point 4 costs.** A program that can reach Rex's socket can start another program outside the sandbox with `rex run`. Members need the socket to report, so every adapter that meets the contract has this gap. Treat a sandbox here as a guard against accidents, not against an agent set on getting out.

**`none`** meets the contract by having no launcher: nothing is hidden, so nothing needs passing through. See [`none/README.md`](none/README.md) for what changes (one sentence from the lead) and what does not.

## Check a launcher

From a Rex pane, in a shell that is not itself sandboxed:

```sh
./install.sh --check | grep '^sandbox'
sandboxes/check.sh <launcher command>      # the same test, for a launcher you have not configured yet
```

`check.sh` starts a shell through the launcher in a scratch git worktree and tests points 2 to 5 and the skill link of point 6. It prints one line per test and exits non-zero if any failed. It does not start Claude; the first member a lead opens is the test of the rest of point 6.

## Write your own

1. Write an executable that runs its arguments inside your sandbox and put it on `PATH`. Any name works; `safe` is the default the installer looks for.
2. Run `sandboxes/check.sh <name>` from a Rex pane and fix what it reports. Each line names the contract point it tests.
3. Record it: `SANDBOX=<a name for it>` and, unless it is called `safe`, `SANDBOX_LAUNCHER=<name and any flags>` in `~/.config/rex-team/install.env`. Re-run `./install.sh`.
4. Existing projects: put the launcher at the front of each `[agents.<kind>].command` in `.rex/roster.toml` and set `[defaults].sandbox`.
5. To share it, add `sandboxes/<name>/README.md` with the three headings the adapters here use: Install, Check, Known gaps.

## When the sandbox says no

A member that hits a denial asks the user: that is the default, and it needs no setup. A machine with many sandboxed agents can instead give the job to one agent that owns the sandbox policy. That pattern is optional: [`ESCALATION.md`](ESCALATION.md).
