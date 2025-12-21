//! Runtime update checking example.

const std = @import("std");
const updater = @import("updater");

pub fn main() !void {
    var gpa = std.heap.GeneralPurposeAllocator(.{}){};
    defer _ = gpa.deinit();
    const allocator = gpa.allocator();

    std.debug.print("\n", .{});
    std.debug.print("updater.zig - Runtime Check Example\n", .{});
    std.debug.print("====================================\n\n", .{});

    std.debug.print("--- Example 1: Foreground Check ---\n", .{});
    const fg_result = updater.checkForUpdates(allocator, .{
        .enabled = true,
        .timeout_ms = 10000,
        .provider = updater.providers.github,
        .owner = "muhammad-fiaz",
        .repo = "updater.zig",
        .current_version = "0.0.1",
        .comparator = updater.version.semantic,
        .messages = .{
            .show_update_available = true,
            .show_up_to_date = true,
            .up_to_date_message = "You're running the latest version.",
            .update_command = "zig fetch --save <url>",
        },
    }) catch |err| {
        std.debug.print("Check failed: {}\n\n", .{err});
        continueExamples(allocator);
        return;
    };
    printResult(fg_result);

    continueExamples(allocator);
}

fn continueExamples(allocator: std.mem.Allocator) void {
    std.debug.print("--- Example 2: Auto-Update Workflow ---\n", .{});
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
            .install_command = "zig build install -Doptimize=ReleaseSafe",
            .pre_update_command = "echo Backing up...",
            .post_update_command = "echo Update complete!",
        },
    });
    defer auto_updater.deinit();

    std.debug.print("Auto-update config:\n", .{});
    std.debug.print("  Enabled: {}\n", .{auto_updater.config.auto_update.enabled});
    std.debug.print("  Auto-download: {}\n", .{auto_updater.config.auto_update.auto_download});
    std.debug.print("  Prompt first: {}\n", .{auto_updater.config.auto_update.prompt_before_update});
    std.debug.print("  Backup: {}\n", .{auto_updater.config.auto_update.backup_current});
    if (auto_updater.config.auto_update.install_command) |cmd| {
        std.debug.print("  Install: {s}\n", .{cmd});
    }
    std.debug.print("\n", .{});

    std.debug.print("--- Example 3: Semi-Manual Update ---\n", .{});
    const semi_result = updater.checkForUpdates(allocator, .{
        .provider = updater.providers.github,
        .owner = "muhammad-fiaz",
        .repo = "updater.zig",
        .current_version = "0.0.1",
        .auto_update = .{
            .enabled = true,
            .prompt_before_update = true,
        },
    }) catch |err| {
        std.debug.print("Check failed: {}\n\n", .{err});
        printBackground();
        return;
    };

    if (semi_result.has_update) {
        std.debug.print("Update: {s} -> {s}\n", .{
            semi_result.current_version,
            semi_result.latest_version orelse "unknown",
        });
        std.debug.print("Prompt user here in real app\n", .{});
    } else if (semi_result.skipped) {
        std.debug.print("Skipped: {s}\n", .{@tagName(semi_result.skip_reason)});
    }
    std.debug.print("\n", .{});

    printBackground();
}

fn printBackground() void {
    std.debug.print("--- Example 4: Background Checking ---\n", .{});
    std.debug.print("Background config:\n", .{});
    std.debug.print("  Interval: 3600s\n", .{});
    std.debug.print("  Callback: configured\n", .{});
    std.debug.print("  Silent: true\n\n", .{});

    std.debug.print("====================================\n", .{});
    std.debug.print("Runtime Examples Complete!\n", .{});
    std.debug.print("====================================\n\n", .{});
}

fn printResult(result: updater.UpdateResult) void {
    if (result.has_update) {
        std.debug.print("Update available!\n", .{});
        std.debug.print("  Current: {s}\n", .{result.current_version});
        if (result.latest_version) |v| {
            std.debug.print("  Latest:  {s}\n", .{v});
        }
    } else if (result.skipped) {
        std.debug.print("Check skipped: {s}\n", .{@tagName(result.skip_reason)});
    } else {
        std.debug.print("You're on the latest version\n", .{});
    }
    std.debug.print("\n", .{});
}
