"""Implementation of rsync_deploy rule."""

load("//rsync/private:rlocation.bzl", "rlocation")
load("//rsync/private:transition.bzl", "platform_transition")

visibility(["//rsync/..."])

RsyncDeployInfo = provider(
    doc = "Where an rsync_deploy target deploys to (defaults; env variables may override them at runtime).",
    fields = {
        "host": "Default destination host (empty: local deployment).",
        "dest": "Default destination directory.",
        "bin_name": "File name of the deployed binary inside dest.",
    },
)

def _prefixed_runfiles(ctx, rf, exe_info, prefix):
    """Re-roots runfiles `rf` below `prefix` so they can't collide with other targets' runfiles."""
    root_symlinks = {}
    links = []
    for f in rf.files.to_list():
        path = prefix + "/" + rlocation(f)
        if f.is_symlink:
            # Unresolved symlinks can't be re-rooted directly; copy the link itself.
            link = ctx.actions.declare_symlink("{}.links/{}".format(ctx.label.name, len(root_symlinks)))

            # As an alternative to the shell, we could use `rsync --links` or `cp --no-dereference` from coretutils (via bazel_lib).
            ctx.actions.run_shell(
                inputs = [f],
                outputs = [link],
                command = 'ln -s -- "$(readlink "$1")" "$2"',
                arguments = [f.path, link.path],
            )
            links.append(link)
            f = link
        root_symlinks[path] = f
    for e in rf.symlinks.to_list():
        root_symlinks["{}/_main/{}".format(prefix, e.path)] = e.target_file
    for e in rf.root_symlinks.to_list():
        root_symlinks["{}/{}".format(prefix, e.path)] = e.target_file
    empty_names = rf.empty_filenames.to_list()
    if empty_names:
        empty = ctx.actions.declare_file(ctx.label.name + ".empty")
        ctx.actions.write(empty, "")
        for n in empty_names:
            root_symlinks["{}/_main/{}".format(prefix, n)] = empty
    mapping = exe_info.repo_mapping_manifest
    if mapping:
        root_symlinks[prefix + "/_repo_mapping"] = mapping
    return ctx.runfiles(files = links, root_symlinks = root_symlinks)

def _rsync_deploy_impl(ctx):
    binary = ctx.attr.binary[0]
    exe_info = binary[DefaultInfo].files_to_run
    exe = exe_info.executable

    # Same characters as the runtime check for RSYNC_DEPLOY_HOST/DEST in rsync_deploy.sh.tpl.
    # Here they'd also break the generated script, which embeds host/dest in double quotes.
    for v in [ctx.attr.host, ctx.attr.dest]:
        for c in ["'", "\"", "$", "`", "\\"]:
            if c in v:
                fail("character {} is not supported in dest/host".format(c))
    if ctx.attr.dest.startswith("~"):
        fail("dest must not start with '~' (it is not expanded); use a path relative to the remote user's home or an absolute path")

    deploy_target_prefix = "_rsync_deploy/{}/{}".format(ctx.label.package, ctx.label.name)

    launcher = ctx.actions.declare_file(ctx.label.name)
    ctx.actions.expand_template(
        template = ctx.file._template,
        output = launcher,
        is_executable = True,
        substitutions = {
            "@HOST@": ctx.attr.host,
            "@DEST@": ctx.attr.dest,
            "@BIN@": rlocation(exe),
            "@LABEL@": str(binary.label).replace("@@//", "//"),
            "@PREFIX@": deploy_target_prefix,
            "@RSYNC@": rlocation(ctx.executable._rsync),
        },
    )
    return [
        DefaultInfo(
            executable = launcher,
            runfiles = ctx.runfiles().merge_all([
                _prefixed_runfiles(ctx, binary[DefaultInfo].default_runfiles, exe_info, deploy_target_prefix),
                ctx.attr._rsync[DefaultInfo].default_runfiles,
            ]),
        ),
        RsyncDeployInfo(
            host = ctx.attr.host,
            dest = ctx.attr.dest,
            bin_name = exe.basename,
        ),
    ]

rsync_deploy = rule(
    implementation = _rsync_deploy_impl,
    executable = True,
    attrs = {
        "binary": attr.label(
            mandatory = True,
            executable = True,
            cfg = platform_transition,
        ),
        "platform": attr.label(providers = [platform_common.PlatformInfo]),
        "host": attr.string(),
        "dest": attr.string(),
        "_template": attr.label(default = ":rsync_deploy.sh.tpl", allow_single_file = True),
        "_rsync": attr.label(default = "@rsync//:rsync", executable = True, cfg = "target"),
    },
)
