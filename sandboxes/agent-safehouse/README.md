# Adapter: agent-safehouse (macOS)

[Agent Safehouse](https://github.com/eugene1g/agent-safehouse) builds a `sandbox-exec` policy and runs a command under it. The launcher is `~/.local/bin/safe`, a short script that calls `safehouse` with the machine's policy.

The scripts and the full walkthrough are in [`../../mac/`](../../mac/README.md), kept at that path because installed machines and their staging teams refer to it. It is one owner's worked example: read the scripts before you run them.

## Install

Follow [`mac/README.md`](../../mac/README.md), "Steps". Step 3 alone meets the contract:

```sh
bash mac/install-rex-grants.sh --check    # what it would do
bash mac/install-rex-grants.sh            # writes `safe` if missing, passes REX_*, grants rex, rex-tell and the socket
```

The other steps set up the optional [escalation agent](../ESCALATION.md) (`staging`) that this setup uses. `install.sh` detects the adapter from the folder `~/.config/agent-safehouse`; no `install.env` line is needed.

## Check

`./install.sh --check | grep '^sandbox'` from an unsandboxed shell in a Rex pane, or `bash mac/install-rex-grants.sh --check`, which also verifies the grant in a new sandbox.

## Known gaps

- Safehouse passes no variable through unless it is named: `SAFEHOUSE_ENV_PASS` has no wildcard. When Rex adds a `REX_*` variable members need, add it to `NAMES` in `mac/install-rex-grants.sh` and re-run.
- The folder an agent is started in is read-write. Started from the home folder, an agent can write all of it.
- A grant takes effect only in sandboxes started after it.
- More, from use: [`mac/README.md`](../../mac/README.md), "What we learned".
