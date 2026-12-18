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

[[ $# -eq 0 ]] || fail "$label deploy target takes no arguments; pass rsync args via RSYNC_DEPLOY_ARGS"

# Extra rsync args, word-split (simple args only, e.g. "-v --dry-run")
[[ "${RSYNC_DEPLOY_ARGS:-}" != *$'\n'* ]] || fail "RSYNC_DEPLOY_ARGS must not contain newlines"
read -r -a rsync_args <<< "${RSYNC_DEPLOY_ARGS:-}"

[[ "$dest" != "" ]] || fail "either dest attribute or RSYNC_DEPLOY_DEST env variable need to be set"

[[ ! "$dest" =~ [[:space:]] ]] || fail "destination path must not contain whitespace"
[[ ! "$host" =~ [[:space:]] ]] || fail "host must not contain whitespace"
# Same characters as the check for the host/dest attributes in rsync_deploy.bzl.
[[ "$dest$host" != *[\'\"\$\`\\]* ]] || fail "characters ' \" \$ \` \\ are not supported in dest/host"
[[ "$dest" != "~"* ]] || fail "destination path must not start with '~' (it is not expanded); use a path relative to the remote user's home or an absolute path"
[[ -n "$host" || "$dest" == /* ]] || fail "destination path must be absolute for local deployment"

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

# Deploy the binary's runfiles.
"$rsync" --recursive --times --links --copy-unsafe-links \
    --mkpath --delete ${rsync_args[@]+"${rsync_args[@]}"} \
    "$runfiles/$prefix/" "$dst_path/$bin_name.runfiles/"

# Deploy the launcher living next to the `.runfiles`.
"$rsync" --times --copy-links ${rsync_args[@]+"${rsync_args[@]}"} "$runfiles/$prefix/$binary" "$dst_path/$bin_name"

echo "rsync of $label to $dst_path finished."
