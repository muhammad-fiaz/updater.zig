//! Codeberg (Gitea) API provider implementation.
//!
//! Uses the Gitea-compatible API to fetch the latest release information.
//! API endpoint: https://codeberg.org/api/v1/repos/{owner}/{repo}/releases/latest

const std = @import("std");
const core = @import("../core.zig");

const GitProvider = core.GitProvider;
const ReleaseInfo = core.ReleaseInfo;
const HttpHeader = core.HttpHeader;

/// Codeberg API provider instance.
pub const provider = GitProvider{
    .name = "codeberg",
    .buildLatestUrl = buildUrl,
    .parseLatest = parseResponse,
    .headers = &headers,
    .base_url = "https://codeberg.org",
};

const headers = [_]HttpHeader{
    .{ .name = "Accept", .value = "application/json" },
    .{ .name = "User-Agent", .value = "updater.zig/0.0.1" },
};

/// Build the Codeberg/Gitea API URL for fetching the latest release.
fn buildUrl(
    allocator: std.mem.Allocator,
    owner: []const u8,
    repo: []const u8,
) std.mem.Allocator.Error![]const u8 {
    return std.fmt.allocPrint(
        allocator,
        "https://codeberg.org/api/v1/repos/{s}/{s}/releases/latest",
        .{ owner, repo },
    );
}

/// Parse Gitea API response and extract release information.
/// Gitea's API format is similar to GitHub's.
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
    const tag_name = extractString(root, "tag_name") orelse return error.MissingField;
    const html_url = extractString(root, "html_url") orelse return error.MissingField;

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

    var body_text: ?[]const u8 = null;
    if (extractString(root, "body")) |b| {
        body_text = allocator.dupe(u8, b) catch return error.OutOfMemory;
    }
    errdefer if (body_text) |b| allocator.free(b);

    var published_at: ?[]const u8 = null;
    if (extractString(root, "published_at")) |p| {
        published_at = allocator.dupe(u8, p) catch return error.OutOfMemory;
    }

    // Extract boolean fields
    const prerelease = extractBool(root, "prerelease") orelse false;
    const draft = extractBool(root, "draft") orelse false;

    return ReleaseInfo{
        .tag = tag,
        .url = url,
        .name = name,
        .body = body_text,
        .published_at = published_at,
        .prerelease = prerelease,
        .draft = draft,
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
test "buildUrl generates correct Codeberg API URL" {
    const allocator = std.testing.allocator;
    const url = try buildUrl(allocator, "Codeberg", "Community");
    defer allocator.free(url);

    try std.testing.expectEqualStrings(
        "https://codeberg.org/api/v1/repos/Codeberg/Community/releases/latest",
        url,
    );
}

test "parseResponse extracts release info" {
    const allocator = std.testing.allocator;

    const json_response =
        \\{
        \\  "tag_name": "v1.0.0",
        \\  "html_url": "https://codeberg.org/user/repo/releases/tag/v1.0.0",
        \\  "name": "First Release",
        \\  "body": "Initial stable release",
        \\  "published_at": "2024-01-15T12:00:00Z",
        \\  "prerelease": false,
        \\  "draft": false
        \\}
    ;

    var info = try parseResponse(allocator, json_response);
    defer info.deinit(allocator);

    try std.testing.expectEqualStrings("v1.0.0", info.tag);
    try std.testing.expectEqualStrings(
        "https://codeberg.org/user/repo/releases/tag/v1.0.0",
        info.url,
    );
    try std.testing.expectEqualStrings("First Release", info.name.?);
    try std.testing.expect(!info.prerelease);
}

test "parseResponse handles prerelease" {
    const allocator = std.testing.allocator;

    const json_response =
        \\{
        \\  "tag_name": "v2.0.0-rc1",
        \\  "html_url": "https://codeberg.org/user/repo/releases/tag/v2.0.0-rc1",
        \\  "prerelease": true
        \\}
    ;

    var info = try parseResponse(allocator, json_response);
    defer info.deinit(allocator);

    try std.testing.expect(info.prerelease);
}

test "parseResponse returns error on invalid JSON" {
    const allocator = std.testing.allocator;
    const result = parseResponse(allocator, "{invalid}");
    try std.testing.expectError(error.InvalidJson, result);
}

test "parseResponse returns error on missing fields" {
    const allocator = std.testing.allocator;
    const json_response =
        \\{
        \\  "name": "Some Release"
        \\}
    ;
    const result = parseResponse(allocator, json_response);
    try std.testing.expectError(error.MissingField, result);
}

test "provider has correct name" {
    try std.testing.expectEqualStrings("codeberg", provider.name);
}

test "provider has correct headers" {
    try std.testing.expectEqual(@as(usize, 2), provider.headers.len);
}
