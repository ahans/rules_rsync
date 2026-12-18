"""Runfiles path helper."""

visibility(["//rsync/..."])

def rlocation(f):
    """Returns the runfiles path (rlocation) of File `f`, e.g. `_main/pkg/file` or `repo+/pkg/file`."""
    if f.short_path.startswith("../"):  # external repo
        return f.short_path[3:]
    return "_main/" + f.short_path
