//! Basic example demonstrating all updater.zig features.

const std = @import("std");
const updater = @import("updater");

pub fn main() !void {
    var gpa = std.heap.GeneralPurposeAllocator(.{}){};
    defer _ = gpa.deinit();
    const allocator = gpa.allocator();

    std.debug.print("\n", .{});
    std.debug.print("updater.zig - Basic Example\n", .{});
    std.debug.print("============================\n", .{});
    std.debug.print("Library: {s} v{s}\n", .{ updater.NAME, updater.VERSION });
    std.debug.print("Docs: {s}\n\n", .{updater.DOCS_URL});

    std.debug.print("--- Example 1: Simple Update Check ---\n", .{});
    const simple_result = try updater.checkGitHub(
        allocator,
        "muhammad-fiaz",
        "updater.zig",
        "0.0.1",
    );
    printResult(simple_result);

    std.debug.print("--- Example 2: Custom Messages ---\n", .{});
    const custom_result = try updater.checkForUpdates(allocator, .{
        .provider = updater.providers.github,
        .owner = "muhammad-fiaz",
        .repo = "updater.zig",
        .current_version = "0.0.1",
        .messages = .{
            .show_update_available = true,
            .show_up_to_date = true,
            .show_errors = true,
            .update_available_message = "A new version is available!",
            .up_to_date_message = "You're running the latest version.",
            .message_prefix = "[Update]",
            .custom_download_url = "https://github.com/muhammad-fiaz/updater.zig/releases",
            .update_command = "zig fetch --save <url>",
        },
    });
    updater.printUpdateMessage(custom_result, .{
        .provider = updater.providers.github,
        .owner = "muhammad-fiaz",
        .repo = "updater.zig",
        .current_version = "0.0.1",
        .messages = .{
            .update_available_message = "New version available!",
            .custom_download_url = "https://github.com/muhammad-fiaz/updater.zig/releases",
        },
    });

    std.debug.print("--- Example 3: Custom Version Format ---\n", .{});
    const custom_ver = try updater.checkForUpdates(allocator, .{
        .provider = updater.providers.github,
        .owner = "muhammad-fiaz",
        .repo = "updater.zig",
        .current_version = "0.01.1-release",
        .comparator = updater.version.custom_format,
        .version_format = .{
            .allow_leading_zeros = true,
            .suffix_pattern = "-release",
        },
    });
    std.debug.print("Current: 0.01.1-release\n", .{});
    if (custom_ver.latest_version) |v| {
        std.debug.print("Latest: {s}\n", .{v});
    }
    std.debug.print("\n", .{});

    std.debug.print("--- Example 4: Auto-Update Config ---\n", .{});
    var auto_updater = updater.AutoUpdater.init(allocator, .{
        .provider = updater.providers.github,
        .owner = "muhammad-fiaz",
        .repo = "updater.zig",
        .current_version = "0.0.1",
        .auto_update = .{
            .enabled = true,
            .auto_download = false,
            .auto_install = false,
            .prompt_before_update = true,
            .backup_current = true,
            .verify_checksum = true,
            .install_command = "zig build install",
            .pre_update_command = "echo Preparing...",
            .post_update_command = "echo Done!",
        },
    });
    defer auto_updater.deinit();
    std.debug.print("Auto-update enabled: {}\n", .{auto_updater.config.auto_update.enabled});
    std.debug.print("Auto-download: {}\n", .{auto_updater.config.auto_update.auto_download});
    std.debug.print("Prompt before update: {}\n", .{auto_updater.config.auto_update.prompt_before_update});
    std.debug.print("Backup current: {}\n", .{auto_updater.config.auto_update.backup_current});
    std.debug.print("\n", .{});

    std.debug.print("--- Example 5: Config Builder ---\n", .{});
    var builder = updater.configBuilder();
    const built_config = builder
        .provider(updater.providers.github)
        .owner("muhammad-fiaz")
        .repo("updater.zig")
        .currentVersion("0.0.1")
        .customMessage("New release!")
        .customDownloadUrl("https://github.com/muhammad-fiaz/updater.zig/releases")
        .updateCommand("zig fetch --save <url>")
        .build() catch |err| {
        std.debug.print("Config error: {}\n", .{err});
        return;
    };
    std.debug.print("Built config for: {s}/{s}\n\n", .{ built_config.owner, built_config.repo });

    std.debug.print("--- Example 6: Silent Mode ---\n", .{});
    const silent_result = try updater.checkForUpdates(allocator, .{
        .provider = updater.providers.github,
        .owner = "muhammad-fiaz",
        .repo = "updater.zig",
        .current_version = "0.0.1",
        .messages = .{ .silent = true },
    });
    std.debug.print("Silent check completed. Has update: {}\n\n", .{silent_result.has_update});

    std.debug.print("--- Example 7: Error Handling ---\n", .{});
    const error_result = updater.checkForUpdates(allocator, .{
        .provider = updater.providers.github,
        .owner = "nonexistent-user-xyz",
        .repo = "nonexistent-repo",
        .current_version = "1.0.0",
        .messages = .{
            .show_errors = true,
            .error_message = "Could not check for updates.",
        },
    }) catch |err| {
        std.debug.print("Error: {}\n", .{err});
        std.debug.print("\n", .{});
        printComplete();
        return;
    };
    if (error_result.error_message) |msg| {
        std.debug.print("Message: {s}\n", .{msg});
    }
    std.debug.print("\n", .{});

    printComplete();
}

fn printResult(result: updater.UpdateResult) void {
    if (result.has_update) {
        std.debug.print("Update available: {s}\n", .{result.latest_version orelse "unknown"});
    } else if (result.skipped) {
        std.debug.print("Check skipped: {s}\n", .{@tagName(result.skip_reason)});
    } else {
        std.debug.print("You're on the latest version!\n", .{});
    }
    std.debug.print("\n", .{});
}

fn printComplete() void {
    std.debug.print("============================\n", .{});
    std.debug.print("Examples Complete!\n", .{});
    std.debug.print("============================\n", .{});
    std.debug.print("For more: {s}\n\n", .{updater.DOCS_URL});
}
