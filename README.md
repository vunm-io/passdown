# passdown

<p align="center">
  <img src="assets/hero.svg" alt="passdown — shift notes for your AI agents" width="100%">
</p>

<p align="center">
  <a href="LICENSE"><img src="https://img.shields.io/badge/license-MIT-blue.svg" alt="License: MIT"></a>
  <img src="https://img.shields.io/badge/status-v0%20dogfooding-orange.svg" alt="Status: v0 dogfooding">
  <img src="https://img.shields.io/badge/skills-4-2dd4bf.svg" alt="4 skills">
  <a href="https://github.com/vunm-io/passdown/actions/workflows/ci.yml"><img src="https://github.com/vunm-io/passdown/actions/workflows/ci.yml/badge.svg" alt="CI"></a>
</p>

<p align="center"><strong>Shift notes for your AI agents.</strong></p>

> Like a passdown log between work shifts: one session (or agent) writes down
> the state, the next one picks it up — cheaply, from small files, with any tool.

**Status: v0 — dogfooding.** APIs, file layouts, and skill contents will change.

## Why

Working with AI coding agents across long-running projects has three recurring
problems:

1. **Sessions grow too long.** Context bloats, tokens get expensive, and there
   is no natural stopping point to resume from.
2. **One vendor is not enough.** Some work belongs with another executor — a
   CLI agent, a subagent, a different model — for a reason you can name: the
   environment it needs, a measured strength, quota, or your own policy.
3. **Rules live in the wrong place.** Workspace-level conventions vanish when
   an agent opens a sub-repo, because project-level config follows the
   directory, not the user.

## Strengths

- **Workspace-agnostic** — skills install at user level and survive any `cwd` and sub-repo.
- **Multi-host** — the same skill core runs in Claude Code, Codex, and Kiro.
- **Multi-executor** — dispatch keeps work in the main session by default and
  delegates to a native subagent or an external CLI declared in `AGENTS.md`
  when there is a named reason to.
- **Survives interruptions** — every delegated attempt has a durable receipt
  before the worker starts, so a crashed session is recovered from files,
  never retried on a guess.
- **Cheap resume** — the next session reads small handoff files, not a giant transcript.
- **Composes, not replaces** — fits alongside superpowers, OpenSpec, and
  host-specific executor adapters.
- **Native distribution** — ships as both Claude Code and Codex plugins, plus
  a direct installer for supported user-level skill directories.

## How it works

<p align="center">
  <img src="assets/flow.svg" alt="inbox → intake → dispatch → handoff" width="100%">
</p>

passdown is four **workspace-agnostic skills** installed at user level, plus
conventions. Skills are the engine; each workspace's `AGENTS.md` is the config
(a `## passdown` section declares inbox/log locations, language, and available
executors). Nothing workspace-specific ever lives inside a skill — which is
also why the skills survive any `cwd` and any repo.

| Skill | What it does |
|---|---|
| `passdown-intake` | Turns raw notes from an inbox (dropped there by weak capture tools like chat apps) into properly planned work in the right repo |
| `passdown-dispatch` | Routes each task to the main session, an authorized native subagent, or an external CLI; records every delegated attempt and verifies its result before accepting it |
| `passdown-handoff` | Ends every session with a small handoff log: summary, next steps, open dispatch attempts, and the traps that live nowhere else |
| `passdown-pickup` | Starts the next shift: reads the latest handoff, plan state and any unresolved dispatch attempts, verifies them against the working tree, and briefs the session without changing anything |

**The dispatch gate.** `passdown-dispatch` is a *pre-execution gate*, not just
another skill: before a multi-task plan is executed — by the session itself or
by another plugin's executor, such as Superpowers `executing-plans` — every
pending task gets an explicit routing decision. The gate may route everything
to the main session; what it prevents is implementation starting with no
routing decision at all. Single, clearly scoped tasks requested directly by
the user are not hijacked, and native subagents still require explicit user
authorization. The consumer `AGENTS.md` template
([`templates/AGENTS.thin.md`](templates/AGENTS.thin.md)) states this invariant
so it holds in every workspace.

**Completion authority.** A delegated worker — an external CLI or a native
subagent — never accepts its own work. It receives one exact task, returns
its result, and leaves the plan file alone; only the host ticks the task,
after its own verification, and records `accepted` in the task's
`Dispatched:` line. Handoff never ticks unverified delegated work, and pickup
flags a delegated `[x]` that has no host verdict. Tasks the current session
does itself still mark complete as they go.

**How dispatch works.** Routing climbs a ladder — current session, then an
authorized native subagent, then an external executor — and the last step
needs a named reason (owner policy, a required environment, a measured
specialization, quota). Each delegated attempt gets a receipt in the
repository's `.git/passdown/attempts/` before the worker can start. A small
deterministic helper bundled with the skills (`passdown-attempt`, Bash + `jq`)
writes it and enforces the protocol: it refuses a second writer on a
repository while an earlier one may still be running, and it never treats
silence or a bare process exit as proof that a worker stopped. The worker
ends with a small JSON result; the host inspects the actual changes, runs its
own checks, persists the verdict, and only then ticks the task
(`Dispatched: … — accepted; verified: …; attempt: <id>`). When a session dies
mid-dispatch, the next one sees each unfinished attempt with a recovery class
and reconciles it in the open. How to drive a given executor — flags, result
extraction, cancel signal, which stop evidence is safe — lives in versioned
executor cards whose capabilities are measured, not copied from docs.

**Planning is pluggable.** Plans can be plain markdown files (see
[`templates/plan.md`](templates/plan.md)) with `[dispatch: external-ok]` /
`[dispatch: main]` tags, or [OpenSpec](https://github.com/Fission-AI/openspec)
changes using the bundled `passdown` schema. Neither OpenSpec nor
[superpowers](https://github.com/obra/superpowers) is required — see
[`docs/INTEGRATIONS.md`](docs/INTEGRATIONS.md) for the standalone and combined
workflows.

**Host vs. executor.** passdown can run as the orchestrator in Claude Code,
Codex, or Kiro. An executor is a separate target selected by
`passdown-dispatch`. Codex may be an external executor when passdown runs on a
different host; when Codex is already the host, `codex` is a self-target and is
skipped in favor of the current session or an explicitly authorized native
subagent.

## Support matrix

| Tool | Role | Status | Install / integration |
|---|---|---|---|
| **Claude Code** | Primary host — runs the four skills as a plugin | Supported | Plugin marketplace (`claude plugin marketplace add` / `install`) — see [Install](#install) |
| **Codex** | Host — runs the same four skills as a native plugin; may also be an external executor from another host | Supported | Codex marketplace (`codex plugin marketplace add` / `add`) or `./install.sh --host codex` |
| **Kiro** | Secondary host — user-level skill dir, same skills | Supported | `git clone` + `./install.sh --host kiro` |
| **Antigravity** | Dispatch executor candidate (`agy` CLI) | Not a host; no executor card yet, so not eligible for delegated dispatch in v0.5 | Measure and write a card first (`docs/EXECUTOR_SETUP.md`), then configure it under `executors` in the consumer repo's `AGENTS.md` |

Shipped executor cards, each measured through the real attempt lifecycle
(`docs/evidence/`):

| Card | Maintenance |
|---|---|
| `claude-code` (Claude Code CLI) | Maintained: the maintainer uses it and re-measures it when it drifts |
| `kiro-cli` | Maintained |
| `codex` (codex-cli) | Measured once (E-CODEX-1, codex-cli 0.157.0); not re-measured by the maintainer. Contributions that re-measure it are welcome |

"Maintained" is a promise about these cards only. passdown's core names no
vendor, so any tool can be used once it has a card: see
[Where a rule belongs](CONTRIBUTING.md#where-a-rule-belongs-core-card-or-policy). An executor without a usable card is not eligible for delegation:
its tasks stay with the host, or stay pending when the owner's policy requires
that executor.

passdown composes with, and does not replace — all of these are **optional**:

- [superpowers](https://github.com/obra/superpowers) — process discipline
  (TDD, debugging, planning etiquette); its plan executor must still pass
  through the passdown dispatch gate
- [OpenSpec](https://github.com/Fission-AI/openspec) — planning artifacts
  (living specs, change deltas, task lists whose state lives in files, not in
  sessions); without it, use the standalone markdown plan template
- [codex-plugin-cc](https://github.com/openai/codex-plugin-cc) — an optional
  Claude Code → Codex executor adapter

See [`docs/INTEGRATIONS.md`](docs/INTEGRATIONS.md) for how each combination is
expected to behave.

## Install

Delegated dispatch needs `jq` ≥ 1.6 (≥ 1.7 on Windows) next to Git and Bash.
macOS ships it; on Linux use the package manager; on Windows install Git for
Windows and `winget install jqlang.jq`. Without `jq`, dispatch keeps every task
in the main session. `scripts/doctor.sh` checks for it.

**As a Claude Code plugin (recommended):**

```bash
claude plugin marketplace add vunm-io/passdown
claude plugin install passdown@passdown
```

Or in the desktop app: Plugins → Add marketplace → "Add from a repository".
The plugin (and its skills) then shows up under Personal plugins, like any
marketplace plugin.

Once installed, the four skills load under the `passdown` plugin namespace.
They can trigger automatically on their descriptions — best-effort, not
guaranteed, which is why the consumer `AGENTS.md` invariant and explicit
invocation exist — and you can invoke them directly:

- `/passdown:passdown-intake`
- `/passdown:passdown-dispatch`
- `/passdown:passdown-handoff`
- `/passdown:passdown-pickup`

**As a Codex plugin (recommended):**

```bash
codex plugin marketplace add vunm-io/passdown
codex plugin add passdown@passdown
```

Restart Codex or open a new thread after installation. The skills appear under
the `passdown` plugin namespace and can trigger from their descriptions or be
selected explicitly from the skill/plugin picker.

**Direct user-level install:**

```bash
# HTTPS (recommended for public users):
git clone https://github.com/vunm-io/passdown.git && cd passdown
# or SSH, if you have a key set up (handy for maintainers):
# git clone git@github.com:vunm-io/passdown.git && cd passdown
./install.sh --host claude
./install.sh --host codex
./install.sh --host kiro
```

If you do not use OpenSpec, add `--skills-only` to skip the optional OpenSpec
schema files:

```bash
./install.sh --host claude --skills-only
```

Pick **one channel per host**: plugin or direct install, never both. Duplicate
channels expose namespaced and unnamespaced copies of the same skill and can
leave different versions active. Remove the direct `passdown-*` directories
from that host's user skill directory before switching to its plugin channel.

Running `./install.sh` without `--host` preserves the legacy behavior: Claude
Code, Kiro when `~/.kiro` already exists, and the user-level OpenSpec schema.
For new installations, prefer an explicit host.

Antigravity remains executor-only, and needs a measured card before passdown
delegates to it. Configure external executors under `executors` in the
consumer workspace's `AGENTS.md`.

Then add a `## passdown` section to your workspace's `AGENTS.md` (see
`templates/AGENTS.thin.md` for a starting point).

## Upgrading from v0.4

v0.5 records every delegated attempt in a receipt and accepts delegated work
only after a persisted host verdict. Existing workspaces keep working without
edits:

| Area | v0.4 | v0.5 | What to do |
|---|---|---|---|
| Plan `Dispatched:` line | `— accepted; verified: <check>` | same, plus `; attempt: <id>` | Nothing. Old lines still count as accepted for a task that has no receipt. |
| Plan checkbox | Host ticks after verification | Host ticks after a **persisted** verdict and a matching artifact digest | Nothing. |
| `executors:` | Ordered cheapest first | Executors that are available; the order is not a cost ranking | Nothing; existing values keep working. |
| New config keys | — | `attempt_dir`, `worktree_dir`, `executor_refs`, `concurrency_profiles`, all optional | Nothing; the defaults need no edits. |
| Executor notes in `AGENTS.md` | Free-text vetoes | Still read as vetoes; measured capabilities live in executor cards | Optionally move measured facts into workspace cards. |
| A silent worker | About 10 minutes without a signal meant failure | Silence means the budget is spent: cancel request, and the stop stays `unknown` until there is evidence | Nothing; old logs are unaffected. |
| "Fails twice, escalate" | Kept | Kept, counted per task across attempts | — |
| Handoff frontmatter | `status`, `branch`, `agent`, `plan` | plus optional `open_attempts` | Nothing; pickup handles its absence. |
| Runtime | Bash, Git | plus `jq` ≥ 1.6 for delegated dispatch, pickup and handoff attempt features | Install `jq`; `scripts/doctor.sh` checks it. |

Dispatches that were in flight when you upgrade have no receipts. Pickup
reports them as v0.4 did (an unconfirmed or inconsistent `[x]`); passdown
never back-fills receipts for past work. In a team, upgrade every host before
dispatching: a v0.4 host cannot see v0.5's unresolved attempts.

**Executor names.** The Claude Code card is `claude-code`, not `claude` (a
`claude.md` file collides with `CLAUDE.md` on case-insensitive file systems).
List it as `claude-code` under `executors`.

**The cost of v0.5: a person confirms every delegated stop on macOS.** No
shipped executor gives safe machine evidence that a worker has stopped: the
Claude Code and Codex tool shells run in their own process groups and survive
`SIGKILL`. For kiro-cli, nothing shows that its descendants stay in place,
since a model with a trusted shell could start a detached process. So each
delegated attempt ends with the owner confirming, from the process listing,
that nothing of the worker remains. On Linux or Windows a host that launches
the worker in a containment scope (`systemd-run --user --scope`, a cgroup, a
job object) gets machine evidence instead; macOS has no such scope in v0.5.
passdown keeps this rule rather than trust a bare process exit: an
unconfirmed stop could leave a second writer in your repository. Work kept in
the current session (`main`) needs no attestation. The release gate that
proved this protocol on a real host is recorded in
[`docs/evidence/v0.5.0/`](docs/evidence/v0.5.0/README.md).

## Layout

```
plugins/passdown/skills/   # the four skills (English, workspace-agnostic)
plugins/passdown/.codex-plugin/ # native Codex plugin manifest
.agents/plugins/marketplace.json # native Codex marketplace
schemas/passdown/          # OpenSpec workflow schema customizations (optional)
templates/AGENTS.thin.md   # thin AGENTS.md template for sub-repos
templates/plan.md          # standalone markdown plan template (no OpenSpec)
assets/                    # README hero + flow SVGs
install.sh                 # host-selectable user installer + repo-local schema copy
scripts/check-version.sh   # VERSION/manifest/tag agreement
scripts/doctor.sh          # install-channel hygiene: one channel per host, no drift
scripts/validate-plugin.sh   # strict manifest validation (bash)
scripts/validate-plugin.ps1  # same, for Windows PowerShell (Git Bash/WSL path issues)
examples/basic-workspace/  # a worked example: inbox note, OpenSpec change, session log
docs/SMOKE_TEST.md         # manual verification checklist for install + skills
docs/INTEGRATIONS.md       # standalone, OpenSpec, and Superpowers workflows
docs/EXECUTOR_SETUP.md     # measuring and writing an executor card
docs/evidence/             # recorded measurements behind the shipped executor cards
docs/GITHUB_SETTINGS.md    # required merge methods and main ruleset
```

See [`examples/basic-workspace/`](examples/basic-workspace/) for what an
inbox note, a completed `passdown`-schema OpenSpec change, and a session log
actually look like end to end. See [`docs/SMOKE_TEST.md`](docs/SMOKE_TEST.md)
before shipping any change to `install.sh`, the plugin manifests, or the
schema.

## Distribution status

- **GitHub-hosted Claude Code marketplace** — supported.
- **GitHub-hosted Codex marketplace** — supported.
- **Community directories** — optional after public smoke testing.

See [`docs/RELEASE.md`](docs/RELEASE.md) for the recurring release checklist.

## License

MIT
