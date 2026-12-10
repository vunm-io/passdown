# Contributing

passdown is a small, dogfooding project (public beta) — contributions are
welcome, but keep changes focused and validated before opening a PR.

## Before opening a PR

1. Read [`AGENTS.md`](AGENTS.md) — it's the source of truth for how this
   repo is built and what to run before committing each kind of change
   (schema, `install.sh`, JSON manifests, skills).
2. Run the relevant validation for what you touched:
   ```bash
   ./scripts/validate-plugin.sh        # bash/macOS/Linux
   .\scripts\validate-plugin.ps1       # Windows PowerShell
   ```
3. If your change touches `install.sh`, the plugin manifests, or
   `schemas/passdown/`, run through [`docs/SMOKE_TEST.md`](docs/SMOKE_TEST.md)
   for the sections that apply.
4. Use [Conventional Commits](https://www.conventionalcommits.org/)
   (`fix:`, `feat:`, `docs:`, `chore:`, ...), English, imperative mood.

## Where a rule belongs: core, card or policy

passdown is meant to work for people who use other tools than its
maintainer does. Before adding a rule, ask: *would it still be right for
someone who only has Cursor and Gemini CLI?*

| Layer | What it holds | Where it lives |
|---|---|---|
| **Core** | Receipts, acceptance, recovery, handoff, the card format, the routing ladder | The skills and the helper. A core rule never names a vendor or a model |
| **Card** | How one tool is launched, read, resumed and stopped, at one measured version | `plugins/passdown/skills/passdown-dispatch/references/executors/`, with its evidence under `docs/evidence/` |
| **Policy** | Which kind of work goes to which executor, which model, how much quota to spend | The user's own `AGENTS.md` (`## passdown`, `executor notes`). Not in this repository; examples may show one |

- True for every tool: it belongs in the core.
- True for one tool: it belongs in that tool's card, backed by a measurement.
- True for one person's way of working: it is policy, and it stays in that
  person's configuration. Design documents may use it as a motivating
  example, phrased as an example.

A new card is welcome when it comes with its evidence: run the measurement
in `docs/EXECUTOR_SETUP.md` against `docs/evidence/fixture.sh` and include the
records. A card without evidence keeps every capability `unverified`.

## Scope

- One PR = one logical change. No merge commits — rebase, don't merge `main`
  into your branch.
- Never push directly to `main`. Work on a short-lived `feat/<topic>`,
  `fix/<topic>`, or tool-prefixed branch and open a PR.
- Release preparation uses a temporary `release/vX.Y.Z` branch. The project
  does not keep `develop` or long-lived `0.2.x` maintenance branches.
- Don't add features or abstractions beyond what's asked — see the project's
  own bias toward small, workspace-agnostic skills over configuration
  sprawl.

## Reporting bugs vs. security issues

Regular bugs: open a GitHub issue. Security or private-data issues: see
[`SECURITY.md`](SECURITY.md) instead — don't post those publicly.
