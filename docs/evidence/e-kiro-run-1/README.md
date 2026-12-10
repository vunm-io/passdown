# E-KIRO-RUN-1 — passdown-run and kiro-cli's model and effort flags

- Date: 2026-12-10
- kiro-cli 3.10.1 (engine v3), macOS 26.7.3
- By: passdown maintainer session (Claude), on the disposable fixture from
  `docs/evidence/fixture.sh`
- Cost: six runs of `claude-haiku-5.5` (0.06x credit each)

## Questions

1. Does `passdown-run` take a tagged task through the attempt lifecycle on
   the real CLI, and stop before the verdict?
2. Does kiro-cli apply `--model` and `--effort` in a headless run?

## 1. One tagged task through `passdown-run`

Task 1.1 of the fixture plan, tagged
`[dispatch: kiro-cli model=claude-haiku-5.5 effort=low reason=review-experiment]`:

```bash
passdown-run --plan docs/plan.md --task 1.1 --reason "passdown-run live check" --host claude-code --budget 600
```

The worker ran 19 s, wrote `src/greeting.txt` and returned a valid
`submitted` result. The card leaves `descendants_may_outlive` unverified, so
`passdown-run` recorded the stop as `unknown` and exited 10, naming the
process group and the card's discovery hint. The operator found no
`kiro-cli-chat` or runtime process and an empty process group, then ran
`passdown-run --finish <id> --attested-by ...`, which recorded the attested
stop and two inspections 5 s apart (1 changed path, nothing out of scope,
plan untouched). The verdict stayed `pending`. The receipt is
[`receipt.json`](receipt.json), with paths shortened to `/fixture` and `~`;
it records `executor.model` and `executor.effort`.

## 2. Model and effort

kiro-cli reports its session settings in `config_option_update` events. The
first lists the defaults; later ones carry the settings it applied.

| Run | Flags | `model` reported | `effortLevel` reported |
|---|---|---|---|
| passdown-run above | `--model claude-haiku-5.5 --effort low`, write trust list | claude-haiku-5.5 | medium |
| direct | `--effort high`, no tools | claude-haiku-5.5 | medium, then high |
| direct | `--effort low`, no tools | claude-haiku-5.5 | medium, then low |
| direct | `--effort low`, write trust list | claude-haiku-5.5 | medium, then low |
| direct | `--effort low`, write trust list | claude-haiku-5.5 | medium, then low |
| direct | `--effort low`, no tools | claude-haiku-5.5 | medium, then medium |

`--model` was applied in every run. `--effort` was applied in four of six:
in the other two the session kept the model's default (`medium`), once with
a second event repeating it. So a receipt's `executor.effort` is the level
the host **requested**, not proof of the level that ran. The `kiro-cli` card
says so.

Each model in the session's model list carries `hasEffort` and
`effortLevels` in `_meta.kiro`; a model without `hasEffort` has no effort
setting to apply.
