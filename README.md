# rex-team

A standard for running teams of coding agents in [Rex](https://www.superlogical.com/rex), the terminal. Every project gets one named **lead** (a Claude Code session you talk to), a roster in a `.rex/` folder, and the same start command, `/start_rex_lead`. The lead opens a tab per team and a pane per member, briefs each member, checks their work, closes them when it is done, and leaves a handoff the next lead can resume from.

It is two Claude Code skills, a lead protocol they point to, one small script (`rex-tell`) that lets agents message each other's panes, and an installer. Sandboxing is pluggable: members start through whatever launcher you configure, or none ([Sandboxes](#sandboxes)). This repo is the machine-level half; each project's `.rex/` folder is the other half.

Written against Rex 1.0.1 (API revision 31) on macOS and Linux. Status and support: [`CONTRIBUTING.md`](CONTRIBUTING.md).

## Requirements

- **Rex**, with its own skill and hooks installed (`rex skill setup`). The hook is what lets Claude report `working`, `done` and `blocked` to Rex, which leads rely on.
- **Claude Code** (`claude`).
- **`jq`**, `bash` and `python3` (3.11 or later for the TOML check the setup skill runs).
- **Your sandbox launcher, if any.** Members run with Claude's permission prompts off, so decide what they run inside: a sandbox you bring, or nothing. See [Sandboxes](#sandboxes).

## Install

```sh
git clone https://github.com/tranqy/rex-team.git     # anywhere; the installer links back to it
cd rex-team
./install.sh --check     # report only
./install.sh             # install
```

`install.sh` is safe to re-run. It does five things:

- reports whether `rex`, the `rex` skill and `jq` are present;
- links `rex-team` and `start_rex_lead` into `~/.claude/skills/`, and `~/.agents/skills/` if it exists (as symlinks, so `git pull` updates them);
- links `bin/rex-tell` into `~/.local/bin/`, which must be on your `PATH`;
- reports which sandbox the machine is set to (`sandbox: …`) and, from a Rex pane, whether a member started through its launcher meets the [contract](sandboxes/README.md#the-contract) (`sandbox -> Rex: ok`);
- writes the section in `claude-md-section.md` into `~/.claude/CLAUDE.md`, replacing an older version of that section and leaving everything else alone. It tells every agent on the machine how to tell it is in Rex, what a `.rex/` folder means, and the command this machine starts an agent with.

A few settings cover machines that differ. Put them in `~/.config/rex-team/install.env` (plain `KEY=value` lines, read as data) so a bare re-run does the right thing, or pass them as flags, which win:

| Setting | Flag | Use it when |
|---|---|---|
| `CLAUDE_MD=<file>` | `--claude-md FILE` | `~/.claude/CLAUDE.md` is a copy of a file kept elsewhere (e.g. a dotfiles repo). The sections are written to that source; the installer says when the live copy differs, and you copy it the way that machine does |
| `SANDBOX=<name>` or `none` | `--sandbox NAME\|none` | You want to state the sandbox rather than have it worked out: an adapter in [`sandboxes/`](sandboxes/README.md), a name of your own, or `none` for members that run with your rights |
| `SANDBOX_LAUNCHER=<command>` | `--launcher "CMD"` | The launcher is not called `safe`, or takes flags |
| `STAGING_MD=<file>` or `none` | `--staging-md FILE\|none` | The machine has an [escalation agent](sandboxes/ESCALATION.md) that owns its sandbox policy, and you want a `CLAUDE.md` section telling other agents how to ask it for permissions. Default: none, except that the `agent-safehouse` adapter gets [`mac/claude-md-staging.md`](mac/claude-md-staging.md) |

Edit the `CLAUDE.md` sections here, then re-run `install.sh` to write the change into the live file.

## Quick start

1. Open a Rex tab at a project's root, start `claude`, and type `/start_rex_lead`.
2. The first time, the project has no `.rex/`, so the session runs the `rex-team` skill: it reads the project, proposes a lead name, a 2 to 4 letter prefix, roles and teams, and writes `.rex/` once you agree.
3. It then becomes the lead: it labels its tab and pane `<project>-lead`, moves the tab into a Rex session named after the project, and tells you what is open.
4. Ask it for work. It opens a tab per team (`<prefix>-<team>`) and starts each member in its own pane (`<prefix>-<team>-<role>`) with the roster's command: `claude --dangerously-skip-permissions "<brief>"`, behind your sandbox launcher if you have one. Members report back with `rex-tell`; the lead verifies, closes them, and reports to you.
5. When you stop, the lead writes `.rex/handoffs/lead.md`. Next time, `/start_rex_lead` in the same project picks up from it.

The naming standard and the `.rex/` layout are in [`skills/rex-team/SKILL.md`](skills/rex-team/SKILL.md). How a lead works is in [`skills/rex-team/LEAD-PROTOCOL.md`](skills/rex-team/LEAD-PROTOCOL.md).

## Sandboxes

Rex starts programs outside any sandbox, and members run with Claude's permission prompts off. So what a member can touch is decided by the **launcher** at the front of the member command, and that part is pluggable:

| Adapter | Members start as | For |
|---|---|---|
| [`none`](sandboxes/none/README.md) | `claude …` | a machine that is itself the boundary, or an exposure you accept: members have your user's full rights |
| [`bubblewrap`](sandboxes/bubblewrap/README.md) | `safe claude …` | Linux, with a wrapper you write around `bwrap` |
| [`agent-safehouse`](sandboxes/agent-safehouse/README.md) | `safe claude …` | macOS with [Agent Safehouse](https://github.com/eugene1g/agent-safehouse); scripts in [`mac/`](mac/README.md) |
| your own | `<your launcher> claude …` | anything that meets the contract |

[`sandboxes/README.md`](sandboxes/README.md) holds the contract a launcher must meet (pass the `REX_*` variables, reach Rex's socket, a writable work folder with a working `git`, and a few more), where the choice is recorded, and how to add an adapter. `./install.sh --check`, run from an unsandboxed shell in a Rex pane, tests the configured launcher against it.

A machine with a `safe` on `PATH` needs no setting: the installer finds it. A machine with no sandbox says so with `SANDBOX=none` in `~/.config/rex-team/install.env`. Each project's `.rex/roster.toml` then carries the member command, launcher included, and the lead runs exactly that.

Know one thing whichever sandbox you pick: **an agent that can reach Rex's socket can start a program outside the sandbox** with `rex run`. Members need the socket to report, so the standard accepts this. Treat a sandbox here as a guard against accidents, not against an agent set on getting out.

When a sandbox refuses something a member needs, the member asks you. A machine with many sandboxed agents can hand that job to one agent that owns the sandbox policy; that is an optional pattern, described in [`sandboxes/ESCALATION.md`](sandboxes/ESCALATION.md).

## Known limits

As of Rex 1.0.1:

- A report types into the lead's input box, so it can collide with what you are typing and can arrive late. It carries no receipt, and its tag can be forged by anything able to type into the pane; the protocol has the lead check the sender's block ID and read status itself.
- Rex does not keep pane labels unique. The project slug and prefix keep names apart, and the lead checks a name is free before using it.
- Nothing in Rex closes a member when its lead ends. The lead's sweep, on start and before it stops, is the only cleanup.
- Rex's session restore does not bring members back. With a launcher, a member's resume record is the full `<launcher> claude …` command, which no trust rule covers, so after a Rex server restart its pane returns as a plain shell with the member's label. The lead restarts it with the roster's command. (A `resume.trust` rule for the launcher in `~/.config/rex/init.lua` would change this; a Claude started without the launcher would be resumed without it. Not tried with the `none` adapter, where the record is a plain `claude` command.)
- Inside a sandbox that does not meet the contract, an agent gets no `REX_BLOCK` and `sh`/`bash` scripts may not find `rex` on `PATH`. `rex-tell` and `install.sh` fall back to `$REX_BIN_DIR/rex`.
- Not yet tried: Codex members and remote hosts.

## What is here

| Path | What |
|---|---|
| `skills/start_rex_lead/` | `/start_rex_lead`: become the lead the current project defines. Sets a team up first if the project has none. |
| `skills/rex-team/SKILL.md` | `/rex-team`: give a project a team, with the naming standard. |
| `skills/rex-team/LEAD-PROTOCOL.md` | How every lead works with `rex`: take its name, open teams in tabs, shut members down early, hand off. |
| `skills/rex-team/templates/` | Files a new `.rex/` is written from. |
| `bin/rex-tell` | Sends one tagged message to another agent's pane and presses Enter. |
| `claude-md-section.md` | The `CLAUDE.md` section telling every agent it may be in Rex. |
| `install.sh` | The installer and checker. |
| `sandboxes/` | The sandbox contract, the adapters (`none`, `bubblewrap`, `agent-safehouse`), `check.sh` to test a launcher, and the optional escalation-agent pattern. Start at [`sandboxes/README.md`](sandboxes/README.md). |
| `mac/` | The `agent-safehouse` adapter's scripts, a worked example for macOS: the Rex sandbox grant and `safe`, the `claude` launcher split, a `staging` agent with its team and its `CLAUDE.md` section. Start at [`mac/README.md`](mac/README.md). |

## What does not travel with this repo

- **Each project's `.rex/`.** Commit it with the project when the repo is yours. In a repo other people commit to, keep it out of git (`.git/info/exclude`) unless the team is shared, and copy it by hand or re-run `/rex-team` on another machine.
- **Machine paths.** `cwd` in a project's `roster.toml` and team files is absolute; fix it if the home folder differs.
- **`~/.config/rex-team/install.env`** and any machine-specific staging section.
- **The sandbox itself** (the launcher and its policy) and anything else on the machine that messages a lead by name (cron jobs, watchers).
