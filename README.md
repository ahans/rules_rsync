# rules_rsync

[![CI](https://github.com/ahans/rules_rsync/actions/workflows/main.yml/badge.svg)](https://github.com/ahans/rules_rsync/actions/workflows/main.yml)

Simple ruleset to enable deployment via `rsync`.
Also supports cross-platform deployment (if the repo's toolchains support it).

## Usage

Add the following to `MODULE.bazel` (updated to use the commit hash you want):

```starlark
bazel_dep(name = "rules_rsync", dev_dependency = True)

archive_override(
    module_name = "rules_rsync",
    urls = ["https://github.com/ahans/rules_rsync/archive/e17c8dbdbdac98f8ec15dad26aa0631899115004.tar.gz"],
    strip_prefix = "rules_rsync-e17c8dbdbdac98f8ec15dad26aa0631899115004",
    integrity = "sha256-<FILL_IN>",
)
```

Then you can use `rsync_deploy` to create a deployment target for an existing binary:

```starlark
load("@rules_rsync//rsync:defs.bzl", "rsync_deploy")

# Definition of some executable target `app`
# ...

# Regular deployment target, same architecture as build host
rsync_deploy(
    name = "app_deploy",
    binary = ":app",
    host = "robot.domain.tld",
    dest = "/home/user/deployments",
)
```

You can then `bazel run //foo/bar:app_deploy` to have Bazel build and sync the target using `rsync`.

`host` and `dest` are optional. They can be provided via `RSYNC_DEPLOY_HOST` and `RSYNC_DEPLOY_DEST` environment variables as well.
The following would be equivalent to the `bazel run` above:

```sh
RSYNC_DEPLOY_HOST=robot.domain.tld RSYNC_DEPLOY_DEST=/home/user/deployments bazel run //foo/bar:app_deploy
```

If both, attributes (`host`, `dest`) and environment variables (`RSYNC_DEPLOY_HOST`, `RSYNC_DEPLOY_DEST`), are given, the environment variables are used.
If `RSYNC_DEPLOY_HOST`/`host` is empty, deployment happens on the local machine.

The destination path must not start with `~` (it is not expanded).
For remote deployment, use an absolute path or one relative to the remote user's home directory (e.g. `deployments` instead of `~/deployments`).
For local deployment, the path must be absolute.

Extra arguments for `rsync` can be passed via `RSYNC_DEPLOY_ARGS` (simple, whitespace-separated arguments only):

```sh
RSYNC_DEPLOY_ARGS="--dry-run -v" bazel run //foo/bar:app_deploy
```

`RSYNC_DEPLOY_ARGS` must not contain newlines.

Deploy targets take no command-line arguments.
For connection settings (port, user, key), use `~/.ssh/config`: it applies to both `rsync` and the `ssh` call used for running (see below).

### Deploy and run

`rsync_deploy_and_run` creates two targets: `<name>.deploy` (same as `rsync_deploy`) and `<name>.run`, which deploys and then runs the deployed binary (via `ssh` on `host`, or locally if no host is set):

```starlark
load("@rules_rsync//rsync:defs.bzl", "rsync_deploy_and_run")

rsync_deploy_and_run(
    name = "app_rsync",  # creates :app_rsync.deploy and :app_rsync.run
    binary = ":app",
    host = "robot.domain.tld",
    dest = "/home/user/deployments",
    binary_args = ["--verbose"],  # optional, always passed to the binary
)
```

```sh
bazel run //foo/bar:app_rsync.run -- --some-arg value
```

Arguments after `--` are passed to the binary, after `binary_args`.
Unlike Bazel's built-in `args`, `binary_args` also apply when the run target is not started via `bazel run` (e.g. as a test dependency).
The `RSYNC_DEPLOY_*` environment variables apply to both steps.
If you already have an `rsync_deploy` target, or want several run targets for one deployment (e.g. with different `binary_args`), use `rsync_run` directly:

```starlark
load("@rules_rsync//rsync:defs.bzl", "rsync_run")

rsync_run(
    name = "app_run_debug",
    deploy = ":app_deploy",
    binary_args = ["--debug"],
)
```

`ssh` allocates a terminal (`-t`) only when stdin, stdout and stderr are all terminals, so `Ctrl-C` stops the remote process in interactive use, while redirected output stays clean.
With a terminal, the remote process's stdout and stderr are merged.
If `RSYNC_DEPLOY_ARGS` contains `--dry-run`/`-n`, the run target only does the rsync dry run and doesn't start the binary.

See [test/BUILD.bazel](test/BUILD.bazel) for more examples.

## Current limitations

* `rsync` 3.2.3 or newer needs to be installed on the deployment target (locally, a hermetic `rsync` built by Bazel is used)
* only Linux and macOS are tested; Windows won't work
* running a remote binary requires `ssh` on the build host and a POSIX shell on the deployment target (any `sh`-compatible login shell)
