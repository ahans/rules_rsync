#!/usr/bin/env bash
set -uo pipefail

failures=0

fail() {
    echo "FAIL: $*";
    failures=$((failures + 1));
}

run_target="$1"
app_target="$2"
expected_output_file="$3"
shift 3  # remaining args are passed to the binary

dest="$TEST_TMPDIR/dest"
output_file="$TEST_TMPDIR/$app_target.output"

RSYNC_DEPLOY_DEST="$dest" "$run_target" "$@" > "$output_file" || fail "$run_target did not run successfully"

[[ -x "$dest/$app_target" ]] || fail "$app_target was not deployed to $dest"

# deploy step prints "rsync of ..." first, the binary's output follows
diff -u <(grep -v '^rsync of ' "$output_file") "$expected_output_file" || fail "$run_target didn't produce the expected output"

# dry run: deploy step runs, binary doesn't
dry_run_output=$(RSYNC_DEPLOY_ARGS="-nv" RSYNC_DEPLOY_DEST="$TEST_TMPDIR/dry_run" "$run_target" "$@") || fail "$run_target failed on dry run"
[[ "$dry_run_output" == *"rsync dry run (-nv): not running $app_target."* ]] || fail "$run_target did not skip running on dry run: $dry_run_output"

[ $failures == 0 ] || exit 1
