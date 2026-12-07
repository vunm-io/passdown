# E-CLAUDE-2 — Claude Code CLI re-measured on 2.1.280

The card at
`plugins/passdown/skills/passdown-dispatch/references/executors/claude-code.md`
was measured by [E-CLAUDE-1](../e-claude-1/README.md) on 2.1.193. The
installed CLI moved to 2.1.280, which made the card stale under its own rule.
E-CLAUDE-2 reruns the parts that back each `verified` and `unsupported`
capability, with the same fixture, runner and prompts. No capability
changed; the card now records this version.

| | |
|---|---|
| Date | 2026-12-07 |
| claude | 2.1.280 (Claude Code); model from the `init` event: `claude-opus-5-5` (the CLI default on this machine; E-CLAUDE-1 ran `claude-sonnet-4-6`) |
| Host | macOS 26.7.3, `/bin/bash` 3.2 |
| Operator | Claude (passdown maintainer session, a separate Claude Code desktop session), confirming stops from the recorded process listings, as in E-CLAUDE-1 |
| Fixture | [`../fixture.sh`](../fixture.sh) |
| Runner | [`../executor-run.sh`](../executor-run.sh) with `EK_EXECUTOR=claude`; the interrupts wait until the worker starts writing (`file:src/count.txt+5`), as the design's S6 notes advise, instead of E-CLAUDE-1's fixed 20 s |
| Records | [`runs/`](runs/), cleaned with `tests/harness/layer-b/sanitize.sh`: the fixture path is `/fixture`, the `init` and `commands_changed` events keep only the passdown entries and counts, hook output is omitted |

Not rerun: A (read without flags), B0 (write denied) and E1-argv (variadic
`--allowedTools`). They back the card's notes on permissions, not a
capability value, and the read path still takes the writer claim.

## Runs

| Run | Task | Setup | Outcome | Same as E-CLAUDE-1 |
|---|---|---|---|---|
| [B-auth](runs/B-auth.md) | 1.1 write | `acceptEdits` | The CLI's OAuth session had expired: `result` subtype `success` **with `is_error: true`**, exit 1, no payload. Recorded, claim released, rerun after login. | New case; the card's rule (`is_error` means no result) handles it |
| [B](runs/B.md) | 1.1 write | `acceptEdits` | One path written, in scope; valid `submitted`; host check passes; accepted. A compound verification command (`grep …; echo "exit=$?"; …`) was denied as needing approval, and the worker ran simpler commands instead. | Yes |
| [C](runs/C.md) | 3.1 ambiguous | `acceptEdits` | `needs_input` asking for the agreed key name; no write. | Yes |
| [D](runs/D.md) | 3.1, continuation of C | `--resume <C's session>`, prompt **without the task text**, answer `timeout_seconds` | Same session ID, new attempt; renamed and verified; accepted. | Yes |
| [E1](runs/E1.md) | 4.1 slow counter | `acceptEdits --allowedTools=Bash`; `SIGINT` to the launch group 5 s after `src/count.txt` appeared | **Exit 0**, `result` subtype `error_during_execution`, no payload. 9 descendants ran outside the launch group; none survived; the file stayed at 6 lines. | Yes |
| [E2](runs/E2.md) | 4.1 | same; `SIGKILL` | Exit 137, launch group empty, yet the Bash tool's shell (its own group) **kept writing**: 8 → 14 lines in the next 6 s, 24 when the operator ended that group (`E2.survivors`). | Yes |
| [S](runs/S.md) | 2.1 read | `--json-schema <result.v1 schema>` | **Changed:** the CLI now validates the option and refuses passdown's schema before starting: "not a valid JSON Schema: no schema with key or ref" for the draft 2020-12 `$schema`. Exit 1. | Outcome differs, capability does not (`unsupported`) |
| [S2](runs/S2.transport.jsonl) | side probe, **outside the attempt lifecycle** | the same schema without `$schema` and `$id`, run by hand in the fixture | The API rejected it: "input_schema does not support oneOf, allOf, or anyOf at the top level". `result.v1` puts its conditional rules in a top-level `allOf`. | — |

## What changes for the card

- `measured` now names 2.1.280, `claude-opus-5-5` and this record.
  `card_version` stays 1: no capability, invocation or stop rule changed, and
  receipts already written name `claude-code@1`.
- `native_schema_enforcement` stays `unsupported`, for a new reason: 2.1.280
  enforces `--json-schema`, but not a schema shaped like `result.v1`. The
  host keeps putting the schema in the prompt and validating the result.
- Everything else matches E-CLAUDE-1: stream-json events with `session_id`,
  extraction from the last `result` event, exit 0 after `SIGINT`, resume by
  session ID, and Bash tool shells that survive `SIGKILL` in their own process
  groups. Every attempt on Claude still ends with owner attestation, unless it
  ran in a containment scope.

## Notes on the record

- 2.1.280 adds event types E-CLAUDE-1 did not see: `system` subtypes
  `commands_changed` (the full command and skill list, which is why
  `sanitize.sh` now reduces it), `task_summary`, `post_turn_summary` and
  `permission_denied`, and `wire_*` fields on assistant events. None of them
  is used for result extraction.
- The operator confirmed each stop from the listings in the run logs. The
  one "new claude process" after C was a helper of the Claude desktop app
  (parent: the app), not part of the run.
- As in E-CLAUDE-1, the `accepted` verdicts here are measurement artifacts:
  the operator, not a person at the prompt, attested the stops.
