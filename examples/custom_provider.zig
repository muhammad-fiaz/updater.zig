//! Custom provider example with advanced options.

const std = @import("std");
const updater = @import("updater");

const GiteaProvider = struct {
    pub fn create(base_url: []const u8) updater.GitProvider {
        return updater.GitProvider{
            .name = "custom-gitea",
            .buildLatestUrl = buildUrl,
            .parseLatest = parseResponse,
            .headers = &custom_headers,
            .base_url = base_url,
        };
    }

    fn buildUrl(
        allocator: std.mem.Allocator,
        owner: []const u8,
        repo: []const u8,
    ) std.mem.Allocator.Error![]const u8 {
        return std.fmt.allocPrint(
            allocator,
            "https://git.example.com/api/v1/repos/{s}/{s}/releases/latest",
            .{ owner, repo },
        );
    }

    fn parseResponse(
        allocator: std.mem.Allocator,
        body: []const u8,
    ) updater.GitProvider.ParseError!updater.ReleaseInfo {
        const parsed = std.json.parseFromSlice(
            std.json.Value,
            allocator,
            body,
            .{},
        ) catch return error.InvalidJson;
        defer parsed.deinit();

        const root = parsed.value;
        if (root != .object) return error.InvalidFormat;

        const tag_field = root.object.get("tag_name") orelse return error.MissingField;
        if (tag_field != .string) return error.InvalidFormat;
        const tag = allocator.dupe(u8, tag_field.string) catch return error.OutOfMemory;
        errdefer allocator.free(tag);

        const url_field = root.object.get("html_url") orelse return error.MissingField;
        if (url_field != .string) return error.InvalidFormat;
        const url = allocator.dupe(u8, url_field.string) catch return error.OutOfMemory;
        errdefer allocator.free(url);

        var name: ?[]const u8 = null;
        if (root.object.get("name")) |n| {
            if (n == .string) {
                name = allocator.dupe(u8, n.string) catch null;
            }
        }

        var body_text: ?[]const u8 = null;
        if (root.object.get("body")) |b| {
            if (b == .string) {
                body_text = allocator.dupe(u8, b.string) catch null;
            }
        }

        var download_url: ?[]const u8 = null;
        if (root.object.get("assets")) |assets| {
            if (assets == .array and assets.array.items.len > 0) {
                if (assets.array.items[0].object.get("browser_download_url")) |dl| {
                    if (dl == .string) {
                        download_url = allocator.dupe(u8, dl.string) catch null;
                    }
                }
            }
        }

        return updater.ReleaseInfo{
            .tag = tag,
            .url = url,
            .name = name,
            .body = body_text,
            .download_url = download_url,
        };
    }

    const custom_headers = [_]updater.HttpHeader{
        .{ .name = "Accept", .value = "application/json" },
        .{ .name = "User-Agent", .value = "my-app/1.0 updater.zig" },
    };
};

pub fn main() !void {
    var gpa = std.heap.GeneralPurposeAllocator(.{}){};
    defer _ = gpa.deinit();
    const allocator = gpa.allocator();

    std.debug.print("\n", .{});
    std.debug.print("updater.zig - Custom Provider Example\n", .{});
    std.debug.print("======================================\n", .{});
    std.debug.print("\n", .{});

    std.debug.print("--- Example 1: Self-Hosted Gitea ---\n", .{});

    const gitea_provider = updater.providers.gitea("https://git.mycompany.com");
    std.debug.print("Provider: {s}\n", .{gitea_provider.name});
    std.debug.print("Base URL: {s}\n", .{gitea_provider.base_url.?});
    std.debug.print("\n", .{});

    std.debug.print("--- Example 2: Self-Hosted GitLab ---\n", .{});

    const gitlab_provider = updater.providers.selfHostedGitlab("https://gitlab.internal.com");
    std.debug.print("Provider: {s}\n", .{gitlab_provider.name});
    std.debug.print("\n", .{});

    std.debug.print("--- Example 3: Custom Provider ---\n", .{});

    const custom_provider = GiteaProvider.create("https://git.example.com");
    std.debug.print("Custom provider: {s}\n", .{custom_provider.name});
    std.debug.print("\n", .{});

    std.debug.print("--- Example 4: Custom Provider with Full Config ---\n", .{});

    const my_gitea = GiteaProvider.create("https://git.example.com");

    const result = updater.checkForUpdates(allocator, .{
        .provider = my_gitea,
        .owner = "myteam",
        .repo = "myproject",
        .current_version = "1.0.0",
        .auth_token = "your-auth-token",
        .messages = .{
            .update_available_message = "Internal update available!",
            .custom_download_url = "https://git.example.com/myteam/myproject/releases",
            .update_command = "curl -L https://git.example.com/myteam/myproject/releases/latest | bash",
            .message_prefix = "[Internal Tool Update]",
        },
        .auto_update = .{
            .enabled = true,
            .auto_download = true,
            .prompt_before_update = true,
            .install_command = "./install.sh",
            .pre_update_command = "./backup.sh",
            .post_update_command = "./verify.sh",
        },
    }) catch |err| {
        std.debug.print("Check failed (expected): {}\n", .{err});
        std.debug.print("\n", .{});
        std.debug.print("--- Example 5: Available Providers ---\n", .{});
        printProviders(gitea_provider, gitlab_provider);
        return;
    };

    std.debug.print("Update check completed\n", .{});
    _ = result;
    std.debug.print("\n", .{});

    std.debug.print("--- Example 5: Available Providers ---\n", .{});
    printProviders(gitea_provider, gitlab_provider);
}

fn printProviders(gitea_provider: updater.GitProvider, gitlab_provider: updater.GitProvider) void {
    const providers_list = [_]struct { name: []const u8, provider: updater.GitProvider }{
        .{ .name = "GitHub", .provider = updater.providers.github },
        .{ .name = "GitLab", .provider = updater.providers.gitlab },
        .{ .name = "Codeberg", .provider = updater.providers.codeberg },
        .{ .name = "Custom Gitea", .provider = gitea_provider },
        .{ .name = "Custom GitLab", .provider = gitlab_provider },
    };

    for (providers_list) |p| {
        std.debug.print("  - {s} (internal: {s})\n", .{ p.name, p.provider.name });
    }
    std.debug.print("\n", .{});

    std.debug.print("For more custom provider examples, visit:\n", .{});
    std.debug.print("  {s}providers/custom.html\n", .{updater.DOCS_URL});
    std.debug.print("\n", .{});
}
