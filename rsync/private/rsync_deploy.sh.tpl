#!/usr/bin/env bash
set -euo pipefail

fail() {
    echo "error: $1" >&2
    exit 1
}

rsync_rlocation="@RSYNC@"
binary="@BIN@"
label="@LABEL@"
prefix="@PREFIX@"
host="${RSYNC_DEPLOY_HOST:-@HOST@}"
dest="${RSYNC_DEPLOY_DEST:-@DEST@}"

[[ "$dest" != "" ]] || fail "either dest attribute or RSYNC_DEPLOY_DEST env variable need to be set"

[[ ! "$dest" =~ [[:space:]] ]] || fail "destination path must not contain whitespace"
[[ ! "$host" =~ [[:space:]] ]] || fail "host must not contain whitespace"

bin_name=$(basename "$binary")
dst_path="${host:+$host:}$dest"

if [[ -d "$0.runfiles" ]]; then
    runfiles="$0.runfiles"
elif [[ -n "${RUNFILES_DIR:-}" ]]; then
    runfiles="$RUNFILES_DIR"
else
    echo "rules_rsync: cannot find runfiles of $0" >&2
    exit 2
fi

[[ -z "$host" ]] && mkdir -p "$dest"

rsync="$runfiles/$rsync_rlocation"

# Deploy the binary's runfiles. _repo_mapping is excluded so that --delete doesn't remove the copy
# deployed below on every run.
"$rsync" --recursive --times --links --copy-unsafe-links \
    --exclude=/_repo_mapping --mkpath --delete "$@" \
    "$runfiles/$prefix/" "$dst_path/$bin_name.runfiles/"

# The repo mapping is generated for the root of the runfiles tree.
if [[ -e "$runfiles/_repo_mapping" ]]; then
    "$rsync" --times --copy-links "$@" "$runfiles/_repo_mapping" "$dst_path/$bin_name.runfiles/_repo_mapping"
fi

# Deploy the launcher living next to the `.runfiles`.
"$rsync" --times --copy-links "$@" "$runfiles/$prefix/$binary" "$dst_path/$bin_name"

echo "Deployed $label to $dst_path."
