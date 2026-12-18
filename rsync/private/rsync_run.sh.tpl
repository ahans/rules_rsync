#!/usr/bin/env bash
set -euo pipefail

deploy="@DEPLOY@"
bin_name="@BIN_NAME@"
host="${RSYNC_DEPLOY_HOST:-@HOST@}"
dest="${RSYNC_DEPLOY_DEST:-@DEST@}"
binary_args=(@BINARY_ARGS@)

# Static args first, then command-line args (empty-array-safe for bash 3.2 under set -u).
set -- ${binary_args[@]+"${binary_args[@]}"} "$@"

if [[ -d "$0.runfiles" ]]; then
    runfiles="$0.runfiles"
elif [[ -n "${RUNFILES_DIR:-}" ]]; then
    runfiles="$RUNFILES_DIR"
else
    echo "rules_rsync: cannot find runfiles of $0" >&2
    exit 2
fi

# Deploy (validates host/dest; RSYNC_DEPLOY_* env variables are inherited).
RUNFILES_DIR="$runfiles" "$runfiles/$deploy"

# A dry run (--dry-run, or -n in a cluster of short options like -avn) didn't update the
# deployment, so don't run the binary. RSYNC_DEPLOY_ARGS was validated by the deploy step.
read -r -a rsync_args <<< "${RSYNC_DEPLOY_ARGS:-}"
for arg in ${rsync_args[@]+"${rsync_args[@]}"}; do
    # In a short-option cluster, -B, -e, -@, -T, -f and -M take the rest as their value
    # (e.g. -e/usr/bin/ssh), so stop scanning there. Update if rsync adds such options.
    if [[ "$arg" == "--dry-run" || "$arg" =~ ^-[^-BeT@fM]*n ]]; then
        echo "rsync dry run ($arg): not running $bin_name."
        exit 0
    fi
done

# When $host is unset, simply run the binary.
if [[ -z "$host" ]]; then
    # Unset runfiles env so the deployed binary uses its own runfiles.
    exec env -u RUNFILES_DIR -u RUNFILES_MANIFEST_FILE "$dest/$bin_name" "$@"
fi

# Remote: ssh joins its arguments into one string for the remote shell, so quote each one with
# POSIX single quotes (any sh-compatible shell, all bytes unchanged): it's -> 'it'\''s'.
# The deploy step ensures dest is absolute or relative to the remote user's home (no "~").
sq="'\\''"  # in a variable: quotes in ${var//pat/rep} differ between bash versions
remote_path="$dest/$bin_name"
remote_cmd=$(printf "'%s' " "${remote_path//\'/$sq}" "${@//\'/$sq}")

# PTY only if stdin, stdout and stderr are all terminals: then Ctrl-C reaches the remote process.
# Otherwise output is redirected, and a PTY would merge stderr into stdout and turn \n into \r\n.
ssh_args=()
[[ -t 0 && -t 1 && -t 2 ]] && ssh_args+=(-t)
exec ssh ${ssh_args[@]+"${ssh_args[@]}"} "$host" "$remote_cmd"
