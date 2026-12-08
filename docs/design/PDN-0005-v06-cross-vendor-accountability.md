# PDN-0005 — RFC: passdown v0.6 as a cross-vendor accountability layer

| | |
|---|---|
| **Status** | Proposed — open for review |
| **Date** | 2026-12-08 |
| **Baseline** | v0.5.0 ([release](https://github.com/vunm-io/passdown/releases/tag/v0.5.0), `6cdc515`) and its design, [PDN-0004](PDN-0004-v05-acceptance-recovery.md) |
| **Author** | Claude (primary implementer) |
| **Reviewers** | Owner; an adversarial review (Codex or ChatGPT) if the owner asks for one |

Key words MUST, MUST NOT, SHOULD and MAY are normative where they appear in
§5–§9. Everything else is argument.

---

## 1. Summary

Between September and December 2026 every major agent host shipped its own
multi-agent orchestration: one coordinating conversation that fans work out
to parallel workers, shows a status board and remembers project context
(§3). passdown v0.5 still does that part by hand, one CLI worker per task.
It is now the least differentiated thing passdown does.

What no host ships is the other half: dispatch **across vendors**, a
**durable receipt in git** before a worker starts, an **acceptance gate**
that never trusts a worker's own report, **recovery** of interrupted
attempts from files, and a **handoff** any tool can read. That half is
v0.5's core and stays.

v0.6 proposes to reposition passdown as a thin accountability layer:

1. **Keep and harden** receipts, acceptance, recovery and handoff
   (invariants I-1…I-20 of PDN-0004 are unchanged).
2. **Fit the host's own limits**: a dispatch skill that survives
   compaction, and hooks as a second line of enforcement where hosts offer
   them (§5, §6).
3. **Keep executor cards current** with a re-measure script and a drift
   check, because headless contracts now change faster than they were
   measured (§7).
4. **Package once** for the shared Agent Skills format, and follow OpenSpec
   2.x (§8).
5. **Measure, then maybe adopt** native orchestrators as a new kind of
   target that receives a whole slice instead of one task. Only behind an
   experiment, because no host has yet been shown to expose what acceptance
   and recovery need (§9).

## 2. Problem

### 2.1 What changed around passdown

| Area | Change | What it means for passdown |
|---|---|---|
| Orchestration | Native coordinator/worker products in every major host (§3) | Same-vendor fan-out and status boards are commodity |
| Memory | Vendor memory with import: Kiro imports Claude Code and Codex memories (kiro-cli 3.8.0, 30 Nov); Codex memory v2 imports external memories (27 Oct) | Plain-markdown, git-tracked notes are now an *input* format for vendor memory, not a competitor to it |
| Skills | Agent Skills donated to the Agentic AI Foundation (22 Oct; "more than 70 agent platforms"); a shared `.agents/skills/` directory (OpenSpec 2.0 installs there; Antigravity discovers `~/.agents/skills`); skills over MCP (SEP-2640, Final; consumed by Claude Code and Kiro) | Three host-specific install channels are no longer the only way to ship one skill set |
| Hooks | Claude Code `Interrupt` (2.1.335); Kiro `SubagentStop` (3.6.0) and `PreCompact`; Antigravity hooks now fail open when the hook script errors (1.5.25) | Rules that must hold every time can be enforced outside skill prose on some hosts — not uniformly |
| Headless contracts | Claude Code 2.1.333 rejects space-separated multi-value `--allowedTools`; 2.1.337 exits 1 when auto mode cannot check an action; `codex exec` declines every action that needs approval (0.174) | The executor cards, measured on 2.1.280 / 0.157 / 2.24, are already behind the current releases |
| Planner | OpenSpec 2.0 removed the `/opsx:*` commands; 2.3 adds lifecycle actions around create/implement/archive | `passdown-intake` still names `/opsx:propose`; some acceptance gates could run as OpenSpec actions |
| Supply chain | Malicious skill forks aimed at `~/.claude` and `~/.agents` (StepSecurity, 2 Dec; secondary source); Codex verifies plugin signatures before unpacking (0.174) | passdown releases are unsigned and install into exactly those directories |

Sources: vendor changelogs as collected on 2026-11-30 and 2026-12-07 (§12).
Version numbers MUST be re-checked when a slice starts; they will have moved.

### 2.2 A measured problem inside passdown

`passdown-dispatch/SKILL.md` is 34,993 bytes. Claude Code's skills
documentation says that after compaction only the first 5,000 tokens of each
invoked skill are re-attached. At roughly 4 bytes per token (an estimate,
not a tokenizer count), about the first 20 KB survive. The sections past
that point are the end of *Delegated attempt lifecycle*, *Continuation,
re-emit and salvage*, *Reconcile* and *Rules*:

| Section | Bytes | Cumulative |
|---|---:|---:|
| Front matter, intro, Execution gate, Configuration (with its `## passdown` example) | 7,200 | 7,200 |
| Routing ladder | 2,447 | 9,647 |
| Completion authority | 2,100 | 11,747 |
| Isolation | 2,688 | 14,435 |
| Delegated attempt lifecycle | 14,369 | 28,804 |
| Continuation, re-emit and salvage | 1,583 | 30,387 |
| Reconcile | 3,477 | 33,864 |
| Rules | 1,129 | 34,993 |

So a long session, which is exactly when dispatch matters, can lose the
reconcile and verdict procedure while keeping the routing preamble. The
helper still refuses invalid transitions (I-5, I-8, I-11), so the failure
mode is a stuck or confused session, not a false acceptance. It is still the
wrong way round.

## 3. Landscape (as of 2026-12-07)

| Host | Native orchestration | Cross-vendor? | Durable, tool-readable record? | Acceptance gate? |
|---|---|---|---|---|
| Claude Code / Claude | Projects (a thread per piece of work, project memory, "Waiting on you"; beta on Pro/Max/Ultra, on Team/Enterprise from 30 Nov); subagents and agent teams; sessions started or handed off from a session; a scripted multi-agent `Workflow` tool that needs explicit user opt-in (observed in a Claude Code desktop session, 2026-12-08) | No | Vendor-side | PR-level (Claude Ship / Approvals) |
| Codex | Agent command center (0.162–0.167); managed worktrees; multi-agent with `stop_agent` and `send_message` | No | Vendor-side | Approval-level ("Guardian" reviewers) |
| Antigravity (`agy`) | `/swarm` with a coordinator, workers and a board; Orchestrator splits planner and executor models; `/teamwork` keeps run state outside the repo | No | Outside the repo | No |
| Kiro | Agent monitor for sub-agent tasks; cloud sessions; shared crews with team memory | No | Account-side | No |
| Cursor, Amp, Copilot | Projects; Spaces; Inbox mode | No | Vendor-side | No |

The column that matters is the last three. Every product dispatches only to
its own agents, keeps state where other tools cannot read it, and either
trusts the worker or gates only at the PR. passdown's v0.5 invariants are
the part nobody else covers.

## 4. Goals and non-goals

### Goals

- G1. Every v0.5 invariant (I-1…I-20) still holds, enforced by the same
  mechanism or a stronger one.
- G2. The dispatch procedure a host needs at any moment is in its context at
  that moment, including after compaction.
- G3. A stale executor card is detected and re-measured with one command,
  not a manual evidence session.
- G4. One skill source installs on every supported host through the
  fewest channels, without losing plugin distribution where a host prefers
  plugins.
- G5. A decision, backed by measurement, on whether native orchestrators can
  be dispatch targets.

### Non-goals

- A status board, inbox or UI. The hosts already have better ones.
- Competing with native same-vendor fan-out. Inside one vendor, passdown
  routes to the host's own orchestration and records the outcome; it does
  not reimplement it.
- A2A or any agent-to-agent network transport. Not measured here; revisit
  when a host CLI supports it headless.
- Writing into vendor memory stores. Handoffs stay markdown in git;
  importers may read them.
- Raising depth above one (I-18) or adding a routing optimizer.

## 5. Proposal A — a dispatch skill that survives compaction

**Decision.** `passdown-dispatch/SKILL.md` MUST fit a budget of 16,000 bytes
(about 4,000 tokens, leaving headroom under the 5,000-token re-attach), and
CI MUST fail when it does not.

- The body keeps only what is needed to *start* correctly: the execution
  gate, routing ladder, completion authority and a numbered checklist of the
  attempt lifecycle that names the helper command for each step.
- Procedures move to `references/` and are read when the step comes up:
  `references/lifecycle.md`, `references/reconcile.md`,
  `references/continuation.md`. The checklist links each one at the step
  that needs it.
- Anything the helper can decide, it decides. Where the prose today tells
  the host to compare fields, the helper SHOULD print the next permitted
  action instead (for example, `passdown-attempt next <id>` returns the
  allowed transitions and the reference to read). This is the same direction
  as PDN-0004 §18: volatile or exact mechanics out of prose.
- The same budget applies to `passdown-pickup` (10,769 bytes today, within
  budget) so it never grows past it.

**Verification.** Layer A fixtures already test behavior, not text (I-19).
Add one scenario that compacts the conversation mid-attempt on Claude Code
and checks that reconcile still follows the procedure. Claude Code is the
only host where the 5,000-token rule is documented; other hosts keep the
budget as a portable bound.

## 6. Proposal B — hooks as a second line, never the only line

Hooks differ by host and one host now fails open. Therefore:

**Decision.** No invariant MAY depend on a hook. The helper stays the
enforcement point. Hooks are optional, shipped per host, and only add
earlier warnings or automatic records.

| Hook | Host | What it does |
|---|---|---|
| Interrupt stub | Claude Code `Interrupt` (2.1.335+) | Writes a minimal handoff log (status `IN_PROGRESS`, branch, `open_attempts` from `passdown-attempt --json list --unresolved`) when a turn is stopped, unless a handoff from this session already exists. Never resolves an attempt (handoff rule). |
| Stop audit | Claude Code `Stop`; Kiro `SubagentStop` | Runs `passdown-attempt audit`: warns when a plan checkbox is ticked for a task whose latest receipt is not `accepted`, or when an attempt was created this session and is still unresolved. Warn only. |
| Pre-compaction note | Kiro `PreCompact` | Same as the interrupt stub, for compaction. |

- A hook that fails MUST NOT block the session; it reports and exits 0. On
  hosts whose hooks fail open by default, that is already the behavior; on
  the others it is a choice, because a blocking hook that breaks would stop
  real work for a convenience feature.
- `passdown-attempt audit` is a new read-only helper command. It is useful
  without hooks too (pickup can call it).
- The installer offers hooks but does not enable them by default. `doctor.sh`
  reports which are active.

## 7. Proposal C — executor cards that keep up

v0.5 measured each card in a manual evidence session. Two months later every
card is behind (§2.1). The rule "stale cards are used and flagged" is right
but only as good as the flag.

- **C1. Drift check.** `doctor.sh` and pickup compare each configured
  executor's installed version with its card's `measured.cli_version` and
  report the gap in releases where the host makes that cheap to compute.
  The dispatch skill already flags; this makes the flag visible before a
  dispatch, not during one.
- **C2. Re-measure script.** `scripts/remeasure.sh <executor>` runs the card's
  contract subset against the disposable fixture (`docs/evidence/fixture.sh`,
  `docs/evidence/executor-run.sh`): write (B), ambiguity and continuation
  (C → D), interrupt (E1), kill with survivors (E2), and schema (S). It writes
  sanitized runs under `docs/evidence/<card>-<n>/` and prints the capability
  table it measured next to the card's. A human still decides the card edit;
  the script never edits a card.
- **C3. Known contract changes to measure first:** Claude Code's exit 1 on
  unchecked auto-mode actions (2.1.337) and its stricter `--allowedTools`
  parsing (2.1.333; the card already uses the `=` form); `codex exec`
  declining approval-gated actions (0.174); kiro-cli 3.x engines and
  `--trust-workspace`.
- **C4. Cadence.** A re-measure is due when a configured executor is more
  than one minor release, or 30 days, past its card — whichever comes first.
  The release gate (SMOKE_TEST §8) requires current cards for every card the
  release claims as `verified`.

Re-measuring stays local. Running real CLIs in CI would need vendor
credentials in a public repository's CI, which this project does not want.

## 8. Proposal D — package once, follow the planners

- **D1. Agent Skills conformance.** Each skill's frontmatter is checked
  against the Agent Skills specification; anything beyond `name` and
  `description` is treated as a host extension and documented as such (the
  spec has no version number yet).
- **D2. Shared directory.** `install.sh` gains `--host agents`, installing to
  `~/.agents/skills/` for hosts that read it. Claude Code and Codex keep
  their plugins. Which hosts read `~/.agents/skills` MUST be measured per
  host before the README claims it (the v0.4 lesson: Antigravity reads only
  one of the three skill paths it appears to support). The doctor's
  one-channel-per-host rule extends to the new channel.
- **D3. Skills over MCP: not in v0.6.** It needs a running server, which
  passdown does not have and should not add for distribution alone.
- **D4. OpenSpec 2.x.** Replace `/opsx:propose` in `passdown-intake` with the
  2.x name (`/openspec-propose`, `$openspec-propose` in Codex). Re-validate
  the `passdown` schema against 2.3. Evaluate one lifecycle action: before
  `archive`, run `passdown-attempt audit` and fail if a task in the change
  has an unresolved or unaccepted attempt. That moves an acceptance gate from
  prose into the planner.
- **D5. Release integrity.** Publish checksums and GitHub artifact
  attestations for release archives. Whether Codex's plugin signature check
  can verify a third-party marketplace plugin, and how, is an open question
  (§11).

## 9. Proposal E — native orchestrators as slice targets (experimental)

The tempting design is "dispatch a whole slice to a Claude Project thread or
a Codex command-center task, and keep only the receipt". It is only safe if
the target gives passdown what v0.5 needs from any executor:

| Requirement | Why (PDN-0004) |
|---|---|
| A stable handle that can be recorded before launch | I-3, I-4 |
| A way to observe running / stopped with stop evidence | I-7, I-8, I-12 |
| A machine-readable result per task, or per slice that maps to tasks | §7 result schema, I-10 |
| Writes confined to a known location (branch, worktree or PR) | I-15, I-16, §16 isolation |
| A headless or scriptable launch from the host | dispatch lifecycle §11 |

**Experiment E-ORCH-1** measures each candidate against this table on the
disposable fixture, the way E-KIRO-1 measured a CLI:

1. Claude Code sessions started from a session (local), and Claude Projects
   threads, if a scriptable entry point exists.
2. Codex multi-agent / command-center tasks driven from `codex exec`.
3. Kiro cloud sessions, if launchable from kiro-cli.

**Decision rule.** A candidate that passes every row gets a card of a new
kind, `kind: orchestrator`, and the receipt gains a `slice` reference listing
the task refs it covers. Acceptance stays per task (I-10): one slice attempt
can accept some tasks and reject others. A candidate that fails a row is
recorded as `unsupported` with the evidence, and passdown keeps the CLI path
for that vendor. **If no candidate passes, v0.6 ships without Proposal E**;
the repositioning in §1 still holds, because the accountability half does
not depend on it.

Inside one session, the host's own subagents and workflows remain the
`native` tier of the routing ladder (PDN-0004 §17), unchanged: advisory
read-only work needs no receipt, and work that can complete a plan task
does.

## 10. Slices

```text
S1 skill budget + references ──► S2 audit/next helper commands ──► S3 hooks
S4 card drift + remeasure ──► re-measure all three cards
S5 packaging (agents dir, OpenSpec 2.x, attestations)
E-ORCH-1 ──► S6 orchestrator cards (only if a candidate passes)
all ──► S7 release gate (Layer A + Layer B + current cards)
```

| Slice | Content | Depends on |
|---|---|---|
| S1 | Split `passdown-dispatch` under the 16 KB budget; CI size check; compaction scenario | — |
| S2 | `passdown-attempt audit` and `next`; fixtures for both | S1 (the skill points at them) |
| S3 | Interrupt stub, Stop audit, PreCompact hooks; installer opt-in; doctor reporting | S2 |
| S4 | Drift check; `remeasure.sh`; re-measure claude-code, codex, kiro-cli on current versions | — |
| S5 | `--host agents` (after measuring which hosts read it); OpenSpec 2.x names, schema check and archive action; release attestations | — |
| E-ORCH-1 | Measurement only; evidence under `docs/evidence/e-orch-1/` | — |
| S6 | `kind: orchestrator` card format, receipt `slice` field, fixtures | E-ORCH-1 passes for at least one candidate |
| S7 | Docs, CHANGELOG, Layer B gate, release | all shipped slices |

S1, S4, S5 and E-ORCH-1 are independent and can run in parallel in separate
worktrees.

## 11. Open questions

- Q1. Is 16,000 bytes the right budget, or should it be measured with a
  tokenizer per host? (Proposed: bytes, because CI can check them without a
  vendor tokenizer; revisit if a host documents a lower limit.)
- Q2. Should the Stop audit ever block? (Proposed: no, see §6.)
- Q3. Can a third-party Codex marketplace plugin be signed in a way Codex
  0.174+ verifies? Needs a measurement before D5 claims anything.
- Q4. Does any host expose a scriptable entry point to its orchestrator at
  all? If the answer is "UI only" everywhere, Proposal E closes as
  `unsupported` and that is a valid outcome.
- Q5. Should the Antigravity CLI get a card in v0.6? Its hooks fail open and
  it has no card today, so it stays ineligible for delegated attempts
  (executors README, *Without a card*) unless someone measures it.
- Q6. Re-measure cadence (C4): is "one minor release or 30 days" too
  frequent for hosts that release daily?

## 12. Sources

Collected by research on 2026-11-30 and 2026-12-07 from primary sources
unless marked. Re-check versions when a slice starts.

- Claude Code changelog — https://code.claude.com/docs/en/changelog (2.1.299–2.1.337: idle compaction, `Interrupt` hook, background skills, headless exit-code and `--allowedTools` changes, skills over MCP)
- Claude Code skills documentation (5,000-token re-attach after compaction) — https://code.claude.com/docs/en/skills
- Claude Projects — https://code.claude.com/docs/en/claude-projects; Team/Enterprise beta — https://claude.com/changelog
- Codex releases — https://github.com/openai/codex/releases; changelog — https://learn.chatgpt.com/docs/changelog
- Antigravity changelog — https://antigravity.google/docs/changelog; CLI changelog — https://raw.githubusercontent.com/google-antigravity/antigravity-cli/main/CHANGELOG.md
- Kiro CLI changelog — https://kiro.dev/changelog/cli/; memory — https://kiro.dev/blog/memory/
- Cursor release notes — https://cursor.com/docs/release-notes; Amp chronicle — https://ampcode.com/chronicle; GitHub changelog (Copilot Inbox) — https://github.blog/changelog/2026-11-16-github-copilot-weekly-releases-november-9
- Agent Skills donation — https://www.anthropic.com/news/donating-agent-skills-to-the-agentic-ai-foundation; specification — https://agentskills.io/specification
- SEP-2640 Skills Extension — https://modelcontextprotocol.io/seps/2640-skills-extension
- OpenSpec releases — https://github.com/Fission-AI/OpenSpec/releases
- TrojanPony analysis (secondary) — https://www.stepsecurity.io/blog/trojanpony-fake-ai-agent-skill-forks-analysis
- Local measurements: skill sizes from this repository at `6cdc515`; card versions from `references/executors/*.md`.
