# Optional pattern: an escalation agent (`staging`)

A sandboxed agent that hits a denial (`Operation not permitted`, a missing path, a blocked socket) cannot fix it: the policy is outside its reach, on purpose. The default is that it **asks the user**, who changes the sandbox or says no. That needs no setup, and it is what a lead does unless the machine says otherwise (`LEAD-PROTOCOL.md`, "The user's decisions").

An **escalation agent** takes that job over. It is one long-lived lead, by convention named `staging`, that owns the machine's sandbox policy: other agents send it permission requests, it works out the smallest grant, applies and verifies it, logs it, and replies. The user still approves what matters, but once, with the investigation done.

## When you want one

- Several projects' agents run sandboxed on the machine, and denials are frequent enough that relaying them by hand is a chore.
- You want every change to the sandbox made the same way and written to one log.

Skip it with the `none` adapter (no denials), with one or two projects, or when you would rather make each sandbox change yourself.

## What it takes

1. **A project folder that holds the sandbox policy**, with a `.rex/` team whose `[lead].name` is `staging` and whose session label is `staging`, so any agent can find its pane by that label.
2. **A way for it to change the policy.** Either it runs outside the sandbox in prompting mode (permission prompts are then its only guard), or it stays sandboxed and types into a plain helper shell that it opens outside. Either way it widens other agents' access, so its brief makes the user's yes a condition for anything beyond a narrow, verified grant.
3. **A `CLAUDE.md` section** telling every agent on the machine what a denial looks like, how to reach `staging` with `rex-tell`, and to fall back to the user when it is not running.

## How a machine points at it

The section in point 3 is the pointer. Install it with the standard:

```sh
echo 'STAGING_MD=<path to your section file>' >> ~/.config/rex-team/install.env
./install.sh
```

`STAGING_MD=none` (or leaving it out) installs no section, and agents ask the user. The `agent-safehouse` adapter sets it for you when `~/.config/agent-safehouse` exists. A project that wants its own route writes it in its own `CLAUDE.md` instead.

## A worked example

[`../mac/`](../mac/README.md) has all three parts for Agent Safehouse: the team (`staging-team/`, installed by `install-staging-team.sh`), the launcher split that leaves the staging folder unsandboxed (`configure-claude-wrapper.sh`), and the section (`claude-md-staging.md`). Copy the section and the lead brief and change the paths for another sandbox.
