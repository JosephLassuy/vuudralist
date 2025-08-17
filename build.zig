const std = @import("std");

pub fn build(b: *std.Build) void {
    const target = b.standardTargetOptions(.{});
    const optimize = b.standardOptimizeOption(.{});

    // Optional: enable MuPDF-backed PDF processing (no external commands)
    const with_mupdf = b.option(bool, "with_mupdf", "Enable MuPDF-backed PDF functions (requires system libmupdf)") orelse false;
    const options = b.addOptions();
    options.addOption(bool, "with_mupdf", with_mupdf);

    // Optional: build and install the shared library for FFI consumers
    const build_lib = b.option(bool, "build_lib", "Build and install the shared library artifact") orelse false;

    if (build_lib) {
        // Create a shared library
        const lib = b.addSharedLibrary(.{
            .name = "zigmath",
            .root_source_file = b.path("src/lib.zig"),
            .target = target,
            .optimize = optimize,
        });
        lib.root_module.addOptions("config", options);
        lib.linkLibC();
        if (with_mupdf) {
            lib.linkSystemLibrary("mupdf");
        }

        // Install the library
        b.installArtifact(lib);
    }

    // Create an executable
    const exe = b.addExecutable(.{
        .name = "vuudralist",
        .root_source_file = b.path("src/main.zig"),
        .target = target,
        .optimize = optimize,
    });
    exe.root_module.addOptions("config", options);
    exe.linkLibC();
    if (with_mupdf) {
        exe.linkSystemLibrary("mupdf");
    }

    // Install the executable
    b.installArtifact(exe);

    // Create a test executable
    const main_tests = b.addTest(.{
        .root_source_file = b.path("src/lib.zig"),
        .target = target,
        .optimize = optimize,
    });
    main_tests.root_module.addOptions("config", options);
    main_tests.linkLibC();
    if (with_mupdf) {
        main_tests.linkSystemLibrary("mupdf");
    }

    const run_main_tests = b.addRunArtifact(main_tests);
    const test_step = b.step("test", "Run library tests");
    test_step.dependOn(&run_main_tests.step);
}
