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

test_deploy_args_env() {
    local deploy_target="$1"
    local app_target="$2"

    RSYNC_DEPLOY_ARGS="--dry-run" RSYNC_DEPLOY_DEST="$TEST_TMPDIR/dry_run" "$deploy_target" || fail "$deploy_target failed with RSYNC_DEPLOY_ARGS"
    [[ ! -e "$TEST_TMPDIR/dry_run/$app_target" ]] || fail "RSYNC_DEPLOY_ARGS=--dry-run was not applied"
}

test_deploy_rejects_args() {
    local deploy_target="$1"

    RSYNC_DEPLOY_DEST="$TEST_TMPDIR/args" "$deploy_target" -v > /dev/null && fail "$deploy_target accepted arguments"
}

test_deploy_rejects_dest() {
    local deploy_target="$1"
    local dest="$2"
    local expected_error="$3"

    output=$(env -u RSYNC_DEPLOY_HOST RSYNC_DEPLOY_DEST="$dest" "$deploy_target" 2>&1) && fail "$deploy_target accepted dest $dest"
    [ "$output" == "error: $expected_error" ] || fail "$deploy_target did not print expected error message for dest $dest: $output"
}

deploy_target="$1"
app_target="$2"
expected_output_file="$3"

test_deploy_app "$deploy_target" "$app_target" "$expected_output_file"
test_deploy_with_dest_unset "$deploy_target" "$app_target" "$expected_output_file"
test_deploy_args_env "$deploy_target" "$app_target"
test_deploy_rejects_args "$deploy_target"
test_deploy_rejects_dest "$deploy_target" "~/deployments" "destination path must not start with '~' (it is not expanded); use a path relative to the remote user's home or an absolute path"
test_deploy_rejects_dest "$deploy_target" "deployments" "destination path must be absolute for local deployment"

[ $failures == 0 ] || exit 1
