#!/usr/bin/env bash
# Three e2e legs for repeatable_trial_vaults at pin 7ec3f5b, one slot lease:
#   default         must exit 0 (control game, loot, stick control, reset
#                   with exact rewarded_players readback, loot 2, reload loot 3,
#                   tooltip screenshot with vision readback after the run)
#   counterfactual  must exit 0 (a stick cannot reset the rewarded vault)
#   negative        must exit non-zero (counterfactual assertion inverted)
#   selftest        must exit non-zero (keyless/sneak assertions inverted)
# Env CTL/GAME/CONTROL_GAME come from launcher-game.sh (absolute paths).
set -uo pipefail
PORT=$(cd "$(dirname "$0")/.." && pwd)
OUT=${OUT:-/tmp/opencode}
mkdir -p "$OUT"
cd "$PORT"
exec > >(tee "$OUT/rtv-suite.log") 2>&1

leg() {
    local name=$1 expected=$2
    shift 2
    echo "=== $name ==="
    env "$@" LOG="$OUT/rtv-$name-transcript.log" bash tools/e2e.sh \
        >"$OUT/rtv-$name.out" 2>&1
    local rc=$?
    grep -v '^{' "$OUT/rtv-$name-transcript.log" 2>/dev/null | tail -60
    echo "$name EXIT:$rc"
    if [ "$expected" = 0 ] && [ "$rc" -ne 0 ]; then
        echo "SUITE: $name had to exit 0" >&2; return 1
    fi
    if [ "$expected" = nonzero ] && [ "$rc" -eq 0 ]; then
        echo "SUITE: $name had to exit non-zero" >&2; return 1
    fi
}

FAILED=0
leg default 0 || FAILED=1
leg counterfactual 0 COUNTERFACTUAL=1 CONTROL_LEG=0 || FAILED=1
leg negative nonzero COUNTERFACTUAL=1 NEGATIVE=1 CONTROL_LEG=0 || FAILED=1
leg selftest nonzero SELFTEST=1 CONTROL_LEG=0 || FAILED=1
if [ "$FAILED" = 1 ]; then
    echo "SUITE FAIL: a leg exited contrary to its expectation"
    echo "EXIT:1"
    exit 1
fi
echo "SUITE PASS: default 0, counterfactual 0, negative non-zero, selftest non-zero"
echo "EXIT:0"
