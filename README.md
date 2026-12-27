# Lid guard

[![version](https://badgen.net/github/tag/duckysmacky/lid-guard-plugin?label=version&color=blue)](https://github.com/duckysmacky/lid-guard-plugin/releases/latest)

> Keeps a Linux laptop awake with the lid closed while an AI coding agent works, using a systemd-logind inhibitor lock. Modes: off, task, session.

Plugin with hooks for Claude Code, Codex and Antigravity, skill + script for any other agent.

## Skills

| Skill | What it does |
| --- | --- |
| `lid-guard` | Shows or sets the lid guard mode. |

### Usage

*In Codex the skill is invoked as `$lid-guard` instead of `/lid-guard`*

```
/lid-guard            # show the status
/lid-guard task       # or session, off
```

## Install

### Claude Code

Plugin: hooks plus the `/lid-guard` command.

```
claude plugin marketplace add duckysmacky/duckysmacky-plugin-marketplace
claude plugin install lid-guard@duckysmacky
```

The plugin also ships a dashboard mod (Claude Code only): one line above the prompt with the lock status (`● held` / `● idle` / `● off`) and clickable `off` `task` `session` toggles. Collapse it with the `[-]` at the right or ctrl+x ctrl+a. Codex and Antigravity do not get it.

### Codex

Plugin: hooks plus the `$lid-guard` skill

```
codex plugin marketplace add duckysmacky/duckysmacky-plugin-marketplace
codex plugin add lid-guard@duckysmacky
```

Trust the hooks once in `/hooks`, and again after any change to them.

### Antigravity

Plugin: hooks plus the skill. Antigravity does not support third-party marketplaces, so install straight from the repository:

```
agy plugin install https://github.com/duckysmacky/lid-guard-plugin
```

### Other agents

Skill plus script, installed with [`skills`](https://github.com/vercel-labs/skills):

```sh
npx skills add duckysmacky/lid-guard-plugin              # project install
npx skills add duckysmacky/lid-guard-plugin -g           # user-wide (~/.agents/skills/lid-guard for most agents)
npx skills add duckysmacky/lid-guard-plugin -a <agent>   # pick the agent
```

The script is installed inside the skill folder. Without hooks the agent cannot be trusted to call it at the right time, so the reliable way is a wrapper that holds the lock for the whole agent process:

```sh
~/.agents/skills/lid-guard/scripts/lid-guard.sh run -- <agent command>
```

- Add `--agent <name>` before `run` to keep the mode file in `~/.<name>/` instead of `~/.agents/`.
- Skill only (no hooks): use the `/lid-guard <mode>` skill. It will run `acquire` before long work and `release` after, on a best-effort basis.

## Modes

| Mode      | Behaviour                                                                                 |
|-----------|-------------------------------------------------------------------------------------------|
| `off`     | Does nothing.                                                                             |
| `task`    | Lock held while a prompt is being worked on, released when the agent stops.               |
| `session` | Lock taken on the first prompt and held until the agent exits. **Default.** You can prompt again with the lid closed. Battery drains while the lid stays closed. |

The mode is a one-word file that survives restarts:

| Agent             | File                               |
|-------------------|------------------------------------|
| Claude Code       | `~/.claude/lid-guard-mode`         |
| Codex             | `~/.codex/lid-guard-mode`          |
| Antigravity       | `~/.gemini/lid-guard-mode`         |
| other (default)   | `~/.agents/lid-guard-mode`         |
| `--agent <name>`  | `~/.<name>/lid-guard-mode`         |

`LID_GUARD_MODE=off|task|session` overrides the file.

## Requirements

- `systemd-inhibit` (without systemd the hooks are silent no-ops)
- `jq`

## Manual script

[`lid-guard.sh`](lid-guard.sh) in the repo root is a standalone script for turning the guard on and off by hand, independent of any agent or hook. It needs only `systemd-inhibit`.

You can use it without the agent plugin as a standalone script to prevent your laptop from sleeping.

```sh
./lid-guard.sh on       # keep the machine awake with the lid closed
./lid-guard.sh off      # back to normal
./lid-guard.sh status
```

It holds its own inhibitor and creates `~/.lid-guard` while on. It does not share state with the agent modes above.

## How it works

Hooks on Claude Code and Codex:

| Hook               | Action                                                                      |
|--------------------|-----------------------------------------------------------------------------|
| `UserPromptSubmit` | acquire a logind inhibitor (`sleep` + `handle-lid-switch`)                  |
| `PostToolUse`      | acquire again (no-op if the lock is fresh), so a mode switch mid-turn heals |
| `Stop`, `Interrupt`| release the lock in `task` mode, keep it in `session` mode                  |
| `SessionEnd`       | release the lock in every mode (exit, `/clear`, resume)                     |

Antigravity uses its own hooks (`hooks.json` in the repo root), which run the same script with `--agent gemini`.

- `task` locks are bounded leases (`LID_GUARD_LEASE_SECONDS`, default 1800), renewed on activity, so a missed `Stop` (Esc, crash) expires instead of leaking.
- `session` locks are tied to the agent process (`tail --pid`), so exiting or killing the agent releases them.
- One lock per session id, so parallel agents are independent.
- Switching to `off` or `task` releases existing locks right away.

Verify: `systemd-inhibit --list` shows `lid-guard`, or run `scripts/lid-guard.sh --agent claude status`.

## Script

```
skills/lid-guard/scripts/lid-guard.sh [--agent NAME] acquire | release [--on-stop] | set MODE | status [--json] | run -- CMD...
```

`acquire` and `release` print nothing on purpose: hook stdout can end up in the model context. `LID_GUARD_AGENT_PID` overrides which process a session lock follows.

## Notes

- Inhibitors only stop the *lid switch* and idle suspend. Turning the panel off on lid close is a compositor job
- In `task` mode, background subagents or long `run_in_background` jobs may outlive the turn's `Stop`, and the lock is released then. Use `session` mode for those.
- The dashboard mod is `hooks/register.tsx`, loaded through `modules` in `hooks/hooks.json` next to the command hooks.

