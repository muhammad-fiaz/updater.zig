//! GitLab API provider implementation.
//!
//! Uses the GitLab REST API to fetch the latest release information.
//! API endpoint: https://gitlab.com/api/v4/projects/{owner}%2F{repo}/releases/permalink/latest

const std = @import("std");
const core = @import("../core.zig");

const GitProvider = core.GitProvider;
const ReleaseInfo = core.ReleaseInfo;
const HttpHeader = core.HttpHeader;

/// GitLab API provider instance.
pub const provider = GitProvider{
    .name = "gitlab",
    .buildLatestUrl = buildUrl,
    .parseLatest = parseResponse,
    .headers = &headers,
    .base_url = "https://gitlab.com",
};

const headers = [_]HttpHeader{
    .{ .name = "Accept", .value = "application/json" },
    .{ .name = "User-Agent", .value = "updater.zig/0.0.1" },
};

/// Build the GitLab API URL for fetching the latest release.
/// Note: GitLab requires URL-encoded project path (owner/repo -> owner%2Frepo)
fn buildUrl(
    allocator: std.mem.Allocator,
    owner: []const u8,
    repo: []const u8,
) std.mem.Allocator.Error![]const u8 {
    return std.fmt.allocPrint(
        allocator,
        "https://gitlab.com/api/v4/projects/{s}%2F{s}/releases/permalink/latest",
        .{ owner, repo },
    );
}

/// Parse GitLab API response and extract release information.
fn parseResponse(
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

    // Extract required fields
    // GitLab uses "tag_name" for the tag
    const tag_name = extractString(root, "tag_name") orelse return error.MissingField;

    // GitLab uses "_links.self" for the release URL
    const links = if (root == .object) root.object.get("_links") else null;
    const self_url = if (links) |l| extractString(l, "self") else null;
    const html_url = self_url orelse extractString(root, "tag_path") orelse return error.MissingField;

    // Allocate copies of the strings
    const tag = allocator.dupe(u8, tag_name) catch return error.OutOfMemory;
    errdefer allocator.free(tag);

    const url = allocator.dupe(u8, html_url) catch return error.OutOfMemory;
    errdefer allocator.free(url);

    // Extract optional fields
    var name: ?[]const u8 = null;
    if (extractString(root, "name")) |n| {
        name = allocator.dupe(u8, n) catch return error.OutOfMemory;
    }
    errdefer if (name) |n| allocator.free(n);

    var description: ?[]const u8 = null;
    if (extractString(root, "description")) |d| {
        description = allocator.dupe(u8, d) catch return error.OutOfMemory;
    }
    errdefer if (description) |d| allocator.free(d);

    var released_at: ?[]const u8 = null;
    if (extractString(root, "released_at")) |r| {
        released_at = allocator.dupe(u8, r) catch return error.OutOfMemory;
    }

    // GitLab marks upcoming releases differently
    const upcoming = extractBool(root, "upcoming_release") orelse false;

    return ReleaseInfo{
        .tag = tag,
        .url = url,
        .name = name,
        .body = description,
        .published_at = released_at,
        .prerelease = upcoming,
        .draft = false,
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
test "buildUrl generates correct GitLab API URL" {
    const allocator = std.testing.allocator;
    const url = try buildUrl(allocator, "gitlab-org", "gitlab");
    defer allocator.free(url);

    try std.testing.expectEqualStrings(
        "https://gitlab.com/api/v4/projects/gitlab-org%2Fgitlab/releases/permalink/latest",
        url,
    );
}

test "parseResponse extracts release info" {
    const allocator = std.testing.allocator;

    const json_response =
        \\{
        \\  "tag_name": "v16.0.0",
        \\  "name": "GitLab 16.0",
        \\  "description": "Major release with new features",
        \\  "released_at": "2024-01-15T12:00:00Z",
        \\  "upcoming_release": false,
        \\  "_links": {
        \\    "self": "https://gitlab.com/gitlab-org/gitlab/-/releases/v16.0.0"
        \\  }
        \\}
    ;

    var info = try parseResponse(allocator, json_response);
    defer info.deinit(allocator);

    try std.testing.expectEqualStrings("v16.0.0", info.tag);
    try std.testing.expectEqualStrings(
        "https://gitlab.com/gitlab-org/gitlab/-/releases/v16.0.0",
        info.url,
    );
    try std.testing.expectEqualStrings("GitLab 16.0", info.name.?);
    try std.testing.expect(!info.prerelease);
}

test "parseResponse handles upcoming release" {
    const allocator = std.testing.allocator;

    const json_response =
        \\{
        \\  "tag_name": "v17.0.0",
        \\  "upcoming_release": true,
        \\  "_links": {
        \\    "self": "https://gitlab.com/project/-/releases/v17.0.0"
        \\  }
        \\}
    ;

    var info = try parseResponse(allocator, json_response);
    defer info.deinit(allocator);

    try std.testing.expect(info.prerelease);
}

test "parseResponse returns error on invalid JSON" {
    const allocator = std.testing.allocator;
    const result = parseResponse(allocator, "invalid");
    try std.testing.expectError(error.InvalidJson, result);
}

test "parseResponse returns error on missing tag_name" {
    const allocator = std.testing.allocator;
    const json_response =
        \\{
        \\  "name": "Some Release",
        \\  "_links": {
        \\    "self": "https://gitlab.com/project/-/releases/v1.0.0"
        \\  }
        \\}
    ;
    const result = parseResponse(allocator, json_response);
    try std.testing.expectError(error.MissingField, result);
}

test "provider has correct headers" {
    try std.testing.expectEqual(@as(usize, 2), provider.headers.len);
    try std.testing.expectEqualStrings("Accept", provider.headers[0].name);
    try std.testing.expectEqualStrings("application/json", provider.headers[0].value);
}
