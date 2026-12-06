# rex-team

Aaron's standard for running agent teams in [Rex](https://www.superlogical.com/rex): every project gets one named lead, a roster in `.rex/`, and the same start command. This repo is the machine-level half; each project's `.rex/` folder is the other half.

It is the Rex version of [herdr-team](../herdr-team), which does the same for Herdr (`hc` / `herdr-app`). The two install side by side: different skills (`/start_rex_lead`, `/rex-team`), a different project folder (`.rex/`), and their own `CLAUDE.md` sections. [`MIGRATION.md`](skills/rex-team/MIGRATION.md) moves a project's team from `.herdr/` to `.rex/`.

Written against Rex 1.0.1 (API revision 31).

## Install on a machine

1. Install Rex and run `rex skill setup`. Rex installs and updates its own `rex` skill and hooks; the hook is what lets Claude report `working`, `done` and `blocked` to Rex, which leads rely on. Also `brew install jq`.
2. Set up the machine's sandbox launcher and its `staging` agent. The team standard relies on:
   - `~/.local/bin/safe`: an executable (not a shell function) that runs its argv in the machine's sandbox. Rex starts programs outside any sandbox, so leads start members as `safe claude ...`.
   - The sandbox passes `REX_BLOCK REX_SESSION REX_CLIENT REX_SERVER REX_RUNTIME_DIR REX_BIN_DIR REX_CONFIG REX_TERM` through and lets the agent connect to Rex's server socket. Without `REX_BLOCK` a sandboxed agent can't tell which pane it is in.

   On a Mac, [`mac/README.md`](mac/README.md) does both with scripts (`mac/install-rex-grants.sh` writes `safe` if needed and adds the Rex grant) and sets up `staging`. `install.sh --check`, run from a Rex pane, tests the result (`sandbox -> Rex: ok`).
3. Clone and install:

   ```sh
   git clone <this repo> ~/projects/rex-team
   ~/projects/rex-team/install.sh --check     # report only
   ~/projects/rex-team/install.sh             # install
   ```

Machines differ in two ways the installer has to know about. Put them in `~/.config/rex-team/install.env` (plain `KEY=value` lines, read as data) so a bare re-run does the right thing, or pass them as flags, which win:

| Setting | Flag | Use it when |
|---|---|---|
| `CLAUDE_MD=<file>` | `--claude-md FILE` | `~/.claude/CLAUDE.md` is a copy of a file kept elsewhere (e.g. a setup repo). The sections are written to that source; the installer says when the live copy differs, and you copy it the way that machine does |
| `STAGING_MD=<file>` or `none` | `--staging-md FILE\|none` | `claude-md-staging.md` describes the Mac's Safehouse `staging` agent. Another machine keeps its own section (it replaces the `## ` section with the same heading), or skips it |

`install.sh` is safe to re-run. It does four things:

- reports whether `rex`, the `rex` skill, `jq` and `safe` are present, and, from a Rex pane, whether a sandboxed agent sees its pane and reaches Rex;
- links `rex-team` and `start_rex_lead` into `~/.claude/skills/`, and `~/.agents/skills/` if it exists (as symlinks, so `git pull` updates them);
- links `bin/rex-tell` into `~/.local/bin/`;
- writes the two `CLAUDE.md` sections into `~/.claude/CLAUDE.md` (or `CLAUDE_MD`), replacing older versions of those sections. It leaves the Herdr sections alone.

## Moving a machine's teams from Herdr

1. Run `install.sh --check` to see what is missing, then `install.sh`. If it says `sandbox -> Rex: NOT OK`, run `mac/install-rex-grants.sh` (on a Mac) before migrating any team: members can't report without it.
2. Migrate the `staging` team first, if the machine has one (`~/.config/agent-safehouse/.herdr/`): it owns the grants every other team will ask for. Its lead must be in a Rex session labelled `staging` with its pane labelled `staging`, which is how agents find it.
3. For each project with a Herdr team, have its lead write `.herdr/handoffs/lead.md` and stop. (A Rex pane can still run `hc`, so the agent doing the migration can ask the old lead itself with `hc send`, then wait for the file and for the old lead to be idle.) Then open a Claude session in a Rex tab at the project root and run `/start_rex_lead`. It finds no `.rex/`, sees the `.herdr/` folder, and follows `MIGRATION.md` before it starts.
4. A project not yet moved keeps working in Herdr with `/start_lead_role`. When no team is left in Herdr, retire it the way herdr-team's README describes.

## How Rex differs from Herdr for a team

| Herdr | Rex | What the standard does about it |
|---|---|---|
| space > tab > pane | session > window (tab) > block (pane) | each project gets its own session, labelled with the slug; the lead moves its tab there on start |
| unique names, plus `key=value` labels | one label per pane, not unique | the label is the member's name; the lead checks it is free and records block IDs |
| `$HC_TERMINAL_ID` | `$REX_BLOCK` | a full block ID is the address |
| members end with the lead | members keep running, also across an app restart | the lead's sweep on start and before stop is the only cleanup |
| `hc send`, reports arrive as `<hc>` input | `rex send` + `rex send-key enter`, wrapped by `rex-tell`; reports arrive as `<rex>` input | no receipt and a forgeable tag, so the lead checks the block ID and reads status itself |
| `hc get` status | `program_status` on the block | same states: `working`, `done`, `blocked`, `idle`, `error` |
| `hc wait --children any` | none | a status poll loop in the protocol |

Known limits, as of Rex 1.0.1:

- A report types into the lead's input box, so it can collide with what Aaron is typing and can arrive late.
- Inside Agent Safehouse without the Rex grant, a sandboxed agent gets no `REX_BLOCK` and `sh`/`bash` scripts can't find `rex` on `PATH`. `mac/install-rex-grants.sh` fixes both; it applies to sandboxes started after it runs. `rex-tell` and `install.sh` keep their fallback to `$REX_BIN_DIR/rex` for older sandboxes and other machines.
- Rex's session restore does not bring members back. A member's resume record is the full `safe claude …` command, which no trust rule covers, so after a Rex server restart its pane returns as a plain shell with the member's label. The lead restarts it through `safe`. (A `resume.trust` rule for `safe` in `~/.config/rex/init.lua` would change this; a Claude started without `safe` would be resumed without it.)
- Not yet tried: Codex members and remote hosts.

## What is here

| Path | What |
|---|---|
| `skills/start_rex_lead/` | `/start_rex_lead`: become the lead the current project defines. Sets a team up, or migrates one, first if needed. |
| `skills/rex-team/SKILL.md` | `/rex-team`: give a project a team, with the naming standard. |
| `skills/rex-team/LEAD-PROTOCOL.md` | How every lead works with `rex`: take its name, open teams in tabs, shut members down early, hand off. |
| `skills/rex-team/MIGRATION.md` | Moving a team from Herdr (`.herdr/`) to Rex (`.rex/`), with the command table. |
| `skills/rex-team/templates/` | Files a new `.rex/` is written from. |
| `bin/rex-tell` | Sends one tagged message to another agent's pane and presses Enter. |
| `mac/` | Mac machine setup, with scripts: the Rex sandbox grant and `safe`, the `claude` launcher split, the `staging` team template. Start at [`mac/README.md`](mac/README.md). |
| `claude-md-section.md` | The `CLAUDE.md` section telling every agent it may be in Rex. |
| `claude-md-staging.md` | The Mac's `CLAUDE.md` section on reaching the `staging` agent from Rex. Other machines point `STAGING_MD` at their own. |

Edit the `CLAUDE.md` sections here, then re-run `install.sh` to write the change into the live file.

## What does not travel with this repo

- **Each project's `.rex/`.** In Aaron's own repos it is committed with the project. In shared repos it is kept out of git (`.git/info/exclude`), so copy it by hand or re-run `/rex-team` there.
- **Machine paths.** `cwd` in a project's `roster.toml` and team files is absolute; fix it if the home folder differs.
- **`~/.config/rex-team/install.env`** and any machine-specific staging section; keep them in that machine's setup repo.
- **Other machine setup the skills mention:** Hermes watches. On a Mac, the `staging` agent, `safe` and the Rex grant come from `mac/`; elsewhere, set up the equivalent by hand.
