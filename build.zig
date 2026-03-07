const std = @import("std");

pub fn build(b: *std.Build) void {
    const target = b.standardTargetOptions(.{});
    const optimize = b.standardOptimizeOption(.{});

    const tinyexrC = b.dependency("tinyexr", .{});

    const mod = b.addModule("tinyexr", .{
        .root_source_file = b.path("src/lib.zig"),
        .target = target,
        .optimize = optimize,
    });

    mod.addIncludePath(tinyexrC.path(""));
    mod.addIncludePath(tinyexrC.path("deps/miniz"));

    mod.addCSourceFile(.{
        .file = tinyexrC.path("tinyexr_c_impl.c"),
        .flags = &.{},
    });

    mod.addCSourceFile(.{
        .file = tinyexrC.path("deps/miniz/miniz.c"),
        .flags = &.{},
    });

    mod.link_libc = true;

    const modTests = b.addTest(.{
        .root_module = mod,
    });

    const runModTests = b.addRunArtifact(modTests);
    const stepModTests = b.step("test", "Run tinyexr tests");

    if (b.lazyDependency("openexr-images", .{})) |openexr_images| {
        const testOptions = b.addOptions();
        testOptions.addOptionPath("test_image_path", openexr_images.path(""));

        const integrationMod = b.createModule(.{
            .root_source_file = b.path("src/integration_tests.zig"),
            .target = target,
            .optimize = optimize,
        });
        integrationMod.addImport("tinyexr", mod);
        integrationMod.addOptions("test_options", testOptions);

        const integrationTests = b.addTest(.{
            .root_module = integrationMod,
        });
        const runIntegrationTests = b.addRunArtifact(integrationTests);
        stepModTests.dependOn(&runIntegrationTests.step);
    }
    stepModTests.dependOn(&runModTests.step);
}
