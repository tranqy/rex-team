# rex-team

A standard for running teams of coding agents in [Rex](https://www.superlogical.com/rex), the terminal. Every project gets one named **lead** (a Claude Code session you talk to), a roster in a `.rex/` folder, and the same start command, `/start_rex_lead`. The lead opens a tab per team and a pane per member, briefs each member, checks their work, closes them when it is done, and leaves a handoff the next lead can resume from.

It is two Claude Code skills, a lead protocol they point to, one small script (`rex-tell`) that lets agents message each other's panes, and an installer. This repo is the machine-level half; each project's `.rex/` folder is the other half.

Written against Rex 1.0.1 (API revision 31) on macOS and Linux. Status and support: [`CONTRIBUTING.md`](CONTRIBUTING.md).

## Requirements

- **Rex**, with its own skill and hooks installed (`rex skill setup`). The hook is what lets Claude report `working`, `done` and `blocked` to Rex, which leads rely on.
- **Claude Code** (`claude`).
- **`jq`**, `bash` and `python3` (3.11 or later for the TOML check the setup skill runs).
- **A sandbox launcher called `safe`** on your `PATH`. See [The sandbox launcher](#the-sandbox-launcher); this is the one part you have to bring yourself.

## Install

Clone it anywhere (the installer links back to it), report what it would do, then install:

```sh
git clone https://github.com/tranqy/rex-team.git
cd rex-team
./install.sh --check
./install.sh
```

`install.sh` is safe to re-run. It does four things:

- reports whether `rex`, the `rex` skill, `jq` and `safe` are present, and, from a Rex pane, whether a sandboxed agent sees its pane and reaches Rex (`sandbox -> Rex: ok`);
- links `rex-team` and `start_rex_lead` into `~/.claude/skills/`, and `~/.agents/skills/` if it exists (as symlinks, so `git pull` updates them);
- links `bin/rex-tell` into `~/.local/bin/`, which must be on your `PATH`;
- writes the section in `claude-md-section.md` into `~/.claude/CLAUDE.md`, replacing an older version of that section and leaving everything else alone. It tells every agent on the machine how to tell it is in Rex and what a `.rex/` folder means.

Two settings cover machines that differ. Put them in `~/.config/rex-team/install.env` (plain `KEY=value` lines, read as data) so a bare re-run does the right thing, or pass them as flags, which win:

| Setting | Flag | Use it when |
|---|---|---|
| `CLAUDE_MD=<file>` | `--claude-md FILE` | `~/.claude/CLAUDE.md` is a copy of a file kept elsewhere (e.g. a dotfiles repo). The sections are written to that source; the installer says when the live copy differs, and you copy it the way that machine does |
| `STAGING_MD=<file>` or `none` | `--staging-md FILE\|none` | The machine has an agent that owns its sandbox policy, and you want a `CLAUDE.md` section telling other agents how to ask it for permissions. Default: none, except that a machine with `~/.config/agent-safehouse` gets [`mac/claude-md-staging.md`](mac/claude-md-staging.md) |

Edit the `CLAUDE.md` sections here, then re-run `install.sh` to write the change into the live file.

## Quick start

1. Open a Rex tab at a project's root, start `claude`, and type `/start_rex_lead`.
2. The first time, the project has no `.rex/`, so the session runs the `rex-team` skill: it reads the project, proposes a lead name, a 2 to 4 letter prefix, roles and teams, and writes `.rex/` once you agree.
3. It then becomes the lead: it labels its tab and pane `<project>-lead`, moves the tab into a Rex session named after the project, and tells you what is open.
4. Ask it for work. It opens a tab per team (`<prefix>-<team>`) and starts each member in its own pane (`<prefix>-<team>-<role>`) as `safe claude --dangerously-skip-permissions "<brief>"`. Members report back with `rex-tell`; the lead verifies, closes them, and reports to you.
5. When you stop, the lead writes `.rex/handoffs/lead.md`. Next time, `/start_rex_lead` in the same project picks up from it.

The naming standard and the `.rex/` layout are in [`skills/rex-team/SKILL.md`](skills/rex-team/SKILL.md). How a lead works is in [`skills/rex-team/LEAD-PROTOCOL.md`](skills/rex-team/LEAD-PROTOCOL.md).

## The sandbox launcher

Rex starts programs outside any sandbox, and members run with Claude's permission prompts off, so the standard starts every member through a launcher: `safe claude ...`. The sandbox is the members' only guard. `safe` is yours to provide, for whichever sandbox you use. It must:

- be an **executable** named `safe` on `PATH` (Rex runs it directly, so a shell function or alias is invisible to it);
- run its arguments inside your sandbox;
- pass these variables through: `REX_BLOCK REX_SESSION REX_CLIENT REX_SERVER REX_RUNTIME_DIR REX_BIN_DIR REX_CONFIG REX_TERM`. Without `REX_BLOCK` a sandboxed agent can't tell which pane it is in;
- let the agent read and run `rex` and `rex-tell`, and connect to Rex's server socket (the path is in `REX_SERVER`).

`./install.sh --check`, run from an unsandboxed shell in a Rex pane, tests all of that.

Know what the last point means: **an agent that can reach Rex's socket can start a program outside the sandbox** with `rex run`. Members need the socket to report, so the standard accepts this. Treat the sandbox as a guard against accidents, not against an agent set on getting out.

[`mac/`](mac/README.md) is a worked example for macOS with [Agent Safehouse](https://github.com/eugene1g/agent-safehouse): scripts that write `safe`, add the Rex grant, and set up an unsandboxed `staging` agent that owns the sandbox policy. It is one person's setup; read it before you run it. On other systems, write the equivalent for your sandbox.

To use another launcher name, change `command` in a project's `.rex/roster.toml`; the template and the installer's check assume `safe`.

## Known limits

As of Rex 1.0.1:

- A report types into the lead's input box, so it can collide with what you are typing and can arrive late. It carries no receipt, and its tag can be forged by anything able to type into the pane; the protocol has the lead check the sender's block ID and read status itself.
- Rex does not keep pane labels unique. The project slug and prefix keep names apart, and the lead checks a name is free before using it.
- Nothing in Rex closes a member when its lead ends. The lead's sweep, on start and before it stops, is the only cleanup.
- Rex's session restore does not bring members back. A member's resume record is the full `safe claude …` command, which no trust rule covers, so after a Rex server restart its pane returns as a plain shell with the member's label. The lead restarts it through `safe`. (A `resume.trust` rule for `safe` in `~/.config/rex/init.lua` would change this; a Claude started without `safe` would be resumed without it.)
- Inside a sandbox that lacks the grant above, an agent gets no `REX_BLOCK` and `sh`/`bash` scripts may not find `rex` on `PATH`. `rex-tell` and `install.sh` fall back to `$REX_BIN_DIR/rex`.
- Not yet tried: Codex members and remote hosts.

## What is here

| Path | What |
|---|---|
| `skills/start_rex_lead/` | `/start_rex_lead`: become the lead the current project defines. Sets a team up, or migrates one, first if needed. |
| `skills/rex-team/SKILL.md` | `/rex-team`: give a project a team, with the naming standard. |
| `skills/rex-team/LEAD-PROTOCOL.md` | How every lead works with `rex`: take its name, open teams in tabs, shut members down early, hand off. |
| `skills/rex-team/templates/` | Files a new `.rex/` is written from. |
| `skills/rex-team/MIGRATION.md` | Moving a team from Herdr (`.herdr/`) to Rex (`.rex/`), with the command table. |
| `bin/rex-tell` | Sends one tagged message to another agent's pane and presses Enter. |
| `claude-md-section.md` | The `CLAUDE.md` section telling every agent it may be in Rex. |
| `install.sh` | The installer and checker. |
| `mac/` | Worked example: macOS with Agent Safehouse. The Rex sandbox grant and `safe`, the `claude` launcher split, a `staging` agent with its team and its `CLAUDE.md` section. Start at [`mac/README.md`](mac/README.md). |

## What does not travel with this repo

- **Each project's `.rex/`.** Commit it with the project when the repo is yours. In a repo other people commit to, keep it out of git (`.git/info/exclude`) unless the team is shared, and copy it by hand or re-run `/rex-team` on another machine.
- **Machine paths.** `cwd` in a project's `roster.toml` and team files is absolute; fix it if the home folder differs.
- **`~/.config/rex-team/install.env`** and any machine-specific staging section.
- **The sandbox** and anything else on the machine that messages a lead by name (cron jobs, watchers).

## Coming from Herdr

The standard began as a team standard for Herdr (`hc` / `herdr-app`), and this is its Rex version. The two install side by side: different skills (`/start_rex_lead`, `/rex-team`), a different project folder (`.rex/`), and their own `CLAUDE.md` sections. If you have never used Herdr, skip this section and [`MIGRATION.md`](skills/rex-team/MIGRATION.md); nothing else depends on them.

To move a machine's teams:

1. Run `install.sh --check` to see what is missing, then `install.sh`. If it says `sandbox -> Rex: NOT OK`, fix the sandbox grant (above; `mac/install-rex-grants.sh` for Agent Safehouse) before migrating any team: members can't report without it.
2. Migrate the `staging` team first, if the machine has one (`~/.config/agent-safehouse/.herdr/`): it owns the grants every other team will ask for. On a Mac with Agent Safehouse, [`mac/README.md`](mac/README.md#a-mac-that-already-runs-herdr) covers keeping it reachable from agents still in Herdr, and what to remove once Herdr is retired. Its lead must be in a Rex session labelled `staging` with its pane labelled `staging`, which is how agents find it.
3. For each project with a Herdr team, have its lead write `.herdr/handoffs/lead.md` and stop. (A Rex pane can still run `hc`, so the agent doing the migration can ask the old lead itself with `hc send`, then wait for the file and for the old lead to be idle.) Then open a Claude session in a Rex tab at the project root and run `/start_rex_lead`. It finds no `.rex/`, sees the `.herdr/` folder, and follows `MIGRATION.md` before it starts.
4. A project not yet moved keeps working in Herdr with `/start_lead_role`. When no team is left in Herdr, retire it.

How Rex differs from Herdr for a team:

| Herdr | Rex | What the standard does about it |
|---|---|---|
| space > tab > pane | session > window (tab) > block (pane) | each project gets its own session, labelled with the slug; the lead moves its tab there on start |
| unique names, plus `key=value` labels | one label per pane, not unique | the label is the member's name; the lead checks it is free and records block IDs |
| `$HC_TERMINAL_ID` | `$REX_BLOCK` | a full block ID is the address |
| members end with the lead | members keep running, also across an app restart | the lead's sweep on start and before stop is the only cleanup |
| `hc send`, reports arrive as `<hc>` input | `rex send` + `rex send-key enter`, wrapped by `rex-tell`; reports arrive as `<rex>` input | no receipt and a forgeable tag, so the lead checks the block ID and reads status itself |
| `hc get` status | `program_status` on the block | same states: `working`, `done`, `blocked`, `idle`, `error` |
| `hc wait --children any` | none | a status poll loop in the protocol |
