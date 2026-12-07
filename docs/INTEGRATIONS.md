# Optional integrations

Passdown is a routing and handoff layer. It does not require Superpowers or OpenSpec.

## Standalone Passdown

Use `planning: markdown` and copy `templates/plan.md` into the workspace's configured `plan_dir`.

Flow:

1. Capture or receive a request.
2. Create a self-contained markdown plan with dispatch tags.
3. Run `passdown-dispatch` before implementation.
4. Execute tasks routed to `main`; delegate only to configured and authorized executors.
5. Verify results and finish with `passdown-handoff` when pausing or ending the session.

Every delegated attempt gets a receipt in `.git/passdown/attempts/` before the worker starts, whichever planner the task came from. The host accepts delegated work only after inspecting the changes, running every verification command the task names and persisting the verdict; only then does it tick the task and write `Dispatched: … — accepted; verified: …; attempt: <id>`. A session that ends with an unresolved attempt names it in the handoff's `open_attempts`, and the next session's `passdown-pickup` reports it with a recovery class.

For a direct install without OpenSpec schema files:

```bash
./install.sh --host claude --skills-only
```

## Passdown with OpenSpec

OpenSpec is an optional planning-artifact provider. The Passdown schema generates self-contained tasks with `[dispatch: external-ok]` and `[dispatch: main]` tags.

Flow:

```text
OpenSpec proposal/spec/tasks
→ Passdown dispatch gate
→ main/external execution
→ verification
→ Passdown handoff
```

Receipts point at the task by reference (`openspec/changes/<change>/tasks.md#<task id>`). The schema's apply instruction tells an assigned worker to implement only its task and leave `tasks.md` alone: checkboxes and `Dispatched:` lines in `tasks.md` belong to the host, which writes them after an accepted verdict. The owning session, working its own tasks in `main`, still marks each task complete as it goes.

The skills remain usable when the OpenSpec CLI and schema are not installed.

## Passdown with Superpowers

Superpowers may provide brainstorming, plan writing, debugging, and execution discipline. It must not bypass Passdown's routing gate.

Required flow:

```text
Superpowers brainstorming
→ Superpowers writing-plans
→ normalize or add Passdown dispatch tags
→ passdown-dispatch
→ execute tasks according to routing decisions
→ verify
→ passdown-handoff
```

Before entering Superpowers `executing-plans`, run `passdown-dispatch` whenever the plan has three or more pending tasks, any dispatch tags, or independently delegable work. The gate may route every task to `main`; routing still happens before implementation.

Superpowers' own subagent workflows are native subagents: passdown still needs the user's explicit authorization for them, and a subagent whose output can complete a plan task gets a receipt like any delegated attempt; only advisory read-only work runs without one. A Superpowers executor never ticks a delegated task itself; the passdown host does, after its verdict is persisted.

## Passdown with both OpenSpec and Superpowers

OpenSpec owns durable specification and task artifacts. Superpowers may improve the planning process. Passdown owns pre-execution routing, delegated-work verification, and session handoff.

None of these integrations changes executor authorization: native subagents still require explicit user authorization, and external executors must be configured in the effective `AGENTS.md`.
