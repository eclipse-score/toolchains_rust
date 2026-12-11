# Copyright (c) 2026 Contributors to the Eclipse Foundation
# SPDX-License-Identifier: Apache-2.0

"""Experimental external Miri test support using public rules_rust providers."""

load("@rules_rust//rust:rust_common.bzl", "rust_common")

def _enabled_impl(_ctx):
    return []

miri_enabled = rule(
    implementation = _enabled_impl,
    build_setting = config.bool(flag = True),
)

def _miri_toolchain_impl(ctx):
    return [platform_common.ToolchainInfo(
        miri = ctx.file.miri,
        sysroot_anchor = ctx.file.sysroot_anchor,
        files = depset(ctx.files.runtime_files + ctx.files.sysroot_files + [ctx.file.miri]),
        env = ctx.attr.env,
    )]

miri_toolchain = rule(
    implementation = _miri_toolchain_impl,
    attrs = {
        "miri": attr.label(allow_single_file = True, mandatory = True),
        "sysroot_anchor": attr.label(allow_single_file = True, mandatory = True),
        "sysroot_files": attr.label(allow_files = True, mandatory = True),
        "runtime_files": attr.label(allow_files = True, mandatory = True),
        "env": attr.string_dict(),
    },
)

def _miri_stdlib_impl(ctx):
    # Match rules_rust's execution-configuration detection; host tools keep their normal sysroot.
    std = ctx.attr.host if "-exec" in ctx.bin_dir.path else ctx.attr.target
    return [std[DefaultInfo], std[rust_common.stdlib_info]]

miri_stdlib = rule(
    implementation = _miri_stdlib_impl,
    attrs = {
        "host": attr.label(mandatory = True),
        "target": attr.label(mandatory = True),
    },
)

_ENABLED = str(Label("//miri:enabled"))

def _compile_for_miri_impl(_settings, _attr):
    return {_ENABLED: True}

_compile_for_miri = transition(
    implementation = _compile_for_miri_impl,
    inputs = [],
    outputs = [_ENABLED],
)

def _quote(value):
    return "'" + value.replace("'", "'\\''") + "'"

def _miri_test_impl(ctx):
    target = ctx.attr.crate[0]
    crate = target[rust_common.crate_info]
    deps = target[rust_common.dep_info]
    tools = ctx.toolchains[str(Label("//miri:toolchain_type"))]
    if crate.rustc_env_files or deps.transitive_build_infos.to_list():
        fail("The external Miri PoC does not yet support build-script environments.")
    if crate.proc_macro_deps.to_list() or deps.transitive_noncrates.to_list():
        fail("The external Miri PoC does not yet support proc macros or native dependencies.")

    args = [
        "--sysroot=" + tools.sysroot_anchor.short_path.rsplit("/", 1)[0],
        "--test",
        "--edition=" + crate.edition,
        "--crate-name=" + crate.name,
        crate.root.short_path,
    ]
    for dep in deps.direct_crates.to_list():
        args.extend(["--extern", dep.name + "=" + dep.dep.output.short_path])
    for directory in sorted({dep.output.dirname: True for dep in deps.transitive_crates.to_list()}):
        # Executable tests run in the runfiles tree, not the build execroot.
        representative = [dep.output for dep in deps.transitive_crates.to_list() if dep.output.dirname == directory][0]
        args.extend(["-L", "dependency=" + representative.short_path.rsplit("/", 1)[0]])
    script = ctx.actions.declare_file(ctx.label.name + ".sh")
    environment = dict(tools.env)
    environment.update(crate.rustc_env)
    environment["MIRI_SYSROOT"] = tools.sysroot_anchor.short_path.rsplit("/", 1)[0]
    exports = ["export {}={}".format(key, _quote(value)) for key, value in environment.items()]
    ctx.actions.write(
        script,
        "#!/usr/bin/env bash\nset -euo pipefail\n" +
        "\n".join(exports) + "\nexec " + _quote(tools.miri.short_path) +
        " " + " ".join([_quote(arg) for arg in args]) + ' "$@"\n',
        is_executable = True,
    )
    runfiles = ctx.runfiles(
        files = [crate.root],
        transitive_files = depset(transitive = [
            tools.files,
            crate.srcs,
            deps.transitive_crate_outputs,
            deps.transitive_data,
        ]),
    ).merge(target[DefaultInfo].default_runfiles)
    return [DefaultInfo(executable = script, runfiles = runfiles)]

miri_test = rule(
    implementation = _miri_test_impl,
    test = True,
    attrs = {
        "crate": attr.label(
            mandatory = True,
            cfg = _compile_for_miri,
            providers = [rust_common.crate_info, rust_common.dep_info],
        ),
        "_allowlist_function_transition": attr.label(
            default = "@bazel_tools//tools/allowlists/function_transition_allowlist",
        ),
    },
    toolchains = [str(Label("//miri:toolchain_type"))],
)
