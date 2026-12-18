const std = @import("std");

fn buildGlad(b: *std.Build, target: std.Build.ResolvedTarget, optimize: std.builtin.Optimize) *std.Build.Step.Compile {
    const lib = b.addLibrary(.{
        .name = "glad",
        .linkage = .static,
        .root_module = b.createModule(.{
            .optimize = optimize,
            .link_libc = true,
            .target = target
        })
    });

    lib.root_module.addIncludePath(b.path("extern/glad/include"));

    lib.root_module.addCSourceFiles(.{
        .root = b.path("extern/glad"),
        .files = &.{ "src/glad.c" }
    });

    return lib;
}

fn buildGlfw(b: *std.Build, target: std.Build.ResolvedTarget, optimize: std.builtin.Optimize) *std.Build.Step.Compile {
    const lib = b.addLibrary(.{
        .name = "glfw",
        .linkage = .static,
        .root_module = b.createModule(.{
            .optimize = optimize,
            .link_libc = true,
            .target = target
        })
    });

    lib.root_module.addIncludePath(b.path("extern/glfw/include"));
    lib.root_module.addIncludePath(b.path("extern/glfw/src"));

    lib.root_module.addCSourceFiles(.{
        .root = b.path("extern/glfw"),
        .files = &.{
            "src/init.c",
            "src/input.c",
            "src/vulkan.c",
            "src/window.c",
            "src/monitor.c",
            "src/context.c",
            "src/x11_init.c",
            "src/x11_window.c",
            "src/x11_monitor.c",
            "src/xkb_unicode.c",
            "src/posix_time.c",
            "src/posix_thread.c",
            "src/glx_context.c",
            "src/egl_context.c",
            "src/osmesa_context.c",
            "src/linux_joystick.c",
        }
    });

    lib.root_module.linkSystemLibrary("X11", .{});
    lib.root_module.linkSystemLibrary("Xrandr", .{});
    lib.root_module.linkSystemLibrary("Xinerama", .{});
    lib.root_module.linkSystemLibrary("Xcursor", .{});
    lib.root_module.linkSystemLibrary("pthread", .{});
    lib.root_module.linkSystemLibrary("dl", .{});
    lib.root_module.linkSystemLibrary("m", .{});

    return lib;
}

fn buildImgui(b: *std.Build, target: std.Build.ResolvedTarget, optimize: std.builtin.Optimize) *std.Build.Step.Compile {
    const lib = b.addLibrary(.{
        .name = "imgui",
        .linkage = .static,
        .root_module = b.createModule(.{
            .optimize = optimize,
            .link_libcpp = true,
            .sanitize_c = .off,
            .link_libc = true,
            .target = target
        })
    });

    lib.root_module.addIncludePath(b.path("extern"));
    lib.root_module.addIncludePath(b.path("extern/imgui"));
    lib.root_module.addIncludePath(b.path("extern/glad/include"));
    lib.root_module.addIncludePath(b.path("extern/glfw/include"));

    lib.root_module.addCSourceFiles(.{
        .flags = &.{ "-std=c++11" },
        .root = b.path(""),
        .files = &.{
            "extern/imgui/imgui.cpp",
            "extern/imgui/imgui_draw.cpp",
            "extern/imgui/imgui_widgets.cpp",
            "extern/imgui/imgui_impl_glfw.cpp",
            "extern/imgui/imgui_impl_opengl2.cpp",
            "extern/imgui/imgui_shim.cpp"
        }
    });

    return lib;
}

fn buildDemo(b: *std.Build, target: std.Build.ResolvedTarget, optimize: std.builtin.Optimize) *std.Build.Step.Compile {
    const glad = buildGlad(b, target, optimize);
    const glfw = buildGlfw(b, target, optimize);
    const imgui = buildImgui(b, target, optimize);

    const glad_header = b.addTranslateC(.{
        .root_source_file = b.path("extern/glad/include/glad/glad.h"),
        .optimize = optimize,
        .link_libc = true,
        .target = target
    });

    glad_header.addIncludePath(b.path("extern/glad/include"));

    const glfw_header = b.addTranslateC(.{
        .root_source_file = b.path("extern/glfw/include/GLFW/glfw3.h"),
        .optimize = optimize,
        .link_libc = true,
        .target = target
    });

    glfw_header.addIncludePath(b.path("extern/glfw/include"));
    glfw_header.defineCMacro("GLFW_INCLUDE_NONE", null);

    const imgui_header = b.addTranslateC(.{
        .root_source_file = b.path("extern/imgui/imgui_shim.h"),
        .optimize = optimize,
        .link_libc = true,
        .target = target
    });

    const exe = b.addExecutable(.{
        .name = "box2d_lite",
        .root_module = b.createModule(.{
            .root_source_file = b.path("src/demo.zig"),
            .optimize = optimize,
            .link_libcpp = true,
            .link_libc = true,
            .target = target,
            .imports = &.{
                .{ .name = "glad", .module = glad_header.createModule() },
                .{ .name = "glfw", .module = glfw_header.createModule() },
                .{ .name = "imgui_shim", .module = imgui_header.createModule() },
            }
        })
    });

    exe.root_module.linkLibrary(glad);
    exe.root_module.linkLibrary(glfw);
    exe.root_module.linkLibrary(imgui);

    return exe;
}

fn buildWasm(b: *std.Build, optimize: std.builtin.Optimize) *std.Build.Step.Compile {
    const target = b.resolveTargetQuery(.{
        .os_tag = .freestanding,
        .cpu_arch = .wasm32
    });

    const module = b.createModule(.{
        .root_source_file = b.path("src/wasm.zig"),
        .single_threaded = true,
        .optimize = optimize,
        .target = target
    });

    module.export_symbol_names = &[_][]const u8{
        "init",
        "step",
        "addBox",
        "addCircle",
        "setBodyX",
        "getBodyX",
        "setBodyY",
        "getBodyY",
        "setBodyRotation",
        "getBodyRotation",
        "setBodyVelocity",
        "setBodyAngularVelocity",
        "getContactX",
        "getContactY",
        "reset",
        "deinit"
    };

    const exe = b.addExecutable(.{
        .root_module = module,
        .name = "box2d_lite"
    });

    exe.entry = .disabled;

    return exe;
}

// Although this function looks imperative, it does not perform the build
// directly and instead it mutates the build graph (`b`) that will be then
// executed by an external runner. The functions in `std.Build` implement a DSL
// for defining build steps and express dependencies between them, allowing the
// build runner to parallelize the build automatically (and the cache system to
// know when a step doesn't need to be re-run).
pub fn build(b: *std.Build) void {
    // Standard target options allow the person running `zig build` to choose
    // what target to build for. Here we do not override the defaults, which
    // means any target is allowed, and the default is native. Other options
    // for restricting supported target set are available.
    const target = b.standardTargetOptions(.{});
    // Standard optimization options allow the person running `zig build` to select
    // between Debug, ReleaseSafe, ReleaseFast, and ReleaseSmall. Here we do not
    // set a preferred release mode, allowing the user to decide how to optimize.
    const optimize = b.standardOptimizeOption(.{});
    // It's also possible to define more custom flags to toggle optional features
    // of this build script using `b.option()`. All defined flags (including
    // target and optimize options) will be listed when running `zig build --help`
    // in this directory.

    // Here we define an executable. An executable needs to have a root module
    // which needs to expose a `main` function. While we could add a main function
    // to the module defined above, it's sometimes preferable to split business
    // logic and the CLI into two separate modules.
    //
    // If your goal is to create a Zig library for others to use, consider if
    // it might benefit from also exposing a CLI tool. A parser library for a
    // data serialization format could also bundle a CLI syntax checker, for example.
    //
    // If instead your goal is to create an executable, consider if users might
    // be interested in also being able to embed the core functionality of your
    // program in their own executable in order to avoid the overhead involved in
    // subprocessing your CLI tool.
    //
    // If neither case applies to you, feel free to delete the declaration you
    // don't need and to put everything under a single module.
    const demo_exe = buildDemo(b, target, optimize);
    const wasm_exe = buildWasm(b, optimize);

    // This declares intent for the executable to be installed into the
    // install prefix when running `zig build` (i.e. when executing the default
    // step). By default the install prefix is `zig-out/` but can be overridden
    // by passing `--prefix` or `-p`.
    b.installArtifact(demo_exe);
    b.installArtifact(wasm_exe);

    // This creates a top level step. Top level steps have a name and can be
    // invoked by name when running `zig build` (e.g. `zig build run`).
    // This will evaluate the `run` step rather than the default step.
    // For a top level step to actually do something, it must depend on other
    // steps (e.g. a Run step, as we will see in a moment).
    const demo_step = b.step("run", "Run the demo app");
    const wasm_step = b.step("wasm", "Build the wasm engine");

    // This creates a RunArtifact step in the build graph. A RunArtifact step
    // invokes an executable compiled by Zig. Steps will only be executed by the
    // runner if invoked directly by the user (in the case of top level steps)
    // or if another step depends on it, so it's up to you to define when and
    // how this Run step will be executed. In our case we want to run it when
    // the user runs `zig build run`, so we create a dependency link.
    const demo_cmd = b.addRunArtifact(demo_exe);
    const wasm_cmd = b.addInstallArtifact(wasm_exe, .{});

    demo_step.dependOn(&demo_cmd.step);
    wasm_step.dependOn(&wasm_cmd.step);

    // By making the run step depend on the default step, it will be run from the
    // installation directory rather than directly from within the cache directory.
    demo_cmd.step.dependOn(b.getInstallStep());

    // This allows the user to pass arguments to the application in the build
    // command itself, like this: `zig build run -- arg1 arg2 etc`
    demo_cmd.addPassthruArgs();

    // Just like flags, top level steps are also listed in the `--help` menu.
    //
    // The Zig build system is entirely implemented in userland, which means
    // that it cannot hook into private compiler APIs. All compilation work
    // orchestrated by the build system will result in other Zig compiler
    // subcommands being invoked with the right flags defined. You can observe
    // these invocations when one fails (or you pass a flag to increase
    // verbosity) to validate assumptions and diagnose problems.
    //
    // Lastly, the Zig build system is relatively simple and self-contained,
    // and reading its source code will allow you to master it.
}