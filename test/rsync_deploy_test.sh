#!/usr/bin/env bash
set -uo pipefail

failures=0

fail() {
    echo "FAIL: $*";
    failures=$((failures + 1));
}

test_deploy_app() {
    local deploy_target="$1"
    local app_target="$2"
    local expected_output_file="$3"

    # deploy
    env -u RSYNC_DEPLOY_HOST RSYNC_DEPLOY_DEST="$TEST_TMPDIR" "$deploy_target"

    # run
    output_file="$TEST_TMPDIR/$app_target.output"
    env -u RUNFILES_DIR -u RUNFILES_MANIFEST_FILE "$TEST_TMPDIR/${app_target}" > "$output_file" || fail "${app_target} did not run successfully"

    # check
    diff -u "$output_file" "$expected_output_file" || fail "${app_target} didn't produce the expected output"

    # no manifset
    [[ ! -e "$TEST_TMPDIR/$app_target.runfiles/MANIFEST" ]] || fail "MANIFEST file was deployed"

    # no absolute symlinks
    absolute_links=$(find $TEST_TMPDIR -type l -lname '/*')
    [[ -z "$absolute_links" ]] || fail "absolute symlinks deployed:"$'\n'"$absolute_links"
}

test_deploy_with_dest_unset() {
    local deploy_target="$1"

    output=$(env -u RSYNC_DEPLOY_DEST -u RSYNC_DEPLOY_HOST "$deploy_target" 2>&1)
    [ $? != 0 ] || fail "$deploy_target did not return non-zero exit code"
    [ "$output" == "error: either dest attribute or RSYNC_DEPLOY_DEST env variable need to be set" ] || fail "$deploy_target did not print expected error message: $output"
}

test_run_app() {
    local run_target="$1"
    local app_target="$2"
    local expected_output_file="$3"
    local output_file="$TEST_TMPDIR/$app_target.output"

    env -u RSYNC_DEPLOY_HOST RSYNC_DEPLOY_DEST="$TEST_TMPDIR/deploy" "$run_target" > "$output_file" \
        || fail "$run_target did not run successfully"
    [[ -x "$TEST_TMPDIR/deploy/$app_target" ]] || fail "${app_target} was not deployed"
    diff -u "$output_file" "$expected_output_file" || fail "${app_target} didn't produce the expected output"
}

deploy_target="$1"
app_target="$2"
expected_output_file="$3"

if [[ "${4:-}" == "run" ]]; then
    test_run_app "$deploy_target" "$app_target" "$expected_output_file"
else
    test_deploy_app "$deploy_target" "$app_target" "$expected_output_file"
    test_deploy_with_dest_unset "$deploy_target" "$app_target" "$expected_output_file"
fi

[ $failures == 0 ] || exit 1
