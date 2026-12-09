# Adapter: bubblewrap (Linux)

[bubblewrap](https://github.com/containers/bubblewrap) (`bwrap`) runs a command in new namespaces with only the folders you bind into them. There is no ready-made launcher: you write a wrapper script, usually `~/.local/bin/safe`, that builds the `bwrap` arguments. This page says what that script must bind to meet [the contract](../README.md#the-contract), and describes the wrapper the author runs daily as an example. That wrapper is not in this repo, because most of it is one machine's tool list.

## Install

1. Install `bwrap` from your distribution (`bubblewrap` package). Unprivileged user namespaces must be allowed; on distributions that restrict them (recent Ubuntu, through AppArmor) `bwrap` needs a profile that permits it. `bwrap --ro-bind / / true` exits 0 when it works.
2. Write the wrapper. What it binds, by contract point:

   | Contract point | In the wrapper |
   |---|---|
   | 1 | an executable script on `PATH`; `exec bwrap … -- "$@"` so the terminal and exit status pass through; `--die-with-parent` |
   | 2 | if it clears the environment (`--clearenv`), a `--setenv` for each `REX_*` variable that is set; if it keeps the environment, nothing |
   | 3 | the system read-only (`--ro-bind /usr /usr` and the rest of the base system), plus read-only binds of the folders holding `rex` (`$REX_BIN_DIR`), `jq` and `rex-tell` when they are under the home folder |
   | 4 | `--ro-bind "$XDG_RUNTIME_DIR/rex" "$XDG_RUNTIME_DIR/rex"`: Rex's server sockets. A read-only bind still allows connecting. Bind `~/.config/rex` read-only too |
   | 5 | `--bind` the work folder (`git rev-parse --show-toplevel`, else `$PWD`); when that is a linked worktree, also `--bind` the folder `git rev-parse --path-format=absolute --git-common-dir` prints |
   | 6 | `--bind` `~/.claude` and `~/.claude.json`; `--share-net`; read-only binds of this repo's clone and of anything else `~/.claude/skills/*` links to |

   A common base for the rest: a private `/tmp` (`--tmpfs /tmp`), `--proc /proc`, `--dev /dev`, and an empty home (`--tmpfs "$HOME"`) that the binds above are laid over, so the rest of the home folder is hidden.

3. Record it only if the launcher is not called `safe`: `SANDBOX=bubblewrap` and `SANDBOX_LAUNCHER=<name>` in `~/.config/rex-team/install.env`.

## Check

```sh
sandboxes/check.sh safe                    # from an unsandboxed shell in a Rex pane
./install.sh --check | grep '^sandbox'
```

`bwrap` does not nest on most systems, so both report `not checked` when run from inside the sandbox.

## The author's wrapper, as an example

About 150 lines of bash. By default: the work folder is writable (and the main checkout's `.git` for a worktree); the rest of the home folder is hidden except a list of agent state (read-write) and tool configuration (read-only); the system is read-only; `/tmp` is private; the network is shared. The environment is cleared and rebuilt from a list.

Its switches show what tends to become per-launch choices rather than defaults: pass extra variables, add read-write or read-only folders, expose the desktop session bus, expose an SSH agent socket (signing only, the key file stays hidden), expose the Docker socket, print the `bwrap` command without running it. Rex access is on whenever `REX_BLOCK` is set, with a `--no-rex` switch for agents that read untrusted text and have nobody to report to. A roster can use such switches per agent kind: `command = ["safe", "--no-rex", "claude", …]`.

## Known gaps

- **Do not `exec` into `bwrap --die-with-parent`.** That flag sets `PR_SET_PDEATHSIG`, which fires when the parent *thread* exits, not the parent process. Rex is a multithreaded server, so a sandbox exec'd straight from the pane's process has a Rex thread as its parent and is SIGKILLed when that thread goes away: members die minutes after launch, with `last_exit` `signal: killed` and no close in Rex's log. Run `bwrap` as a child of the launcher's own shell (no `exec`), so the parent is a process that lives as long as the pane. (Found on Rex 1.0.1, 2026-12-09.)
- **Turn off the agent's self-updater inside the sandbox** (`DISABLE_AUTOUPDATER=1` for Claude Code) when its install link is read-only there: each new member otherwise downloads the same update and cannot switch to it. Update outside the sandbox instead.
- The Rex socket is a way out (contract point 4), and so is anything else you bind that runs commands for its clients: a Docker socket is root-equivalent, and a session bus reaches the keyring.
- The network is shared, so a member can reach anything your machine can.
- A bind is fixed at launch. A new grant needs the wrapper edited and the member restarted.
- Skills and tools installed as links break silently when the link's target is not bound: the link is there and points at nothing.
- Not yet shipped here: a ready-to-run generic wrapper. The table above has not been turned into one and tested on a clean machine.
