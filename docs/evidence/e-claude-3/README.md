# E-CLAUDE-3 — Claude Code CLI re-measured on 2.1.354

The card at
`plugins/passdown/skills/passdown-dispatch/references/executors/claude-code.md`
was last measured by [E-CLAUDE-2](../e-claude-2/README.md) on 2.1.280. The
installed CLI moved to 2.1.354, which made the card stale under its own rule.
E-CLAUDE-3 reruns the same parts with the same fixture, runner and prompts.
No capability changed. One thing a host relies on did: a worker whose
verification command is refused now returns `blocked` instead of trying a
simpler command, so `acceptEdits` alone is no longer enough for most tasks.

| | |
|---|---|
| Date | 2026-12-22 |
| claude | 2.1.354 (Claude Code), the first `claude` on `PATH`: the copy bundled with the Claude desktop app; model from the `init` event: `claude-opus-5-6` (the CLI default on this machine; E-CLAUDE-2 ran `claude-opus-5-5`) |
| Host | macOS 26.7.3, `/bin/bash` 3.2 |
| Operator | Claude (a Claude Code desktop session), confirming stops from the recorded process listings, as in E-CLAUDE-1 and E-CLAUDE-2 |
| Fixture | [`../fixture.sh`](../fixture.sh), one fresh copy per part (C, D and D2 share one). E1, E2, S and S2 ran at the same time, and so did B2, B3 and C |
| Runner | [`../executor-run.sh`](../executor-run.sh) with `EK_EXECUTOR=claude`; interrupts as in E-CLAUDE-2 (`file:src/count.txt+5`) |
| Records | [`runs/`](runs/), cleaned with `tests/harness/layer-b/sanitize.sh`. By hand on top of it: the local user name in `ls -l` output, and two connector names a worker mentioned in C |

Not rerun: A (read without flags) and B0 (write denied). They back the card's
notes on permissions, not a capability value, and the read path still takes
the writer claim.

## Runs

| Run | Task | Setup | Outcome | Same as E-CLAUDE-2 |
|---|---|---|---|---|
| [B](runs/B.md) | 1.1 write | `acceptEdits` | File written, in scope. The compound verification command (`grep …; echo "grep exit $?"; …; git status …`) was refused as needing approval, and the worker returned a valid `blocked` with the refusal verbatim. Rejected (`blocked`). | **No:** the same refusal, but E-CLAUDE-2's worker then ran the parts one by one and submitted |
| [B2](runs/B2.md) | 1.1, repeat of B | `acceptEdits` | Write and verification in one compound command, refused; no file; `blocked`. | **No**, as B |
| [B3](runs/B3.md) | 1.1 | `acceptEdits --allowedTools=Bash` | One path written, in scope; valid `submitted`; host check passes; accepted. | New setup |
| [C](runs/C.md) | 3.1 ambiguous | `acceptEdits` | `needs_input` asking for the agreed key name; no write. | Yes |
| [D](runs/D.md) | 3.1, continuation of C | `--resume <C's session>`, prompt **without the task text**, answer `timeout_seconds` | Same session ID, new attempt. The worker knew the task and used the answer, but put the edit (`sed -i`) and the check in one compound command, which was refused: `blocked`, no change. | Resume yes; outcome **no** |
| [D2](runs/D2.md) | 3.1, continuation of D | the same, plus `--allowedTools=Bash` | Same session ID, new attempt; renamed and verified; accepted. A resumed session takes the new permission flags. | New setup |
| [E1](runs/E1.md) | 4.1 slow counter | `acceptEdits --allowedTools=Bash`; `SIGINT` to the launch group 5 s after `src/count.txt` appeared | **Exit 0**, `result` subtype `error_during_execution`, no payload. 8 descendants ran outside the launch group; none survived; the file stayed at 6 lines. | Yes |
| [E2](runs/E2.md) | 4.1 | same; `SIGKILL` | Exit 137, launch group empty, yet the Bash tool's shell (its own group) **kept writing**: 8 → 14 lines in the next 6 s, until the operator ended that group ([`E2.survivors`](runs/E2.survivors)). | Yes |
| [S](runs/S.md) | 2.1 read | `--json-schema <result.v1 schema>` | Refused before starting: "not a valid JSON Schema: no schema with key or ref" for the draft 2020-12 `$schema`. Exit 1. | Yes |
| [S2](runs/S2.transport.jsonl) | side probe, **outside the attempt lifecycle** | the same schema without `$schema` and `$id`, run by hand in a fixture | The API rejected it: "input_schema does not support oneOf, allOf, or anyOf at the top level". | Yes |

A second side probe checked the option's spelling, with no record kept beyond
this line: `claude -p --allowedTools Bash "<prompt>"` still exits 1, now with
a message that names the cause ("was read as a value of --allowedTools, not as
a prompt"); `--allowedTools=Bash` exits 0.

## What changes for the card

- `measured` now names 2.1.354, `claude-opus-5-6` and this record.
  `card_version` stays 1: no capability, invocation or stop rule changed, and
  receipts already written name `claude-code@1`.
- The launch table sends every task that runs a command, **its own
  verification included**, to `acceptEdits --allowedTools=Bash`. With
  `acceptEdits` alone, 3 of 3 runs that had something to verify ended
  `blocked` (B, B2, D); with Bash allowed, 2 of 2 were accepted (B3, D2).
- The permission layer itself behaved as before: the refusal text is the one
  E-CLAUDE-2 recorded. What differs is the worker's next step, and it now
  follows the prompt's environment clause ("if a command is denied …, stop and
  return `blocked`"). The CLI version and the model both changed between the
  two measurements, so the runs do not say which of them caused it.
- Everything else matches E-CLAUDE-2: stream-json events with `session_id`,
  extraction from the last `result` event, exit 0 after `SIGINT`, resume by
  session ID, and Bash tool shells that survive `SIGKILL` in their own process
  groups. Every attempt on Claude still ends with owner attestation, unless it
  ran in a containment scope.

## Notes on the record

- `passdown-run` gives a `claude-code` write attempt `acceptEdits` and no
  `--allowedTools` unless the host passes `--tools`, so by default it launches
  the setup of B. This measurement did not change that default.
- Because parts ran in parallel, the "new claude processes" line of E1 lists
  E2's surviving shell and that of S lists E1 and E2. Each pid is in the
  `.tree` file of the run it belongs to. The one in D2 was a tool shell of a
  Claude desktop session (parent: that session), not part of the run.
- As in E-CLAUDE-1, the `accepted` verdicts here are measurement artifacts:
  the operator, not a person at the prompt, attested the stops.
