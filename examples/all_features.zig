//! Comprehensive example demonstrating all updater.zig features.

const std = @import("std");
const updater = @import("updater");

pub fn main() !void {
    var gpa = std.heap.GeneralPurposeAllocator(.{}){};
    defer _ = gpa.deinit();
    const allocator = gpa.allocator();

    std.debug.print("\n", .{});
    std.debug.print("============================================\n", .{});
    std.debug.print("updater.zig - Complete Feature Demonstration\n", .{});
    std.debug.print("============================================\n", .{});
    std.debug.print("Library: {s} v{s}\n", .{ updater.NAME, updater.VERSION });
    std.debug.print("Repository: {s}\n", .{updater.REPOSITORY});
    std.debug.print("Documentation: {s}\n", .{updater.DOCS_URL});
    std.debug.print("============================================\n\n", .{});

    // 1. Basic Update Checks
    std.debug.print("=== 1. BASIC UPDATE CHECKS ===\n\n", .{});

    std.debug.print("1.1 GitHub Quick Check\n", .{});
    demoGitHubCheck(allocator);

    std.debug.print("1.2 GitLab Quick Check\n", .{});
    demoGitLabCheck(allocator);

    std.debug.print("1.3 Codeberg Quick Check\n", .{});
    demoCodebergCheck(allocator);

    // 2. Version Comparison
    std.debug.print("=== 2. VERSION COMPARISON ===\n\n", .{});
    demoVersionComparison(allocator);

    // 3. Custom Providers
    std.debug.print("=== 3. CUSTOM PROVIDERS ===\n\n", .{});
    demoCustomProviders(allocator);

    // 4. Message Configuration
    std.debug.print("=== 4. MESSAGE CONFIGURATION ===\n\n", .{});
    demoMessageConfig(allocator);

    // 5. Auto-Update Configuration
    std.debug.print("=== 5. AUTO-UPDATE CONFIGURATION ===\n\n", .{});
    demoAutoUpdate(allocator);

    // 6. Config Builder
    std.debug.print("=== 6. CONFIG BUILDER (FLUENT API) ===\n\n", .{});
    demoConfigBuilder();

    // 7. Error Handling
    std.debug.print("=== 7. ERROR HANDLING ===\n\n", .{});
    demoErrorHandling(allocator);

    // Summary
    std.debug.print("============================================\n", .{});
    std.debug.print("All features demonstrated successfully!\n", .{});
    std.debug.print("============================================\n", .{});
    std.debug.print("For more examples: {s}\n\n", .{updater.DOCS_URL});
}

fn demoGitHubCheck(allocator: std.mem.Allocator) void {
    const result = updater.checkGitHub(
        allocator,
        "muhammad-fiaz",
        "updater.zig",
        "0.0.1",
    ) catch |err| {
        std.debug.print("  Error: {}\n\n", .{err});
        return;
    };
    printResult("GitHub", result);
}

fn demoGitLabCheck(allocator: std.mem.Allocator) void {
    const result = updater.checkGitLab(
        allocator,
        "gitlab-org",
        "gitlab",
        "0.0.1",
    ) catch |err| {
        std.debug.print("  Error: {}\n\n", .{err});
        return;
    };
    printResult("GitLab", result);
}

fn demoCodebergCheck(allocator: std.mem.Allocator) void {
    const result = updater.checkCodeberg(
        allocator,
        "codeberg",
        "community",
        "0.0.1",
    ) catch |err| {
        std.debug.print("  Error: {}\n\n", .{err});
        return;
    };
    printResult("Codeberg", result);
}

fn demoVersionComparison(allocator: std.mem.Allocator) void {
    std.debug.print("2.1 Semantic Versioning\n", .{});
    compareAndPrint(allocator, updater.version.semantic, "1.0.0", "1.0.1", "SemVer");
    compareAndPrint(allocator, updater.version.semantic, "2.0.0", "1.9.9", "SemVer");
    compareAndPrint(allocator, updater.version.semantic, "1.0.0-alpha", "1.0.0", "SemVer");

    std.debug.print("\n2.2 Custom Format (0.01.1-release)\n", .{});
    compareAndPrint(allocator, updater.version.custom_format, "0.01.1-alpha", "0.01.1-release", "Custom");
    compareAndPrint(allocator, updater.version.custom_format, "0.01.1-release", "0.01.1-beta", "Custom");

    std.debug.print("\n2.3 Numeric Versioning\n", .{});
    compareAndPrint(allocator, updater.version.numeric, "1.2", "1.10", "Numeric");
    compareAndPrint(allocator, updater.version.numeric, "2.0", "1.999", "Numeric");

    std.debug.print("\n2.4 Date-Based Versioning (CalVer)\n", .{});
    compareAndPrint(allocator, updater.version.date_based, "2024.01.01", "2024.12.31", "CalVer");

    std.debug.print("\n2.5 Suffix Priority\n", .{});
    std.debug.print("  release(100) > stable(99) > rc(50) > beta(30) > alpha(20) > dev(10)\n\n", .{});
}

fn demoCustomProviders(allocator: std.mem.Allocator) void {
    _ = allocator;

    std.debug.print("3.1 Self-Hosted Gitea\n", .{});
    const gitea = updater.providers.gitea("https://git.mycompany.com");
    std.debug.print("  Provider: {s}\n", .{gitea.name});
    std.debug.print("  Base URL: {s}\n\n", .{gitea.base_url.?});

    std.debug.print("3.2 Self-Hosted GitLab\n", .{});
    const gitlab = updater.providers.selfHostedGitlab("https://gitlab.internal.com");
    std.debug.print("  Provider: {s}\n\n", .{gitlab.name});

    std.debug.print("3.3 Built-in Providers\n", .{});
    std.debug.print("  - {s}\n", .{updater.providers.github.name});
    std.debug.print("  - {s}\n", .{updater.providers.gitlab.name});
    std.debug.print("  - {s}\n\n", .{updater.providers.codeberg.name});
}

fn demoMessageConfig(allocator: std.mem.Allocator) void {
    std.debug.print("4.1 Custom Messages\n", .{});
    const result = updater.checkForUpdates(allocator, .{
        .provider = updater.providers.github,
        .owner = "muhammad-fiaz",
        .repo = "updater.zig",
        .current_version = "0.0.1",
        .messages = .{
            .show_update_available = true,
            .show_up_to_date = true,
            .show_skipped = true,
            .show_errors = true,
            .update_available_message = "New version available!",
            .up_to_date_message = "You're on the latest version.",
            .error_message = "Could not check for updates.",
            .message_prefix = "[MyApp]",
            .message_suffix = "---",
            .custom_download_url = "https://example.com/download",
            .update_command = "zig fetch --save <url>",
            .silent = false,
        },
    }) catch |err| {
        std.debug.print("  Error: {}\n\n", .{err});
        return;
    };

    const message = updater.formatUpdateMessage(allocator, result, .{
        .provider = updater.providers.github,
        .owner = "muhammad-fiaz",
        .repo = "updater.zig",
        .current_version = "0.0.1",
        .messages = .{
            .show_skipped = true,
        },
    }) catch {
        std.debug.print("  Error formatting message\n\n", .{});
        return;
    };
    defer allocator.free(message);

    if (message.len > 0) {
        std.debug.print("  Formatted: {s}\n", .{message});
    } else {
        std.debug.print("  (Silent or no message)\n\n", .{});
    }

    std.debug.print("4.2 Silent Mode\n", .{});
    std.debug.print("  .messages = .{{ .silent = true }}\n", .{});
    std.debug.print("  Result: No output\n\n", .{});
}

fn demoAutoUpdate(allocator: std.mem.Allocator) void {
    std.debug.print("5.1 AutoUpdater Class\n", .{});

    var auto_updater = updater.AutoUpdater.init(allocator, .{
        .provider = updater.providers.github,
        .owner = "muhammad-fiaz",
        .repo = "updater.zig",
        .current_version = "0.0.1",
        .auto_update = .{
            .enabled = true,
            .auto_download = true,
            .auto_install = false,
            .prompt_before_update = true,
            .backup_current = true,
            .verify_checksum = true,
            .download_dir = null,
            .expected_checksum = null,
            .install_command = "zig build install -Doptimize=ReleaseSafe",
            .pre_update_command = "echo Preparing update...",
            .post_update_command = "echo Update complete!",
            .restart_after_update = false,
            .restart_command = null,
        },
    });
    defer auto_updater.deinit();

    std.debug.print("  Config:\n", .{});
    std.debug.print("    enabled: {}\n", .{auto_updater.config.auto_update.enabled});
    std.debug.print("    auto_download: {}\n", .{auto_updater.config.auto_update.auto_download});
    std.debug.print("    auto_install: {}\n", .{auto_updater.config.auto_update.auto_install});
    std.debug.print("    prompt_before_update: {}\n", .{auto_updater.config.auto_update.prompt_before_update});
    std.debug.print("    backup_current: {}\n", .{auto_updater.config.auto_update.backup_current});
    std.debug.print("    verify_checksum: {}\n", .{auto_updater.config.auto_update.verify_checksum});
    if (auto_updater.config.auto_update.install_command) |cmd| {
        std.debug.print("    install_command: {s}\n", .{cmd});
    }
    std.debug.print("\n", .{});

    std.debug.print("5.2 Available Methods\n", .{});
    std.debug.print("  - checkAndUpdate() : Check and optionally update\n", .{});
    std.debug.print("  - download()       : Download update file\n", .{});
    std.debug.print("  - install()        : Install downloaded update\n", .{});
    std.debug.print("  - backupCurrent()  : Backup current executable\n", .{});
    std.debug.print("  - rollback()       : Restore from backup\n", .{});
    std.debug.print("  - cleanup()        : Remove temporary files\n\n", .{});

    std.debug.print("5.3 Update Workflows\n", .{});
    std.debug.print("  Manual:     prompt_before_update=true, auto_download=false\n", .{});
    std.debug.print("  Semi-Auto:  prompt_before_update=true, auto_download=true\n", .{});
    std.debug.print("  Full Auto:  prompt_before_update=false, auto_install=true\n\n", .{});
}

fn demoConfigBuilder() void {
    std.debug.print("6.1 Fluent API\n", .{});

    var builder = updater.configBuilder();
    const config = builder
        .provider(updater.providers.github)
        .owner("muhammad-fiaz")
        .repo("updater.zig")
        .currentVersion("0.0.1")
        .customMessage("Update available!")
        .customDownloadUrl("https://github.com/muhammad-fiaz/updater.zig/releases")
        .updateCommand("zig fetch --save <url>")
        .enableAutoUpdate()
        .silentMode()
        .build() catch |err| {
        std.debug.print("  Error: {}\n\n", .{err});
        return;
    };

    std.debug.print("  Built config:\n", .{});
    std.debug.print("    owner: {s}\n", .{config.owner});
    std.debug.print("    repo: {s}\n", .{config.repo});
    std.debug.print("    current_version: {s}\n", .{config.current_version});
    std.debug.print("    silent: {}\n", .{config.messages.silent});
    std.debug.print("    auto_update: {}\n", .{config.auto_update.enabled});
    std.debug.print("\n", .{});
}

fn demoErrorHandling(allocator: std.mem.Allocator) void {
    std.debug.print("7.1 Graceful Error Handling\n", .{});

    const result = updater.checkForUpdates(allocator, .{
        .provider = updater.providers.github,
        .owner = "nonexistent-user-xyz",
        .repo = "nonexistent-repo",
        .current_version = "1.0.0",
    }) catch |err| {
        std.debug.print("  Caught error: {}\n", .{err});
        std.debug.print("  Handle: Show fallback message or retry later\n\n", .{});
        return;
    };

    if (result.error_message) |msg| {
        std.debug.print("  Error message: {s}\n\n", .{msg});
    }

    std.debug.print("7.2 Error Types\n", .{});
    std.debug.print("  - ConnectionFailed: Network error\n", .{});
    std.debug.print("  - RateLimited: API rate limit exceeded\n", .{});
    std.debug.print("  - ParseError: Invalid JSON response\n", .{});
    std.debug.print("  - InvalidUrl: Malformed URL\n", .{});
    std.debug.print("  - ChecksumMismatch: Download verification failed\n\n", .{});
}

fn printResult(provider_name: []const u8, result: updater.UpdateResult) void {
    std.debug.print("  Provider: {s}\n", .{provider_name});
    if (result.has_update) {
        std.debug.print("  Status: Update available\n", .{});
        if (result.latest_version) |v| {
            std.debug.print("  Latest: {s}\n", .{v});
        }
    } else if (result.skipped) {
        std.debug.print("  Status: Skipped ({s})\n", .{@tagName(result.skip_reason)});
    } else {
        std.debug.print("  Status: Up to date\n", .{});
    }
    std.debug.print("\n", .{});
}

fn compareAndPrint(
    allocator: std.mem.Allocator,
    comparator: updater.version.VersionComparator,
    local: []const u8,
    remote: []const u8,
    name: []const u8,
) void {
    const result = updater.version.compareVersions(allocator, comparator, local, remote) catch .unknown;
    std.debug.print("  [{s}] {s} vs {s} -> {s}\n", .{ name, local, remote, @tagName(result) });
}
