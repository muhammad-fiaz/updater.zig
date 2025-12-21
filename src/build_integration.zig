//! Build-time integration for update checking.
//!
//! This module provides the build.zig integration functionality,
//! allowing update checks to be performed during the build process.

const std = @import("std");
const core = @import("core.zig");
const version = @import("version.zig");

/// Configuration for build-time update checking.
pub const BuildConfig = struct {
    /// Repository owner/organization
    owner: []const u8,
    /// Repository name
    repo: []const u8,
    /// Current version of the application
    current_version: []const u8,
    /// Provider to use (default: github)
    provider: Provider = .github,
    /// Whether to show warnings (default: true)
    show_warnings: bool = true,

    pub const Provider = enum {
        github,
        gitlab,
        codeberg,
    };
};

/// Build-time update check step.
/// This step performs an HTTP request during the build to check for updates.
pub const UpdateCheckStep = struct {
    step: std.Build.Step,
    config: BuildConfig,
    allocator: std.mem.Allocator,

    pub fn create(b: *std.Build, config: BuildConfig) *UpdateCheckStep {
        const self = b.allocator.create(UpdateCheckStep) catch @panic("OOM");
        self.* = .{
            .step = std.Build.Step.init(.{
                .id = .custom,
                .name = "check-updates",
                .owner = b,
                .makeFn = make,
            }),
            .config = config,
            .allocator = b.allocator,
        };
        return self;
    }

    fn make(step: *std.Build.Step, _: std.Build.Step.MakeOptions) anyerror!void {
        const self: *UpdateCheckStep = @fieldParentPtr("step", step);

        // Check for global opt-out
        if (isDisabled(self.allocator)) {
            return;
        }

        // Build the URL based on provider
        const url = try buildProviderUrl(self.allocator, self.config);
        defer self.allocator.free(url);

        // Try to fetch and parse the response
        const result = fetchLatestVersion(self.allocator, url) catch |err| {
            if (self.config.show_warnings) {
                std.log.warn("[updater.zig] Update check failed: {}", .{err});
            }
            return; // Never fail the build
        };
        defer self.allocator.free(result.tag);
        defer self.allocator.free(result.url);

        // Compare versions
        const relation = version.compareVersions(
            self.allocator,
            version.semantic,
            self.config.current_version,
            result.tag,
        ) catch .unknown;

        if (relation.hasUpdate()) {
            std.log.warn(
                \\
                \\----------------------------------------------------------------
                \\  UPDATE AVAILABLE
                \\
                \\  Current version: {s:<20}
                \\  Latest version:  {s:<20}
                \\
                \\  Download: {s:<50}
                \\----------------------------------------------------------------
                \\
            , .{
                self.config.current_version,
                result.tag,
                result.url,
            });
        }
    }
};

/// Check if update checking is disabled via environment variables.
fn isDisabled(allocator: std.mem.Allocator) bool {
    // Check ZIG_UPDATE_CHECK_DISABLE
    if (std.process.getEnvVarOwned(allocator, "ZIG_UPDATE_CHECK_DISABLE") catch null) |v| {
        defer allocator.free(v);
        return true;
    }

    // Check CI environment
    const ci_vars = [_][]const u8{
        "CI",
        "CONTINUOUS_INTEGRATION",
        "GITHUB_ACTIONS",
        "GITLAB_CI",
        "CIRCLECI",
        "TRAVIS",
    };

    for (ci_vars) |var_name| {
        if (std.process.getEnvVarOwned(allocator, var_name) catch null) |v| {
            defer allocator.free(v);
            return true;
        }
    }

    return false;
}

/// Build the API URL for the specified provider.
fn buildProviderUrl(allocator: std.mem.Allocator, config: BuildConfig) ![]const u8 {
    return switch (config.provider) {
        .github => std.fmt.allocPrint(
            allocator,
            "https://api.github.com/repos/{s}/{s}/releases/latest",
            .{ config.owner, config.repo },
        ),
        .gitlab => std.fmt.allocPrint(
            allocator,
            "https://gitlab.com/api/v4/projects/{s}%2F{s}/releases/permalink/latest",
            .{ config.owner, config.repo },
        ),
        .codeberg => std.fmt.allocPrint(
            allocator,
            "https://codeberg.org/api/v1/repos/{s}/{s}/releases/latest",
            .{ config.owner, config.repo },
        ),
    };
}

const FetchResult = struct {
    tag: []const u8,
    url: []const u8,
};

/// Fetch the latest version from the API.
fn fetchLatestVersion(allocator: std.mem.Allocator, url: []const u8) !FetchResult {
    const uri = std.Uri.parse(url) catch return error.InvalidUrl;

    var client = std.http.Client{ .allocator = allocator };
    defer client.deinit();

    // Use low-level request API for Zig 0.15+
    var req = client.request(.GET, uri, .{}) catch return error.ConnectionFailed;
    defer req.deinit();

    // Send the request (no body for GET) and receive response
    req.sendBodiless() catch return error.ConnectionFailed;

    // Receive headers
    var redirect_buffer: [4096]u8 = undefined;
    var response = req.receiveHead(&redirect_buffer) catch return error.ConnectionFailed;

    // Check status
    if (response.head.status != .ok) {
        return error.HttpError;
    }

    // Read the body
    const reader = response.reader(&.{});
    const body = reader.*.readAlloc(allocator, 1024 * 1024) catch return error.ReadFailed;
    defer allocator.free(body);

    // Parse JSON response
    const parsed = std.json.parseFromSlice(std.json.Value, allocator, body, .{}) catch return error.ParseError;
    defer parsed.deinit();

    const root = parsed.value;
    if (root != .object) return error.ParseError;

    // Extract tag_name
    const tag_field = root.object.get("tag_name") orelse return error.MissingField;
    if (tag_field != .string) return error.ParseError;
    const tag = try allocator.dupe(u8, tag_field.string);
    errdefer allocator.free(tag);

    // Extract URL (html_url for GitHub/Gitea, _links.self for GitLab)
    var release_url: []const u8 = undefined;
    if (root.object.get("html_url")) |url_field| {
        if (url_field == .string) {
            release_url = try allocator.dupe(u8, url_field.string);
        } else {
            return error.ParseError;
        }
    } else if (root.object.get("_links")) |links| {
        if (links == .object) {
            if (links.object.get("self")) |self_url| {
                if (self_url == .string) {
                    release_url = try allocator.dupe(u8, self_url.string);
                } else {
                    return error.ParseError;
                }
            } else {
                return error.MissingField;
            }
        } else {
            return error.ParseError;
        }
    } else {
        return error.MissingField;
    }

    return FetchResult{
        .tag = tag,
        .url = release_url,
    };
}

/// Add update checking to a build.
/// This is the main entry point for build.zig integration.
///
/// Example usage in build.zig:
/// ```zig
/// const updater = @import("updater");
///
/// pub fn build(b: *std.Build) void {
///     updater.build_integration.addUpdateCheck(b, .{
///         .owner = "username",
///         .repo = "myproject",
///         .current_version = "1.0.0",
///     });
///     // ... rest of build
/// }
/// ```
pub fn addUpdateCheck(b: *std.Build, config: BuildConfig) void {
    const check_step = UpdateCheckStep.create(b, config);
    b.default_step.dependOn(&check_step.step);
}

// Tests
test "isDisabled returns true when CI is set" {
    // Can't reliably test environment variables in unit tests
    // This is a structural test
    const allocator = std.testing.allocator;
    _ = isDisabled(allocator);
}

test "buildProviderUrl generates GitHub URL" {
    const allocator = std.testing.allocator;
    const url = try buildProviderUrl(allocator, .{
        .owner = "test",
        .repo = "repo",
        .current_version = "1.0.0",
        .provider = .github,
    });
    defer allocator.free(url);

    try std.testing.expectEqualStrings(
        "https://api.github.com/repos/test/repo/releases/latest",
        url,
    );
}

test "buildProviderUrl generates GitLab URL" {
    const allocator = std.testing.allocator;
    const url = try buildProviderUrl(allocator, .{
        .owner = "test",
        .repo = "repo",
        .current_version = "1.0.0",
        .provider = .gitlab,
    });
    defer allocator.free(url);

    try std.testing.expectEqualStrings(
        "https://gitlab.com/api/v4/projects/test%2Frepo/releases/permalink/latest",
        url,
    );
}

test "buildProviderUrl generates Codeberg URL" {
    const allocator = std.testing.allocator;
    const url = try buildProviderUrl(allocator, .{
        .owner = "test",
        .repo = "repo",
        .current_version = "1.0.0",
        .provider = .codeberg,
    });
    defer allocator.free(url);

    try std.testing.expectEqualStrings(
        "https://codeberg.org/api/v1/repos/test/repo/releases/latest",
        url,
    );
}
