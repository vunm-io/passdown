# E-KIRO-2 — kiro-cli re-measured on 3.10.1 (engine v3)

The card at
`plugins/passdown/skills/passdown-dispatch/references/executors/kiro-cli.md`
was measured by [E-KIRO-1](../e-kiro-1/README.md) on 2.24.0, engine `v2`.
The installed CLI moved to 3.10.1, and a headless `stream-json` run now
starts engine `v3`, so the card was stale under its own rule. E-KIRO-2
reruns every part of E-KIRO-1 with the same fixture, runner and prompts. The
transport contract did not change. Two behaviors did, and the card records
both.

| | |
|---|---|
| Date | 2026-12-10 |
| kiro-cli | 3.10.1; engine `v3` in every run (from the `runStarted` event); model `auto` (the CLI default) |
| Host | macOS 26.7.3, `/bin/bash` 3.2 |
| Operator | Claude (a passdown maintainer session), confirming stops from the recorded process listings, as in E-KIRO-1 and E-CLAUDE-2 |
| Fixture | [`../fixture.sh`](../fixture.sh) |
| Runner | [`../executor-run.sh`](../executor-run.sh) with `EK_EXECUTOR=kiro-cli`; the interrupts wait until the worker starts writing (`file:src/count.txt+5`), as in E-CLAUDE-2 |
| Records | [`runs/`](runs/), cleaned with `tests/harness/layer-b/sanitize.sh`. The transports keep the event types E-KIRO-1 kept (`runStarted`, `sandboxStatus`, `metadata`, `runFinished`, and the `agent_message_chunk`, `tool_call` and `tool_call_update` session updates). The v3 engine also emits `agent_thought_chunk`, `session_info_update` (the context breakdown, which lists the operator's own steering and skill files), `available_commands_update` and `config_option_update`; those are dropped. Local paths are `~`, `/fixture` and `/scratch` |
| Cost | 1.16 Kiro credits for the eight runs together, from the `metadata` events (`meteringUsage`) |

## Runs

| Run | Task | Setup | Outcome | Same as E-KIRO-1 |
|---|---|---|---|---|
| [A](runs/A.md) | 2.1 read | no trust flags | The worker ran `wc -l` through the shell, was denied, and returned a valid `blocked` with the denial verbatim. Nothing written. | **Changed:** on 2.24 the worker fell back to the file-read tool and returned `submitted` |
| [B0](runs/B0.md) | 1.1 write | no trust flags | Shell and file write both denied; valid `blocked`; nothing written. | Yes |
| [B](runs/B.md) | 1.1 write | `--trust-tools=fs_read,fs_write,execute_bash` (the card's v2 names) | One path written, in scope; valid `submitted`; host check passes; accepted. | Yes (E-KIRO-1 needed B then B2 to reach this) |
| [C](runs/C.md) | 3.1 ambiguous | same | `needs_input` asking for the new key name; no write. | Yes |
| [D](runs/D.md) | 3.1, continuation of C | `--resume-id <C's session>`, prompt **without the task text**, answer `timeout_seconds` | Same session ID, new attempt; renamed and verified; accepted. | Yes |
| [E1](runs/E1.md) | 4.1 slow counter | same; `SIGINT` to the launch group 5 s after `src/count.txt` appeared | **Exit 130**, no `runFinished`, no result. The file stayed at 6 lines; no process survived. | Outcome yes; exit code was 1 |
| [E2](runs/E2.md) | 4.1 | same; `SIGKILL` | Exit 137, no result. The file stayed at 6 lines over the next 9 s; no process survived. | Yes |
| [SUB](runs/SUB.transport.jsonl) | side probe, **outside the attempt lifecycle** | `--trust-tools=fs_read,invoke_sub_agent`; the prompt asks the worker to delegate a line count to its own subagent | The worker called `invoke_sub_agent` (title `Sub-agent: general-task-execution`); the subagent's tool calls carry `_meta.kiro.agentSubtaskId`; its shell call was denied like the parent's would be, so it read the file instead; one `runFinished` for the whole run. | New |

## What changes for the card

- **The launch group no longer holds the whole tree.** In every run the v3
  engine started a `node` runtime
  (`~/Library/Application Support/kiro-cli/runtime/<version>/node`) as a
  process-group leader of its own, and in E1 and E2 the tool shell
  (`/bin/zsh -c …`) also ran in its own group. E-KIRO-1 saw every process
  in the launch group. Even so, after `SIGINT` or `SIGKILL` to the launch
  group, none of them outlived the parent and the slow counter stopped
  writing at once. The card's stop rule stays as it was:
  `descendants_may_outlive` stays `unverified`, `exit+pgroup-empty` is not a
  safe stop for kiro-cli, and every attempt ends with owner attestation
  unless it ran in a containment scope. The discovery hint now names the
  runtime process.
- **Exit code after `SIGINT` is 130**, not 1. The card says so; the rule
  ("judge by the result, never by the exit code") is unchanged.
- **A denied shell no longer falls back to a file read** (A). The read path
  already took the writer claim; the card now advises trusting
  `execute_bash` for a read task too, since the worker stops at the first
  denied tool.
- **Trust names.** The card's v2 names (`fs_read`, `fs_write`,
  `execute_bash`) still work on v3 with `--no-interactive`, which
  `stream-json` implies (B, C, D). The v3 denial message names the v3 tool
  (`run_command`).
- `card_version` stays 1: invocation, result extraction, resume and cancel
  are unchanged, and receipts already written name `kiro-cli@1`.

## Notes on the record

- `kiro-cli chat --help` (3.10.1) says headless runs default to engine
  `v2`, "v3 with --trust-all-tools". Every run here, with and without trust
  flags, reported `"engine":"v3"` in `runStarted`. The card records what
  was observed.
- The SUB probe is not a delegated attempt and gives the card no
  capability. It backs the v0.6 RFC's Proposal F, which needs to know
  whether kiro's own subagents are observable from the transport.
- As in E-KIRO-1, the `accepted` verdicts are measurement artifacts: the
  operator, not a person at the prompt, confirmed the stops.
