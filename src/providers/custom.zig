//! Custom provider factory for self-hosted Git instances.
//!
//! This module provides factory functions to create providers for
//! self-hosted Gitea, GitLab, Forgejo, and other Git hosting solutions.

const std = @import("std");
const core = @import("../core.zig");

const GitProvider = core.GitProvider;
const ReleaseInfo = core.ReleaseInfo;
const HttpHeader = core.HttpHeader;

/// Stored base URLs for custom providers.
/// Uses static storage to avoid lifetime issues.
var gitea_base_url: [256]u8 = undefined;
var gitea_base_url_len: usize = 0;
var gitlab_base_url: [256]u8 = undefined;
var gitlab_base_url_len: usize = 0;

const default_headers = [_]HttpHeader{
    .{ .name = "Accept", .value = "application/json" },
    .{ .name = "User-Agent", .value = "updater.zig/0.0.1" },
};

/// Create a custom Gitea/Forgejo provider for self-hosted instances.
///
/// Example:
/// ```zig
/// const myGitea = providers.gitea("https://git.mycompany.com");
/// const result = try updater.checkForUpdates(allocator, .{
///     .provider = myGitea,
///     .owner = "team",
///     .repo = "project",
///     .current_version = "1.0.0",
/// });
/// ```
pub fn createGiteaProvider(base_url: []const u8) GitProvider {
    // Store the base URL
    const len = @min(base_url.len, gitea_base_url.len);
    @memcpy(gitea_base_url[0..len], base_url[0..len]);
    gitea_base_url_len = len;

    return GitProvider{
        .name = "gitea",
        .buildLatestUrl = buildGiteaUrl,
        .parseLatest = parseGiteaResponse,
        .headers = &default_headers,
        .base_url = gitea_base_url[0..gitea_base_url_len],
    };
}

/// Create a custom GitLab provider for self-hosted instances.
///
/// Example:
/// ```zig
/// const myGitlab = providers.selfHostedGitlab("https://gitlab.mycompany.com");
/// ```
pub fn createGitlabProvider(base_url: []const u8) GitProvider {
    // Store the base URL
    const len = @min(base_url.len, gitlab_base_url.len);
    @memcpy(gitlab_base_url[0..len], base_url[0..len]);
    gitlab_base_url_len = len;

    return GitProvider{
        .name = "gitlab-selfhosted",
        .buildLatestUrl = buildGitlabUrl,
        .parseLatest = parseGitlabResponse,
        .headers = &default_headers,
        .base_url = gitlab_base_url[0..gitlab_base_url_len],
    };
}

fn buildGiteaUrl(
    allocator: std.mem.Allocator,
    owner: []const u8,
    repo: []const u8,
) std.mem.Allocator.Error![]const u8 {
    const base = gitea_base_url[0..gitea_base_url_len];
    return std.fmt.allocPrint(
        allocator,
        "{s}/api/v1/repos/{s}/{s}/releases/latest",
        .{ base, owner, repo },
    );
}

fn buildGitlabUrl(
    allocator: std.mem.Allocator,
    owner: []const u8,
    repo: []const u8,
) std.mem.Allocator.Error![]const u8 {
    const base = gitlab_base_url[0..gitlab_base_url_len];
    return std.fmt.allocPrint(
        allocator,
        "{s}/api/v4/projects/{s}%2F{s}/releases/permalink/latest",
        .{ base, owner, repo },
    );
}

fn parseGiteaResponse(
    allocator: std.mem.Allocator,
    body: []const u8,
) GitProvider.ParseError!ReleaseInfo {
    // Gitea API format is similar to GitHub
    const parsed = std.json.parseFromSlice(
        std.json.Value,
        allocator,
        body,
        .{},
    ) catch return error.InvalidJson;
    defer parsed.deinit();

    const root = parsed.value;

    const tag_name = extractString(root, "tag_name") orelse return error.MissingField;
    const html_url = extractString(root, "html_url") orelse return error.MissingField;

    const tag = allocator.dupe(u8, tag_name) catch return error.OutOfMemory;
    errdefer allocator.free(tag);

    const url = allocator.dupe(u8, html_url) catch return error.OutOfMemory;
    errdefer allocator.free(url);

    var name: ?[]const u8 = null;
    if (extractString(root, "name")) |n| {
        name = allocator.dupe(u8, n) catch return error.OutOfMemory;
    }

    const prerelease = extractBool(root, "prerelease") orelse false;
    const draft = extractBool(root, "draft") orelse false;

    return ReleaseInfo{
        .tag = tag,
        .url = url,
        .name = name,
        .prerelease = prerelease,
        .draft = draft,
    };
}

fn parseGitlabResponse(
    allocator: std.mem.Allocator,
    body: []const u8,
) GitProvider.ParseError!ReleaseInfo {
    const parsed = std.json.parseFromSlice(
        std.json.Value,
        allocator,
        body,
        .{},
    ) catch return error.InvalidJson;
    defer parsed.deinit();

    const root = parsed.value;

    const tag_name = extractString(root, "tag_name") orelse return error.MissingField;

    // GitLab uses _links.self for the URL
    const links = if (root == .object) root.object.get("_links") else null;
    const self_url = if (links) |l| extractString(l, "self") else null;
    const html_url = self_url orelse return error.MissingField;

    const tag = allocator.dupe(u8, tag_name) catch return error.OutOfMemory;
    errdefer allocator.free(tag);

    const url = allocator.dupe(u8, html_url) catch return error.OutOfMemory;
    errdefer allocator.free(url);

    var name: ?[]const u8 = null;
    if (extractString(root, "name")) |n| {
        name = allocator.dupe(u8, n) catch return error.OutOfMemory;
    }

    const upcoming = extractBool(root, "upcoming_release") orelse false;

    return ReleaseInfo{
        .tag = tag,
        .url = url,
        .name = name,
        .prerelease = upcoming,
    };
}

fn extractString(value: std.json.Value, key: []const u8) ?[]const u8 {
    if (value != .object) return null;
    const obj = value.object;
    const field = obj.get(key) orelse return null;
    if (field != .string) return null;
    return field.string;
}

fn extractBool(value: std.json.Value, key: []const u8) ?bool {
    if (value != .object) return null;
    const obj = value.object;
    const field = obj.get(key) orelse return null;
    if (field != .bool) return null;
    return field.bool;
}

// Tests
test "createGiteaProvider creates valid provider" {
    const gitea_provider = createGiteaProvider("https://git.example.com");
    try std.testing.expectEqualStrings("gitea", gitea_provider.name);
}

test "createGitlabProvider creates valid provider" {
    const gl_provider = createGitlabProvider("https://gitlab.example.com");
    try std.testing.expectEqualStrings("gitlab-selfhosted", gl_provider.name);
}

test "buildGiteaUrl generates correct URL" {
    _ = createGiteaProvider("https://git.example.com");

    const allocator = std.testing.allocator;
    const url = try buildGiteaUrl(allocator, "owner", "repo");
    defer allocator.free(url);

    try std.testing.expectEqualStrings(
        "https://git.example.com/api/v1/repos/owner/repo/releases/latest",
        url,
    );
}

test "buildGitlabUrl generates correct URL with encoding" {
    _ = createGitlabProvider("https://gitlab.example.com");

    const allocator = std.testing.allocator;
    const url = try buildGitlabUrl(allocator, "owner", "repo");
    defer allocator.free(url);

    try std.testing.expectEqualStrings(
        "https://gitlab.example.com/api/v4/projects/owner%2Frepo/releases/permalink/latest",
        url,
    );
}

test "parseGiteaResponse parses valid response" {
    const allocator = std.testing.allocator;

    const json_response =
        \\{
        \\  "tag_name": "v1.0.0",
        \\  "html_url": "https://git.example.com/owner/repo/releases/v1.0.0",
        \\  "name": "Release 1.0.0"
        \\}
    ;

    var info = try parseGiteaResponse(allocator, json_response);
    defer info.deinit(allocator);

    try std.testing.expectEqualStrings("v1.0.0", info.tag);
}

test "parseGitlabResponse parses valid response" {
    const allocator = std.testing.allocator;

    const json_response =
        \\{
        \\  "tag_name": "v2.0.0",
        \\  "_links": {
        \\    "self": "https://gitlab.example.com/project/-/releases/v2.0.0"
        \\  }
        \\}
    ;

    var info = try parseGitlabResponse(allocator, json_response);
    defer info.deinit(allocator);

    try std.testing.expectEqualStrings("v2.0.0", info.tag);
}
