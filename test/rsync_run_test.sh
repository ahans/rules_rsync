#!/usr/bin/env bash
set -uo pipefail

run_target="$1"
app_target="$2"
expected_output_file="$3"
output_file="$TEST_TMPDIR/$app_target.output"

RSYNC_DEPLOY_DEST="$TEST_TMPDIR/deploy" "$run_target" > "$output_file" \
    || { echo "FAIL: $run_target did not run successfully"; exit 1; }

[[ -x "$TEST_TMPDIR/deploy/$app_target" ]] || {
    echo "FAIL: $app_target was not deployed"
    exit 1
}
diff -u "$output_file" "$expected_output_file"
