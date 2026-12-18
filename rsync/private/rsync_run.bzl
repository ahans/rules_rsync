"""Implementation of rsync_run rule: run an rsync_deploy target, then the deployed binary."""

load("//rsync/private:rlocation.bzl", "rlocation")
load("//rsync/private:rsync_deploy.bzl", "RsyncDeployInfo")

visibility(["//rsync/..."])

def _shell_quote(s):
    return "'" + s.replace("'", "'\\''") + "'"

def _rsync_run_impl(ctx):
    deploy = ctx.attr.deploy
    rsync_deploy_info = deploy[RsyncDeployInfo]
    deploy_exe = deploy[DefaultInfo].files_to_run.executable

    launcher = ctx.actions.declare_file(ctx.label.name)
    ctx.actions.expand_template(
        template = ctx.file._template,
        output = launcher,
        is_executable = True,
        substitutions = {
            "@DEPLOY@": rlocation(deploy_exe),
            "@HOST@": rsync_deploy_info.host,
            "@DEST@": rsync_deploy_info.dest,
            "@BIN_NAME@": rsync_deploy_info.bin_name,
            "@BINARY_ARGS@": " ".join([_shell_quote(a) for a in ctx.attr.binary_args]),
        },
    )
    return DefaultInfo(
        executable = launcher,
        runfiles = ctx.runfiles(files = [deploy_exe]).merge(deploy[DefaultInfo].default_runfiles),
    )

rsync_run = rule(
    implementation = _rsync_run_impl,
    doc = "Runs an `rsync_deploy` target, then the deployed binary (via ssh, or locally if no host is set).",
    executable = True,
    attrs = {
        "deploy": attr.label(
            mandatory = True,
            executable = True,
            cfg = "target",
            providers = [RsyncDeployInfo],
            doc = "The `rsync_deploy` target to deploy and run.",
        ),
        "binary_args": attr.string_list(
            doc = "Arguments always passed to the binary, before any command-line arguments. Unlike Bazel's `args`, they also apply when not started via `bazel run`.",
        ),
        "_template": attr.label(default = ":rsync_run.sh.tpl", allow_single_file = True),
    },
)
