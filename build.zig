const std = @import("std");

pub fn build(b: *std.Build) void {
    const target = b.standardTargetOptions(.{});
    const optimize = b.standardOptimizeOption(.{});

    // Build options for the library
    const enable_update_checker = b.option(bool, "enable_update_checker", "Enable update checker functionality (default: true)") orelse true;
    const allow_build_time_check = b.option(bool, "allow_build_time_check", "Allow build-time update checks (default: true)") orelse true;
    const allow_runtime_check = b.option(bool, "allow_runtime_check", "Allow runtime update checks (default: true)") orelse true;
    const default_timeout_ms = b.option(u64, "default_timeout_ms", "Default HTTP timeout in milliseconds (default: 10000)") orelse 10000;
    const default_interval_seconds = b.option(u64, "default_interval_seconds", "Default check interval in seconds (default: 86400)") orelse 86400;

    // Create build options module
    const options = b.addOptions();
    options.addOption(bool, "enable_update_checker", enable_update_checker);
    options.addOption(bool, "allow_build_time_check", allow_build_time_check);
    options.addOption(bool, "allow_runtime_check", allow_runtime_check);
    options.addOption(u64, "default_timeout_ms", default_timeout_ms);
    options.addOption(u64, "default_interval_seconds", default_interval_seconds);

    // Create the updater module
    const updater_module = b.createModule(.{
        .root_source_file = b.path("src/updater.zig"),
        .target = target,
        .optimize = optimize,
    });
    updater_module.addOptions("build_options", options);

    // Expose the module for external projects
    _ = b.addModule("updater", .{
        .root_source_file = b.path("src/updater.zig"),
    });

    // Examples
    const examples = [_]struct { name: []const u8, path: []const u8 }{
        .{ .name = "basic", .path = "examples/basic.zig" },
        .{ .name = "custom_provider", .path = "examples/custom_provider.zig" },
        .{ .name = "runtime_check", .path = "examples/runtime_check.zig" },
        .{ .name = "version_compare", .path = "examples/version_compare.zig" },
        .{ .name = "all_features", .path = "examples/all_features.zig" },
    };

    inline for (examples) |example| {
        const exe = b.addExecutable(.{
            .name = example.name,
            .root_module = b.createModule(.{
                .root_source_file = b.path(example.path),
                .target = target,
                .optimize = optimize,
            }),
        });
        exe.root_module.addImport("updater", updater_module);

        const install_exe = b.addInstallArtifact(exe, .{});
        const example_step = b.step("example-" ++ example.name, "Build " ++ example.name ++ " example");
        example_step.dependOn(&install_exe.step);

        const run_exe = b.addRunArtifact(exe);
        run_exe.step.dependOn(&install_exe.step);
        const run_step = b.step("run-" ++ example.name, "Run " ++ example.name ++ " example");
        run_step.dependOn(&run_exe.step);
    }

    // Create run-all-examples step
    const run_all_examples = b.step("run-all-examples", "Run all examples sequentially");
    var previous_run_step: ?*std.Build.Step = null;

    inline for (examples) |example| {
        const exe = b.addExecutable(.{
            .name = "run-all-" ++ example.name,
            .root_module = b.createModule(.{
                .root_source_file = b.path(example.path),
                .target = target,
                .optimize = optimize,
            }),
        });
        exe.root_module.addImport("updater", updater_module);

        const install_exe = b.addInstallArtifact(exe, .{});
        const run_exe = b.addRunArtifact(exe);
        run_exe.step.dependOn(&install_exe.step);

        if (previous_run_step) |prev| {
            run_exe.step.dependOn(prev);
        }
        previous_run_step = &run_exe.step;
    }

    if (previous_run_step) |last| {
        run_all_examples.dependOn(last);
    }

    // Backward compatibility: "example" runs basic example
    const basic_exe = b.addExecutable(.{
        .name = "example",
        .root_module = b.createModule(.{
            .root_source_file = b.path("examples/basic.zig"),
            .target = target,
            .optimize = optimize,
        }),
    });
    basic_exe.root_module.addImport("updater", updater_module);
    const run_basic = b.addRunArtifact(basic_exe);
    const example_step = b.step("example", "Run basic example");
    example_step.dependOn(&run_basic.step);

    // Alias: "examples" runs all examples
    const examples_step = b.step("examples", "Run all examples");
    examples_step.dependOn(run_all_examples);

    // Unit tests
    const tests = b.addTest(.{
        .root_module = b.createModule(.{
            .root_source_file = b.path("src/updater.zig"),
            .target = target,
            .optimize = optimize,
        }),
    });
    tests.root_module.addOptions("build_options", options);

    const run_tests = b.addRunArtifact(tests);
    const test_step = b.step("test", "Run unit tests");
    test_step.dependOn(&run_tests.step);

    // Provider tests
    const provider_tests = b.addTest(.{
        .root_module = b.createModule(.{
            .root_source_file = b.path("src/providers/github.zig"),
            .target = target,
            .optimize = optimize,
        }),
    });
    const run_provider_tests = b.addRunArtifact(provider_tests);

    // Version tests
    const version_tests = b.addTest(.{
        .root_module = b.createModule(.{
            .root_source_file = b.path("src/version.zig"),
            .target = target,
            .optimize = optimize,
        }),
    });
    const run_version_tests = b.addRunArtifact(version_tests);

    // Comprehensive test-all step
    const test_all_step = b.step("test-all", "Run all tests and examples sequentially");
    test_all_step.dependOn(&run_tests.step);
    test_all_step.dependOn(&run_provider_tests.step);
    test_all_step.dependOn(&run_version_tests.step);
    test_all_step.dependOn(run_all_examples);

    // Install step for library
    const lib = b.addLibrary(.{
        .name = "updater",
        .linkage = .static,
        .root_module = b.createModule(.{
            .root_source_file = b.path("src/updater.zig"),
            .target = target,
            .optimize = optimize,
        }),
    });
    lib.root_module.addOptions("build_options", options);
    b.installArtifact(lib);
}

/// Build-time update check integration.
/// Call this from your project's build.zig to enable update checking.
pub fn checkForUpdates(b: *std.Build, config: UpdateCheckConfig) void {
    // Check for global opt-out
    if (std.process.getEnvVarOwned(b.allocator, "ZIG_UPDATE_CHECK_DISABLE") catch null) |_| {
        return;
    }

    // Check for CI environment
    if (std.process.getEnvVarOwned(b.allocator, "CI") catch null) |_| {
        return;
    }

    // Create and run the update check step
    const check_step = UpdateCheckStep.create(b, config);
    b.default_step.dependOn(&check_step.step);
}

pub const UpdateCheckConfig = struct {
    owner: []const u8,
    repo: []const u8,
    current_version: []const u8,
    provider: Provider = .github,

    pub const Provider = enum {
        github,
        gitlab,
        codeberg,
    };
};

const UpdateCheckStep = struct {
    step: std.Build.Step,
    config: UpdateCheckConfig,

    pub fn create(b: *std.Build, config: UpdateCheckConfig) *UpdateCheckStep {
        const self = b.allocator.create(UpdateCheckStep) catch @panic("OOM");
        self.* = .{
            .step = std.Build.Step.init(.{
                .id = .custom,
                .name = "update-check",
                .owner = b,
                .makeFn = make,
            }),
            .config = config,
        };
        return self;
    }

    fn make(step: *std.Build.Step, _: std.Build.Step.MakeOptions) anyerror!void {
        const self: *UpdateCheckStep = @fieldParentPtr("step", step);

        // Perform HTTP request to check for updates
        // This is a simplified version - actual implementation would use std.http.Client
        const result = checkRemoteVersion(step.owner.allocator, self.config) catch |err| {
            // Never fail the build, just warn
            std.log.warn("Update check failed: {}", .{err});
            return;
        };

        if (result.has_update) {
            std.log.warn(
                \\
                \\================================================================
                \\  A new version is available!
                \\  Current: {s:<20} Latest: {s:<20}
                \\  Update: {s:<50}
                \\================================================================
                \\
            , .{ self.config.current_version, result.latest_version, result.url });
        }
    }

    const CheckResult = struct {
        has_update: bool,
        latest_version: []const u8,
        url: []const u8,
    };

    fn checkRemoteVersion(_: std.mem.Allocator, _: UpdateCheckConfig) !CheckResult {
        // Placeholder - actual HTTP implementation in runtime module
        return .{
            .has_update = false,
            .latest_version = "0.0.1",
            .url = "",
        };
    }
};
