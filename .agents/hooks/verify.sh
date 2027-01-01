#!/usr/bin/env bash
set -euo pipefail

# Antigravity Stop hook: runs `cargo test` and `cargo clippy --all-targets`
# when Rust/Cargo files have uncommitted changes.

REPO_ROOT="$(cd "$(dirname "$0")/../.." && pwd)"
INPUT="$(cat || true)"

emit_allow() {
  printf '{"decision":"allow"}\n'
  exit 0
}

emit_continue() {
  local reason="$1"
  python3 -c 'import json, sys; print(json.dumps({"decision": "continue", "reason": sys.argv[1]}))' "$reason"
  exit 0
}

# Parse Stop hook input (camelCase protojson). Fail open if malformed.
read -r TERMINATION_REASON FULLY_IDLE EXECUTION_NUM < <(
  python3 -c '
import json, sys
try:
    data = json.loads(sys.stdin.read() or "{}")
except Exception:
    data = {}
reason = str(data.get("terminationReason") or "NONE")
idle = "true" if data.get("fullyIdle", True) else "false"
try:
    exec_num = int(data.get("executionNum", 0))
except Exception:
    exec_num = 0
print(f"{reason} {idle} {exec_num}")
' <<< "$INPUT"
)

# Only gate normal idle turn completion, and cap retries to avoid infinite loops.
if [[ "$TERMINATION_REASON" != "NO_TOOL_CALL" ]]; then
  emit_allow
fi
if [[ "$FULLY_IDLE" != "true" ]]; then
  emit_allow
fi
if (( EXECUTION_NUM >= 2 )); then
  emit_allow
fi

cd "$REPO_ROOT"

# Skip if no Rust or Cargo files have uncommitted changes.
CHANGED="$(git status --porcelain -- '*.rs' 'Cargo.toml' 'Cargo.lock' 2>/dev/null || true)"
if [[ -z "$CHANGED" ]]; then
  emit_allow
fi

# Run verification, capturing all output so stdout stays strictly valid JSON.
if ! TEST_OUT="$(cargo test --color=never 2>&1)"; then
  TAIL="$(printf '%s\n' "$TEST_OUT" | tail -n 80)"
  emit_continue "$(printf 'Verification hook failed: `cargo test` exited with an error. Fix the failures before finishing.\n\n```\n%s\n```' "$TAIL")"
fi

if ! CLIPPY_OUT="$(cargo clippy --all-targets --color=never -- -D warnings 2>&1)"; then
  TAIL="$(printf '%s\n' "$CLIPPY_OUT" | tail -n 80)"
  emit_continue "$(printf 'Verification hook failed: `cargo clippy --all-targets -- -D warnings` reported issues. Fix them before finishing.\n\n```\n%s\n```' "$TAIL")"
fi

emit_allow
