# Changelog

All notable changes to passdown are documented here. The format is based on
[Keep a Changelog](https://keepachangelog.com/en/1.1.0/), and this project
follows [Semantic Versioning](https://semver.org/spec/v2.0.0.html).

## [Unreleased]

### Changed

- `passdown-attempt new` refuses a write attempt whose task names no paths.
  Before, the scope was silently empty, every file the worker wrote was out
  of scope, and the host learned it only when it could not accept the work.
  `new` now also prints the scope it read.
- `passdown-attempt new` refuses an `--input` that the task itself changes,
  because every accept would then be `stale`. It warns when the input is
  only inside a directory in scope.

### Fixed

- The task's `- Paths:` line is read when its label is bold, when the list
  continues on the next line after a comma or is a nested list, and when a
  note or a full stop follows a path in backticks.
- The dispatch skill now says what hosts had to find out by trial: the form
  of the `Paths` line, that the `Dispatched:` entry stays on one line, that
  the plan is not edited while an attempt on it is open, which steps apply
  when the host finishes an attempt itself, and to check the task's tools on
  the worker's `PATH` before the launch.

## [0.6.0-beta.2] - 2026-12-22

### Changed

- The `claude-code` card was re-measured on Claude Code 2.1.354
  (`docs/evidence/e-claude-3/`). No capability changed. The card now sends
  every task that runs a command, its own verification included, to
  `--permission-mode acceptEdits --allowedTools=Bash`: with `acceptEdits`
  alone the measured worker returned `blocked` as soon as a verification
  command was refused.
- `passdown-run` starts a `claude-code` write task with
  `--allowedTools=Bash`, so the worker can run its own verification. **This
  lets the worker run any shell command without asking**; `--tools ""` turns
  it off. Read tasks still get no permission. `--tools ""` now means "no list"
  for every card instead of "use the default".

## [0.6.0-beta.1] - 2026-12-10

### Added

- `passdown-run`, a launcher bundled with `passdown-dispatch` (Proposal F3
  of PDN-0005). One command takes a tagged plan task through the attempt
  lifecycle up to inspection: `new`, the prompt with its four clauses and
  the result schema, `arm`, the launch in a new process group, the wall-clock
  budget with the card's cancel rule, the stop, the result and two
  inspections a settle window apart. It never verifies and never records a
  verdict. When the card does not prove the stop it exits 10, and
  `passdown-run --finish <id> --attested-by <who>` completes the attempt
  after a person's confirmation. It restores `SIGINT` and `SIGQUIT` before
  executing the worker: a background job of a non-interactive shell starts
  with both ignored, which would make a card's `INT` cancel miss. Adapters exist for the shipped cards
  (`kiro-cli`, `claude-code`, `codex`); other cards are refused.
- Dispatch tags may carry `model=<id>` and `effort=<level>` (Proposal F2).
  Cards state how to pass them (`invocation.model_flag`,
  `invocation.effort_flag`; set in the `kiro-cli` and `claude-code` cards),
  `passdown-attempt new --model --effort` records them as `executor.model`
  and `executor.effort` in the receipt, and refuses a choice the card
  cannot pass.

### Changed

- Contributing guidance separates three layers: the core, which never names
  a vendor; executor cards, which hold one tool's measured mechanics; and
  user policy, which stays in the user's own `AGENTS.md`. The consumer
  template and the dispatch skill no longer default to an executor without
  a card (`agy`), and the README marks the `claude-code` and `kiro-cli` cards
  as maintained and `codex` as measured once.
- The release workflow marks a tag with a pre-release suffix (for example
  `v0.6.0-beta.1`) as a GitHub pre-release.
- The `kiro-cli` card is re-measured on kiro-cli 3.10.1, whose headless runs
  use engine v3 (E-KIRO-2, `docs/evidence/e-kiro-2/`). Invocation, result
  extraction, resume and cancel are unchanged, so `card_version` stays 1.
  The card now records that the v3 `node` runtime and tool shells lead
  their own process groups (none outlived a `SIGINT` or `SIGKILL` to the
  launch group), that the exit code after `SIGINT` is 130, and that a
  worker denied the shell returns `blocked` instead of falling back to a
  file read, so a read task should trust `execute_bash` too.

## [0.5.0] - 2026-12-07

passdown v0.5 makes delegated work survive interruptions. Every delegated
attempt has a receipt on disk before its worker starts, a writer claim keeps a
second writer out of a repository while an earlier one may still be running,
and the host accepts delegated work only after a persisted verdict. A session
that dies mid-dispatch is recovered from files by the next one, never retried
on a guess.

**The cost of this release: on macOS a person confirms every delegated
stop.** No shipped executor gives safe machine evidence that its worker has
stopped (Claude Code and Codex tool shells survive `SIGKILL` in their own
process groups; kiro-cli is not shown to keep its descendants in place), so
each delegated attempt ends with the owner confirming from the process
listing that nothing remains, unless the host launched it in a containment
scope (Linux, Windows). Work kept in the current session needs no
attestation. Lowering this cost is v0.6 work.

**Upgrading.** Existing plans, handoffs and `AGENTS.md` files keep working;
see "Upgrading from v0.4" in the README. Delegated dispatch now needs `jq`
≥ 1.6, an executor needs a measured card to be eligible (shipped:
`claude-code`, `codex`, `kiro-cli`; `agy` has none yet), and the Claude Code
executor is named `claude-code`. Upgrade every host in a team before
dispatching: a v0.4 host cannot see unresolved v0.5 attempts.

**Release gate.** Layer B ran the gate scenarios F1, F2, F11, F14a, F14b,
F18 and F27 on a real Claude Code host with the owner attesting at the
prompt; all seven pass, with zero false acceptance and zero overlapping
writers (`docs/evidence/v0.5.0/`). The two failing first runs that found the
gaps listed under Fixed are kept as `F1-fail-1` and `F2-fail-1`.

### Added

- v0.5 protocol contracts (PDN-0004, slice S1): JSON Schemas for the attempt
  receipt, the worker result and the writer claim under `schemas/protocol/`
  (`passdown.receipt/v1`, `passdown.result/v1`, `passdown.claim/v1`), with a
  fixture corpus in `tests/fixtures/attempt/` that covers every state
  combination and result rule of the v0.5 design. `tests/contracts.sh` checks
  the corpus with a pinned JSON Schema validator in CI; each invalid fixture
  must fail at the JSON pointer its manifest names.
- Deterministic attempt helper (PDN-0004, slice S2):
  `scripts/passdown-attempt`, a Bash + `jq` CLI that creates attempt
  receipts in the Git common dir and applies every allowed transition of the
  v0.5 design and refuses the rest. It validates worker results, computes
  task and artifact digests, and guards writers with a claim kept in the
  target repository: taking, transferring and releasing a claim survive a
  crash at any step. Every receipt write is a locked compare-and-write that
  is checked against the published schemas before it lands. Byte-identical
  copies ship in the dispatch, pickup and handoff skills
  (`scripts/sync-bundled.sh`; CI fails on drift). `tests/attempt.sh` covers
  the transition table, schema conformance, golden digests, a crash-point
  sweep and concurrency races on Linux, macOS (bash 3.2) and Windows (Git
  Bash with `jq`). `scripts/doctor.sh` now reports a missing `jq`.
- Behavioral interruption harness (PDN-0004, slice S3): `tests/interrupt.sh`
  drives the interruption matrix F1–F26 of the v0.5 design through a
  reference host (`tests/harness/ref-host`) and a fake worker
  (`tests/harness/fake-executor`). The host can be killed at named points,
  and the worker journals its writes and its lifetime. After every scenario
  the suite checks for false acceptance and overlapping writers, validates
  the receipts and checks the recovery classes. A mutation check reruns
  claim-dependent scenarios against a helper whose writer claim is stubbed
  out and requires them to fail. Test-only; never shipped.

- Layer B, the real-host release gate (`tests/harness/layer-b/`): a
  `claude -p` host is killed at a crash marker, a new session picks up, and
  the owner attests each stop; `oracle.sh` judges the files and marks a run
  without evidence of a real run as incomplete, never a pass. `sanitize.sh`
  prepares runs for publication, including MCP names inside transcripts a
  host quoted in a tool result and the `commands_changed` events that Claude
  Code 2.1.280 adds. Test-only; never shipped.
- The Layer B runner ignores empty answers and ends only on `end`, warning
  when an attempt is still pending, so a stray Enter cannot cut a run short
  before the host acts on the owner's attestation.
- The Layer B pickup session is limited to task 1.1, so the oracle's
  final-tree check is not confused by unrelated host work.

### Changed

- `passdown-dispatch` runs delegated work through the v0.5 attempt protocol
  (PDN-0004, slice S4):
  - Routing is a ladder: current session → explicitly authorized native
    subagent → external executor with a recorded reason code. The
    "cheapest executor" objective is gone; `executors:` lists what is
    available, and its order is no longer a cost ranking.
  - A delegated attempt follows 17 named steps through the bundled
    `passdown-attempt` helper: the receipt, the writer claim when the
    attempt needs one, and the prompt are on disk before the worker is
    launched; the worker ends
    with a `passdown.result/v1` JSON object; only safe stop evidence ends an
    attempt; the verdict is persisted before the plan is ticked, and the
    `Dispatched:` line names the attempt (`; attempt: <id>`).
  - A new Reconcile section tells the host how to resolve each recovery
    class (C1–C11) in the open. Silence is no longer failure, and nothing
    uncertain is retried.
  - An isolation policy: serial by default, a fresh worktree per attempt
    only when `worktree_dir` is configured and preflight passes, claim-free
    reads only with a card-verified mutation guard, and no host edits in a
    location another attempt's claim holds.
  - Executor mechanics move out of the skill into executor cards
    (`references/executors/`); the inline invocation table is gone. An
    executor without a usable card is not eligible for delegation, and
    delegated dispatch is refused without `jq`. Ineligible is not "the host
    does it": a task whose owner-mandated executor is ineligible stays
    pending and is reported, unless the owner's policy names a fallback
    (#19).
  - A delegated line counts as accepted only if it binds to an accepted
    receipt for the exact task, is a host (`main`) line, or is a legacy line
    for a task with no receipts at all. One plan task per attempt.
  - The host runs every verification command a task names, and
    `passdown-attempt verdict accept` refuses unless every `--check` passed
    (it used to need only one passing check). C6 recovery completes a
    half-written projection (outcome line written, box not yet ticked).
  - `templates/plan.md` and `templates/AGENTS.thin.md` document the attempt
    reference and the new optional keys `attempt_dir`, `worktree_dir`,
    `executor_refs` and `concurrency_profiles`.
- `passdown-pickup` and `passdown-handoff` recover interrupted dispatches
  (PDN-0004, slice S5):
  - Pickup reads the attempt store read-only (`list --unresolved`,
    `claims`, `probe`). It classifies every unresolved attempt C1–C11 with
    its ownership risk and one proposed action, carried out later through
    dispatch *Reconcile*, and reports a handoff attempt missing from the
    store. It never writes a receipt, claim, plan or log.
  - Pickup's completion check follows the dispatch rule: a task with an
    unresolved attempt is never accepted, the latest `Dispatched:` line
    decides, and a legacy line counts only for a task with no receipts.
  - Handoff lists unresolved attempts in a new optional `open_attempts`
    frontmatter key and names them in Caveats / traps. It never resolves
    an attempt and never ticks a task that has one.
  - Handoff carries forward every ID from the previous handoff's
    `open_attempts` until its receipt shows it resolved; an ID whose receipt
    is missing stays listed (`# receipt missing`) until the owner confirms
    no worker remains. `passdown-attempt list` warns when the store is
    absent ("absent, not empty") and reports `idle_seconds` since the last
    receipt transition, which pickup uses for C9.
  - A missing `jq` is reported as "attempt store not readable" instead of
    guessed around. The example workspace gains a handoff with an open
    attempt, and `docs/SMOKE_TEST.md` covers both skills against a live
    attempt.
- Executor cards (PDN-0004, slice S6):
  - `passdown-attempt validate --file <card> --as card` checks a card's
    format, the evidence behind every measured value, and what a launch
    needs. `tests/skills.sh` runs it on every shipped card.
  - Measured cards for `kiro-cli` 2.24.0, Claude Code 2.1.193 (executor
    and card name `claude-code`: a `claude.md` file is `CLAUDE.md` on
    case-insensitive file systems) and codex-cli 0.157.0. Each is based on runs through the real attempt
    lifecycle, recorded in `docs/evidence/e-kiro-1/`, `e-claude-1/` and
    `e-codex-1/` with a shared fixture and runner. Before the release the
    Claude Code card was re-measured on 2.1.280 (`docs/evidence/e-claude-2/`):
    same behavior, and `--json-schema` now refuses passdown's result schema
    instead of ignoring it, so native enforcement stays `unsupported`. The
    kiro-cli card still records 2.24.0 and is stale against kiro-cli 3.x. All three support
    headless structured output and session resume, and
    end their tree on `SIGINT` to the process group. None can enforce
    passdown's result schema natively. Claude Code and Codex run tool
    shells in separate process groups that survive `SIGKILL` and keep
    writing, so an empty process group is never a safe stop for them;
    every attempt on the three executors ends with owner attestation
    unless it ran in a containment scope. Only Codex has a measured
    read-only mode that does not depend on inherited configuration
    (`--sandbox read-only --ignore-user-config`), so only Codex reads can
    skip the writer claim, and only through that read-only mode: no card
    marks `sandbox_confined_writes` verified.
  - The measurements found that a worker follows a hand-written
    description of the result schema exactly, mistakes included. The
    dispatch skill now puts the schema itself into the prompt.
  - `docs/EXECUTOR_SETUP.md` is now the guide to measuring and writing a
    card. The executor README drops the invocation hints now covered by
    cards; only `agy` remains, as an unmeasured note.
- The reference host (`tests/harness/ref-host`) prints the skill's step names,
  and a new harness scenario (`tests/interrupt.sh STEPS`) checks that the
  host performs the skill's numbered steps by name and in order. The reference
  host now also takes the settle inspection a card asks for, and F18b uses a
  card that wrongly claims its worker never detaches and releases the late
  write inside that window. For S5, its pickup reads `open_attempts` from a
  handoff log's frontmatter, and a new scenario (`tests/interrupt.sh
  PICKUP`) checks that the helper, the pickup skill and dispatch Reconcile
  use one set of class names, and that pickup changes no file.

### Fixed

- The attempt helper's locks no longer depend on `mkdir` being atomic. On
  Ubuntu 26.04 the `mkdir` utility is uutils 0.10, which lets concurrent
  calls on one path all succeed, so two helpers could both hold a receipt
  lock or the claim mutex: CI on that image showed two writers holding one
  repository's claim and a lost receipt update. The atomic step is now an
  exclusive create (`O_EXCL`) of the lock's `owner` file. A regression test
  runs the helper with a `mkdir` that never reports an existing directory.
- Two protocol gaps found by the Layer B release gate on a real host, fixed
  before it was rerun:
  - Dispatch no longer lets a host line accept a rejected attempt's output.
    Found by the Layer B release gate (scenario F1): after rejecting an
    attempt `plan_tampered`, a real host verified the rejected worker's file
    in place and recorded `Dispatched: main — accepted`, although the owner's
    routing required that executor with no fallback. A rejected
    owner-mandated task now stays pending for the owner; any other rejected
    task is finished by the host only through salvage or after the output is
    given up.
  - The attempt helper refuses to accept an attempt whose plan edit was
    restored. Found by the Layer B release gate (scenario F2): after a crash,
    a real host restored the worker's forged `[x]` and `Dispatched:` line,
    re-inspected, and accepted with `--scope-override`, following a hint in
    the helper's own refusal message. Each inspection now records
    `plan_touched` (a new optional member of the receipt's inspection
    entries), an accept after a restore is refused, and the refusal message
    no longer suggests restoring and overriding. A receipt inspected by a
    beta.2 helper keeps its evidence across the upgrade: the helper carries
    the earlier `plan_touched` onto its entry and also reads `inspect.json`.
    The dispatch skill states
    that a plan change seen while the verdict is pending is never the
    host's own.
- Delegated completion authority (PDN-0003): a delegated worker — external
  CLI or native subagent — can no longer mark canonical plan completion.
  - `passdown-dispatch` gains a completion-authority section. External work
    is assigned by an exact task reference instead of "the next pending
    task", every prompt carries an authority clause forbidding plan-file
    edits, worker edits to checkboxes/`Dispatched:` lines/criteria are
    restored from the baseline only when they are unambiguously the
    worker's (otherwise the host stops and reports the conflict), and only
    the host ticks a task after recording `accepted` in its `Dispatched:`
    line (`rejected` / `failed` leave it `[ ]`).
  - One accepted-verdict rule is shared by dispatch, handoff and pickup:
    `accepted` with a host check, or a pre-existing success line that
    names a host check, so upgrading does not reopen verified tasks.
  - The OpenSpec `passdown` schema's `apply.instruction` now tells an
    assigned worker to implement only its task and not edit `tasks.md`;
    the owning session keeps "mark each task complete as you go".
  - `passdown-handoff` syncs checkboxes to accepted work only: unverified
    delegated work goes back to `[ ]` and is named in Caveats / traps.
  - `passdown-pickup` flags a delegated `[x]` without a host `accepted`
    verdict as inconsistent (or unconfirmed when no `Dispatched:` line
    exists) and briefs it as still pending verification.
  - Current-session (`main`) work is unchanged: host and worker are the
    same actor, so it still marks tasks complete as it goes.
- `tests/openspec-apply.sh` checks the instruction a worker actually
  receives from `openspec instructions apply`; CI runs it against the pinned
  OpenSpec CLI.

### Changed

- `passdown-handoff`: done/total counts quoted in a log must be counted
  from the synced plan file, never recalled from the session.
- `passdown-handoff`: `plan:` frontmatter accepts a YAML list for sessions
  that executed several plans; every path must resolve from the workspace
  root so `passdown-pickup` can open it mechanically.
- `passdown-handoff` / `passdown-pickup`: traps with project lifetime are
  promoted into the repo's durable docs when routing leftovers; the log
  alone keeps only session-scoped traps.

## [0.4.0] - 2026-08-15

### Added

- `passdown-pickup` skill: reads the latest handoff log and plan state,
  verifies them against the working tree, and briefs the next session —
  closing the shift-handover loop.
- Machine-readable YAML frontmatter (`status`, `branch`, `agent`, `plan`) at
  the top of every handoff log, plus a defined agent-identity convention.
- `scripts/doctor.sh`: reports install-channel hygiene per host — dual
  plugin/direct installs and direct installs that drifted from the checkout —
  with a regression suite wired into CI.

### Changed

- `passdown-dispatch` now materializes routing decisions as `[dispatch: ...]`
  tags in the plan file and records a `Dispatched:` outcome line under each
  task executed off the main session.

### Fixed

- Restore the 0.1.0 changelog entries and version link references dropped by
  the v0.3.0 release commit.
- The documentation contract tests now require a link reference for every
  CHANGELOG version heading, and `check-version.sh` requires a CHANGELOG
  section for the current version.

## [0.3.0] - 2026-07-13

### Added

- Standalone markdown planning template with Passdown dispatch tags, done
  criteria, and verification fields.
- Optional `--skills-only` direct-install mode for users who do not use
  OpenSpec.
- Integration guidance for standalone Passdown, OpenSpec, Superpowers, and the
  combined workflow.

### Changed

- Made `passdown-dispatch` an explicit pre-execution gate for multi-task plans,
  including plans about to enter Superpowers `executing-plans`.
- Added a consumer workspace invariant requiring routing before implementation.
- Defined `planning: markdown` with a `plan_dir` key in `passdown-intake`, so
  standalone plans are created from the markdown template without OpenSpec.
- Documented the dispatch gate, optional integrations, standalone markdown
  planning, and `--skills-only` in the README and smoke-test checklist.

### Fixed

- Prevent plan executors from bypassing Passdown routing merely because another
  plugin entered its own execution skill first.
- Reject combining `--into` with `--host` or `--skills-only` in any argument
  order instead of silently installing the schema and dropping the other flags.

## [0.2.0] - 2026-07-09

### Added

- First-class Codex host support with a native `.codex-plugin` manifest and
  repo marketplace.
- Installer, skill-contract, version, and release-workflow regression suites.
- A single `VERSION` source of truth with manifest/tag agreement checks.
- Tag-gated GitHub Release automation.
- Executor environment preflight and setup guidance.

### Changed

- Made intake, dispatch, and handoff configuration inherit root-to-nearest
  `AGENTS.md` values with nearest-key precedence.
- Made dispatch host-aware: Codex is an external executor only from another
  host, while native subagents use the portable `subagent` name.
- Made executor results concise structured summaries, preserving verbatim
  environment errors rather than relaying all output.
- Made direct installs explicit per host and recursive for skill resources.
- Adopted short-lived branches, protected `main`, and PR-only integration.
- Expanded the public documentation, examples, smoke tests, and release gates.

### Fixed

- Preserve pre-existing working-tree changes when an executor fails; cleanup is
  limited to changes attributable to that dispatch.
- Stop cross-repo intake when permissions are insufficient instead of
  attempting sandbox workarounds.
- Remove stale files during direct skill synchronization.
- Reject unknown installer arguments and make `--help` side-effect free.
- Avoid handoff log collisions with agent/time filename suffixes.
- Keep optional OpenSpec design artifacts from blocking task generation.

## [0.1.0] - 2026-07-05

Initial dogfooding snapshot.

### Added

- Three workspace-agnostic skills: intake, dispatch, and handoff.
- Claude Code plugin and marketplace manifests.
- User-level skill installer and thin consumer `AGENTS.md` template.
- OpenSpec `passdown` schema with self-contained task metadata and dispatch
  tags.

[Unreleased]: https://github.com/vunm-io/passdown/compare/v0.6.0-beta.2...HEAD
[0.6.0-beta.2]: https://github.com/vunm-io/passdown/compare/v0.6.0-beta.1...v0.6.0-beta.2
[0.6.0-beta.1]: https://github.com/vunm-io/passdown/compare/v0.5.0...v0.6.0-beta.1
[0.5.0]: https://github.com/vunm-io/passdown/compare/v0.4.0...v0.5.0
[0.4.0]: https://github.com/vunm-io/passdown/compare/v0.3.0...v0.4.0
[0.3.0]: https://github.com/vunm-io/passdown/compare/v0.2.0...v0.3.0
[0.2.0]: https://github.com/vunm-io/passdown/compare/v0.1.0...v0.2.0
[0.1.0]: https://github.com/vunm-io/passdown/releases/tag/v0.1.0
