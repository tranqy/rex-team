# Status, support and contributing

## Status

rex-team is one person's working setup, published as it is in case it is useful to others. It is used daily on a few machines (macOS and Linux) and changes when that use turns up a problem. It tracks one Rex version at a time (the README names it); a Rex update can break it until it catches up.

There is no support promise and no release schedule. It is not affiliated with Rex or its makers, with Anthropic, or with Agent Safehouse.

## Reporting a problem

Open an issue with:

- your Rex version (`rex version`), OS, and sandbox (or none);
- the output of `./install.sh --check`, run from a Rex pane;
- what the lead or member did and what you expected, with the commands it ran if you have them.

Leave out anything private: `install.sh --check` prints paths under your home folder.

A security problem (for example a way for a message to make a lead act without checking it): report it privately through the repository's "Report a vulnerability" button, not in a public issue.

## Changes

Small fixes are welcome as pull requests: a wrong command, a Rex behaviour that changed, a portability bug in a script.

For a change to the standard itself (names, the `.rex/` layout, a lead protocol rule), open an issue first. Every existing project's `.rex/` depends on those, so they change rarely and with a migration note.

Most readers of the skill files are agents. When you edit one:

- say what to do, in order, and how the agent knows a step is done;
- keep each rule in one place (`LEAD-PROTOCOL.md` for how a lead works, `SKILL.md` for the standard and setup);
- try the change with a real lead in a throwaway Rex session, and say in the pull request what you ran.

For another sandbox, add an adapter folder under `sandboxes/` ([`sandboxes/README.md`](sandboxes/README.md), "Write your own") rather than extending an existing one. An adapter is accepted when it says how it was checked against the contract.

By contributing you agree that your contribution is licensed under the repository's [licence](LICENSE).
