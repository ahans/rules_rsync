#!/usr/bin/env bash
set -euo pipefail

# Both deploys wrap the same binary, so without per-target prefixes they would collide.
for d in app_py_deploy app_py_aarch64_deploy; do
    [[ -e "$TEST_SRCDIR/_rsync_deploy/test/$d/_main/test/app_py" ]] || { echo "FAIL: missing prefixed runfiles of $d"; exit 1; }
done
