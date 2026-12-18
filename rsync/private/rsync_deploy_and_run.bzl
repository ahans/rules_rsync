"""rsync_deploy_and_run macro: creates <name>.deploy and <name>.run targets."""

load("//rsync/private:rsync_deploy.bzl", "rsync_deploy")
load("//rsync/private:rsync_run.bzl", "rsync_run")

visibility(["//rsync/..."])

def rsync_deploy_and_run(name, binary, platform = None, host = "", dest = "", binary_args = None, **kwargs):
    """Creates `<name>.deploy` (deploy only) and `<name>.run` (deploy, then run the binary).

    Args:
        name: base name of the generated targets.
        binary: executable target to deploy.
        platform: optional platform to build `binary` for.
        host: destination host (empty: local deployment).
        dest: destination directory.
        binary_args: arguments always passed to the binary by `<name>.run`, before any
            command-line arguments. Unlike Bazel's `args`, they also apply when the run
            target is not started via `bazel run`.
        **kwargs: common attributes (e.g. `tags`, `visibility`) for both targets.
    """
    rsync_deploy(
        name = name + ".deploy",
        binary = binary,
        platform = platform,
        host = host,
        dest = dest,
        **kwargs,
    )
    rsync_run(
        name = name + ".run",
        deploy = ":" + name + ".deploy",
        binary_args = binary_args,
        **kwargs,
    )
