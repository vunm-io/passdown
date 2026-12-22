#!/usr/bin/env bash
# Tests for scripts/passdown-run, the one-step launcher (Proposal F3 of
# docs/design/PDN-0005-v06-cross-vendor-accountability.md). A fake kiro-cli
# on PATH stands in for the vendor CLI, so no quota is spent: it records its
# argv, writes the task's file and prints ACP-style events.
#
#   tests/run.sh
#
# `[ a ] && [ b ] || fail` means "unless both hold, fail" throughout.
# shellcheck disable=SC2015
set -euo pipefail

repo_root="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd -P)"
# The launcher runs under the same bash as this test, so CI checks bash 3.2 too.
# The launcher runs under the same bash as this test, so CI checks bash 3.2 too.
runner="$repo_root/scripts/passdown-run"
real_cards="$repo_root/plugins/passdown/skills/passdown-dispatch/references/executors"
unset PASSDOWN_ATTEMPT PASSDOWN_ATTEMPT_DIR PASSDOWN_EXECUTOR_REFS PASSDOWN_HOST_AGENT

tests_run=0
fail() { echo "FAIL: $*" >&2; exit 1; }
pass() { tests_run=$((tests_run + 1)); echo "ok $tests_run - $*"; }

scratch="$(mktemp -d)"
scratch="$(cd "$scratch" && pwd -P)"
trap 'rm -rf "$scratch"' EXIT

# The fake kiro-cli. FAKE_MODE: submit (write the file, report submitted),
# hang (sleep until signalled), silent (no result).
mkdir -p "$scratch/bin"
cat >"$scratch/bin/kiro-cli" <<'FAKE'
#!/usr/bin/env bash
set -euo pipefail
printf '%s\n' "$@" >"$FAKE_ARGV"
printf '%s\n' "${PASSDOWN_ATTEMPT:-unset}" >"$FAKE_ARGV.attempt"
echo '{"type":"metadata","data":{"sessionId":"fake-session-1"}}'
case "${FAKE_MODE:-submit}" in
  submit)
    mkdir -p src
    echo hello >src/hello.txt
    result="$(jq -nc --arg a "$PASSDOWN_ATTEMPT" '{schema: "passdown.result/v1", attempt: $a, disposition: "submitted",
      summary: "added the greeting", changed_paths: [{path: "src/hello.txt", change: "added"}], evidence: []}')"
    jq -nc --arg t "Done.
$result" '{type: "runFinished", data: {status: "completed", finalText: $t, finalTextTruncated: false}}'
    ;;
  hang)
    sleep 30 &
    trap 'kill "$!"; exit 130' INT
    wait
    ;;
  silent)
    jq -nc '{type: "runFinished", data: {status: "completed", finalText: "no json here", finalTextTruncated: false}}'
    ;;
esac
FAKE
chmod +x "$scratch/bin/kiro-cli"
export PATH="$scratch/bin:$PATH"
export FAKE_ARGV="$scratch/argv"

# A card directory where kiro-cli's descendants are measured not to outlive
# it, so the stop is proven by an empty process group (the real card leaves
# that unverified, and its runs end in a person's confirmation).
mkdir -p "$scratch/cards-nodetach"
sed 's/descendants_may_outlive: unverified/descendants_may_outlive: unsupported/' \
  "$real_cards/kiro-cli.md" >"$scratch/cards-nodetach/kiro-cli.md"

new_repo() { # <dir> <tag>
  local dir="$1" tag="$2"
  mkdir -p "$dir/docs" "$dir/src"
  git -C "$dir" init -q -b main
  git -C "$dir" config user.email test@example.com
  git -C "$dir" config user.name test
  git -C "$dir" config commit.gpgsign false
  cat >"$dir/docs/plan.md" <<EOF
# Plan

- [ ] 1.1 Add the greeting [dispatch: $tag]
  - Paths: src/
  - Done criteria: src/hello.txt says hello
  - Verification: \`grep -q hello src/hello.txt\`
- [ ] 1.2 Keep this one [dispatch: main]
  - Paths: src/
EOF
  echo base >"$dir/src/base.txt"
  git -C "$dir" add -A
  git -C "$dir" commit -q -m base
}

store_of() { printf '%s/.git/passdown/attempts\n' "$1"; }
receipt() { jq -r "$2" "$(store_of "$1")/$3/receipt.json"; }

# 1. A proven stop: the summary waits for the host's verdict.
repo="$scratch/proven"
new_repo "$repo" "kiro-cli model=claude-opus-5.5 effort=high reason=quota"
code=0
summary="$("$BASH" "$runner" --plan "$repo/docs/plan.md" --task 1.1 --reason "test" --host test \
  --card-dir "$scratch/cards-nodetach" 2>"$scratch/err")" || code=$?
[ "$code" = 0 ] || fail "proven stop: exit $code: $(cat "$scratch/err")"
id="$(jq -r .attempt <<<"$summary")"
[ "$(jq -r .observation <<<"$summary")" = stopped ] || fail "proven stop: $summary"
[ "$(jq -r .stop <<<"$summary")" = exit+pgroup-empty ] || fail "proven stop evidence: $summary"
[ "$(jq -r .result <<<"$summary")" = valid ] && [ "$(jq -r .disposition <<<"$summary")" = submitted ] ||
  fail "proven stop result: $summary"
[ "$(jq -r .changed <<<"$summary")" = 1 ] && [ "$(jq -r .plan_touched <<<"$summary")" = false ] ||
  fail "proven stop inspection: $summary"
[ "$(receipt "$repo" .verdict.acceptance "$id")" = pending ] || fail "passdown-run recorded a verdict"
[ "$(receipt "$repo" .route.reason_code "$id")" = quota ] || fail "the tag's reason code was not used"
[ "$(receipt "$repo" .executor.model "$id")" = claude-opus-5.5 ] && [ "$(receipt "$repo" .executor.effort "$id")" = high ] ||
  fail "model and effort were not recorded"
grep -qx -- '--model' "$FAKE_ARGV" && grep -qx claude-opus-5.5 "$FAKE_ARGV" && grep -qx -- '--effort' "$FAKE_ARGV" ||
  fail "the worker did not get --model and --effort: $(tr '\n' ' ' <"$FAKE_ARGV")"
grep -qx -- '--trust-tools=fs_read,fs_write,execute_bash' "$FAKE_ARGV" || fail "write task without the write trust list"
[ "$(cat "$FAKE_ARGV.attempt")" = "$id" ] || fail "the worker did not get PASSDOWN_ATTEMPT"
grep -q 'Implement only task docs/plan.md#1.1' "$(store_of "$repo")/$id/prompt.md" || fail "the prompt lacks the authority clause"
grep -q 'Add the greeting' "$(store_of "$repo")/$id/prompt.md" && ! grep -q 'Keep this one' "$(store_of "$repo")/$id/prompt.md" ||
  fail "the prompt does not hold exactly the task block"
grep -q '^- \[ \] 1.1' "$repo/docs/plan.md" || fail "passdown-run edited the plan"
pass "a tagged task runs to a proven stop, result and inspection, and waits for the verdict"

# 2. The shipped card: the stop needs a person, then --finish.
repo="$scratch/attested"
new_repo "$repo" "kiro-cli"
code=0
summary="$("$BASH" "$runner" --plan "$repo/docs/plan.md" --task 1.1 --reason "test" --host test 2>"$scratch/err")" || code=$?
[ "$code" = 10 ] || fail "unproven stop: exit $code: $(cat "$scratch/err")"
id="$(jq -r .attempt <<<"$summary")"
[ "$(jq -r .observation <<<"$summary")" = unknown ] || fail "unproven stop: $summary"
grep -q -- "--finish $id --attested-by" "$scratch/err" || fail "no --finish instruction: $(cat "$scratch/err")"
[ "$(receipt "$repo" '.executor | has("model")' "$id")" = false ] || fail "a model nobody chose was recorded"
summary="$("$BASH" "$runner" --finish "$id" --attested-by tester --store "$(store_of "$repo")" 2>"$scratch/err")" ||
  fail "--finish: $(cat "$scratch/err")"
[ "$(jq -r .observation <<<"$summary")" = stopped ] && [ "$(jq -r .stop_evidence <<<"$summary")" = owner-attested ] ||
  fail "--finish did not record the attested stop: $summary"
[ "$(jq -r .result <<<"$summary")" = valid ] && [ "$(jq -r .changed <<<"$summary")" = 1 ] || fail "--finish: $summary"
code=0
"$BASH" "$runner" --finish "$id" --attested-by tester --store "$(store_of "$repo")" >/dev/null 2>&1 || code=$?
[ "$code" = 3 ] || fail "a second --finish was not refused (exit $code)"
pass "with the shipped card the stop waits for a person's confirmation, then --finish completes it"

# 3. The budget: the card's cancel signal ends a hanging worker.
repo="$scratch/budget"
new_repo "$repo" "kiro-cli"
code=0
summary="$(FAKE_MODE=hang "$BASH" "$runner" --plan "$repo/docs/plan.md" --task 1.1 --reason "test" --host test \
  --card-dir "$scratch/cards-nodetach" --budget 2 2>"$scratch/err")" || code=$?
[ "$code" = 0 ] || fail "budget: exit $code: $(cat "$scratch/err")"
id="$(jq -r .attempt <<<"$summary")"
[ "$(receipt "$repo" .execution.cancel_requested_at "$id")" != null ] || fail "the cancel was not recorded first"
[ "$(jq -r .exit <<<"$summary")" = 130 ] || fail "budget: worker exit $(jq -r .exit <<<"$summary")"
[ "$(jq -r .result <<<"$summary")" = invalid ] || fail "budget: a missing result was not recorded: $summary"
pass "an exceeded budget records the cancel, then signals the process group"

# 4. Refusals before anything is created.
repo="$scratch/refuse"
new_repo "$repo" "codex effort=high"
expect_refusal() { # <exit> <message> <args...>
  local want="$1" msg="$2" code=0
  shift 2
  "$BASH" "$runner" "$@" >/dev/null 2>"$scratch/err" || code=$?
  [ "$code" = "$want" ] || fail "refusal '$msg': exit $code: $(cat "$scratch/err")"
  grep -q -- "$msg" "$scratch/err" || fail "refusal: expected '$msg', got: $(cat "$scratch/err")"
}
expect_refusal 3 "tagged main" --plan "$repo/docs/plan.md" --task 1.2 --reason t --host test
expect_refusal 2 "no plan file" --plan "$repo/docs/none.md" --task 1.1 --reason t --host test
expect_refusal 2 "--reason are required" --plan "$repo/docs/plan.md" --task 1.1 --host test
ln -sf kiro-cli "$scratch/bin/codex"
expect_refusal 3 "invocation.effort_flag" --plan "$repo/docs/plan.md" --task 1.1 --reason t --host test
expect_refusal 3 "no launcher adapter" --plan "$repo/docs/plan.md" --task 1.1 --reason t --host test --executor fake \
  --card-dir "$repo_root/tests/fixtures/attempt/cards"
[ ! -d "$(store_of "$repo")" ] || [ -z "$(ls "$(store_of "$repo")")" ] || fail "a refusal created an attempt"
pass "main-tagged, adapterless and unpassable-effort tasks are refused, and leave no attempt"

# 5. Silent worker: a missing result is recorded, not repaired.
repo="$scratch/silent"
new_repo "$repo" "kiro-cli"
summary="$(FAKE_MODE=silent "$BASH" "$runner" --plan "$repo/docs/plan.md" --task 1.1 --reason t --host test \
  --card-dir "$scratch/cards-nodetach" 2>"$scratch/err")" || fail "silent: $(cat "$scratch/err")"
[ "$(jq -r .result <<<"$summary")" = invalid ] || fail "silent: $summary"
pass "a worker without a result payload is recorded as an invalid result"

# 6. Claude Code: a write task may run its own verification, a read task gets
# no permission, and --tools "" passes no list at all.
cat >"$scratch/bin/claude" <<'FAKE'
#!/usr/bin/env bash
printf '%s\n' "$@" >"$FAKE_ARGV"
echo '{"type":"result","subtype":"success","is_error":false,"session_id":"fake-session-2","result":"no json here"}'
FAKE
chmod +x "$scratch/bin/claude"
claude_argv() { # <repo name> <passdown-run options...>: run and keep the worker's argv
  local name="$1" code=0
  shift
  new_repo "$scratch/$name" "claude-code"
  FAKE_ARGV="$scratch/$name.argv" "$BASH" "$runner" --plan "$scratch/$name/docs/plan.md" --task 1.1 --reason t \
    --host test "$@" >/dev/null 2>"$scratch/err" || code=$?
  [ "$code" = 10 ] || fail "claude-code $name: exit $code: $(cat "$scratch/err")"
}
claude_argv claude-write
grep -qx -- acceptEdits "$scratch/claude-write.argv" && grep -qx -- '--allowedTools=Bash' "$scratch/claude-write.argv" ||
  fail "a claude-code write task cannot run its verification: $(head -n 8 "$scratch/claude-write.argv" | tr '\n' ' ')"
claude_argv claude-read --kind read
grep -qx -- default "$scratch/claude-read.argv" && ! grep -q -- '^--allowedTools' "$scratch/claude-read.argv" ||
  fail "a claude-code read task got a permission: $(head -n 8 "$scratch/claude-read.argv" | tr '\n' ' ')"
claude_argv claude-none --tools ""
grep -qx -- acceptEdits "$scratch/claude-none.argv" && ! grep -q -- '^--allowedTools' "$scratch/claude-none.argv" ||
  fail "--tools \"\" still passed a list: $(head -n 8 "$scratch/claude-none.argv" | tr '\n' ' ')"
pass "claude-code writes get Bash by default, reads get nothing, and --tools \"\" turns the default off"

echo "1..$tests_run"
