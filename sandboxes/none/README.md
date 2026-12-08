# Adapter: none

Members start as `claude --dangerously-skip-permissions "<task>"`, with no launcher. They run with your user's full rights and without permission prompts: a member can read, change and delete anything you can, and use any credential your shell can.

Choose it when the machine is itself the boundary (a throwaway VM, a dev container, a dedicated user account), or when you accept that exposure.

## Install

```sh
mkdir -p ~/.config/rex-team && echo 'SANDBOX=none' >> ~/.config/rex-team/install.env
./install.sh
```

New rosters are then written with `[defaults].sandbox = "none"` and no launcher in `command`. For an existing project, make those two edits in `.rex/roster.toml`.

## Check

`./install.sh --check | grep '^sandbox'` prints `sandbox: none` and `sandbox -> Rex: not needed`.

## What changes for a team

One thing: the lead says once, in its start report, that members run unsandboxed with the user's rights. Naming, tabs, briefs, reports, handoffs and cleanup are the same. Requests about sandbox denials never arise.

## Known gaps

- Nothing limits a member. A wrong `rm`, a prompt injection in a fetched page, or a confused agent acts with your rights.
- To get prompts back instead of a sandbox, remove `--dangerously-skip-permissions` from `command` in the roster. Members then stop at each approval (`blocked` in Rex), and the lead brings every one to you, so expect slow teams.
