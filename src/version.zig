//! Version parsing and comparison utilities.
//!
//! This module provides flexible version comparison with support for
//! semantic versioning, numeric versioning, custom formats, and more.

const std = @import("std");

/// Relation between two versions.
pub const VersionRelation = enum {
    local_newer,
    remote_newer,
    equal,
    unknown,

    /// Returns true if remote is newer (update available).
    pub fn hasUpdate(self: VersionRelation) bool {
        return self == .remote_newer;
    }
};

/// Version comparison strategy.
pub const VersionComparator = struct {
    /// Parse a raw version string into a normalized form.
    parse: *const fn (allocator: std.mem.Allocator, raw: []const u8) ParseError![]const u8,

    /// Compare two parsed version strings.
    compare: *const fn (local: []const u8, remote: []const u8) VersionRelation,

    pub const ParseError = error{
        InvalidFormat,
        OutOfMemory,
    };
};

/// Parsed semantic version.
pub const SemanticVersion = struct {
    major: u32,
    minor: u32,
    patch: u32,
    prerelease: ?[]const u8 = null,
    build_metadata: ?[]const u8 = null,

    /// Parse a semantic version string.
    /// Supports formats like: 1.2.3, v1.2.3, 1.2.3-alpha, 1.2.3+build, 0.01.1-release
    pub fn parse(input: []const u8) !SemanticVersion {
        var s = input;

        // Strip optional 'v' prefix
        if (s.len > 0 and (s[0] == 'v' or s[0] == 'V')) {
            s = s[1..];
        }

        // Find build metadata
        var build_metadata: ?[]const u8 = null;
        if (std.mem.indexOf(u8, s, "+")) |plus_idx| {
            build_metadata = s[plus_idx + 1 ..];
            s = s[0..plus_idx];
        }

        // Find prerelease
        var prerelease: ?[]const u8 = null;
        if (std.mem.indexOf(u8, s, "-")) |dash_idx| {
            prerelease = s[dash_idx + 1 ..];
            s = s[0..dash_idx];
        }

        // Parse major.minor.patch (supports leading zeros like 0.01.1)
        var parts = std.mem.splitScalar(u8, s, '.');
        const major_str = parts.next() orelse return error.InvalidFormat;
        const minor_str = parts.next() orelse "0";
        const patch_str = parts.next() orelse "0";

        const major = std.fmt.parseInt(u32, major_str, 10) catch return error.InvalidFormat;
        const minor = std.fmt.parseInt(u32, minor_str, 10) catch return error.InvalidFormat;
        const patch = std.fmt.parseInt(u32, patch_str, 10) catch return error.InvalidFormat;

        return SemanticVersion{
            .major = major,
            .minor = minor,
            .patch = patch,
            .prerelease = prerelease,
            .build_metadata = build_metadata,
        };
    }

    /// Compare two semantic versions.
    pub fn compare(self: SemanticVersion, other: SemanticVersion) VersionRelation {
        // Compare major
        if (self.major > other.major) return .local_newer;
        if (self.major < other.major) return .remote_newer;

        // Compare minor
        if (self.minor > other.minor) return .local_newer;
        if (self.minor < other.minor) return .remote_newer;

        // Compare patch
        if (self.patch > other.patch) return .local_newer;
        if (self.patch < other.patch) return .remote_newer;

        // Handle prereleases
        if (self.prerelease != null and other.prerelease == null) return .remote_newer;
        if (self.prerelease == null and other.prerelease != null) return .local_newer;

        if (self.prerelease) |self_pre| {
            if (other.prerelease) |other_pre| {
                const cmp = std.mem.order(u8, self_pre, other_pre);
                if (cmp == .lt) return .remote_newer;
                if (cmp == .gt) return .local_newer;
            }
        }

        return .equal;
    }

    /// Format version as string
    pub fn format(
        self: SemanticVersion,
        comptime fmt: []const u8,
        options: std.fmt.FormatOptions,
        writer: anytype,
    ) !void {
        _ = fmt;
        _ = options;
        try writer.print("{d}.{d}.{d}", .{ self.major, self.minor, self.patch });
        if (self.prerelease) |pre| {
            try writer.print("-{s}", .{pre});
        }
        if (self.build_metadata) |build| {
            try writer.print("+{s}", .{build});
        }
    }
};

/// Custom version with configurable format.
pub const CustomVersion = struct {
    parts: []const u32,
    prerelease: ?[]const u8 = null,
    suffix: ?[]const u8 = null,

    /// Parse a custom version string with configurable separator.
    pub fn parse(allocator: std.mem.Allocator, input: []const u8, separator: []const u8) !CustomVersion {
        var s = input;

        // Strip optional prefixes (v, V, ver, version, etc.)
        const prefixes = [_][]const u8{ "version", "ver", "v", "V" };
        for (prefixes) |prefix| {
            if (std.mem.startsWith(u8, s, prefix)) {
                s = s[prefix.len..];
                break;
            }
        }

        // Find and extract suffix (like -release, -beta, -alpha, etc.)
        var suffix: ?[]const u8 = null;
        if (std.mem.indexOf(u8, s, "-")) |dash_idx| {
            suffix = s[dash_idx..];
            s = s[0..dash_idx];
        }

        // Parse version parts
        var parts_list: std.ArrayListUnmanaged(u32) = .empty;
        errdefer parts_list.deinit(allocator);

        var iter = std.mem.splitSequence(u8, s, separator);
        while (iter.next()) |part| {
            if (part.len == 0) continue;
            const num = std.fmt.parseInt(u32, part, 10) catch continue;
            parts_list.append(allocator, num) catch return error.OutOfMemory;
        }

        if (parts_list.items.len == 0) {
            parts_list.deinit(allocator);
            return error.InvalidFormat;
        }

        return CustomVersion{
            .parts = parts_list.toOwnedSlice(allocator) catch return error.OutOfMemory,
            .suffix = suffix,
        };
    }

    /// Compare two custom versions.
    pub fn compare(self: CustomVersion, other: CustomVersion) VersionRelation {
        const len = @max(self.parts.len, other.parts.len);

        for (0..len) |i| {
            const self_part = if (i < self.parts.len) self.parts[i] else 0;
            const other_part = if (i < other.parts.len) other.parts[i] else 0;

            if (self_part > other_part) return .local_newer;
            if (self_part < other_part) return .remote_newer;
        }

        // Compare suffixes if present
        if (self.suffix != null and other.suffix == null) return .remote_newer;
        if (self.suffix == null and other.suffix != null) return .local_newer;

        if (self.suffix) |self_suf| {
            if (other.suffix) |other_suf| {
                // Handle common suffixes: release > rc > beta > alpha > dev
                const self_rank = getSuffixRank(self_suf);
                const other_rank = getSuffixRank(other_suf);
                if (self_rank > other_rank) return .local_newer;
                if (self_rank < other_rank) return .remote_newer;
            }
        }

        return .equal;
    }

    fn getSuffixRank(suffix: []const u8) u8 {
        if (std.mem.indexOf(u8, suffix, "release") != null) return 100;
        if (std.mem.indexOf(u8, suffix, "stable") != null) return 99;
        if (std.mem.indexOf(u8, suffix, "final") != null) return 98;
        if (std.mem.indexOf(u8, suffix, "rc") != null) return 50;
        if (std.mem.indexOf(u8, suffix, "beta") != null) return 30;
        if (std.mem.indexOf(u8, suffix, "alpha") != null) return 20;
        if (std.mem.indexOf(u8, suffix, "dev") != null) return 10;
        if (std.mem.indexOf(u8, suffix, "nightly") != null) return 5;
        return 0;
    }
};

// Built-in comparators

/// Semantic versioning comparator (default).
pub const semantic = VersionComparator{
    .parse = semanticParse,
    .compare = semanticCompare,
};

fn semanticParse(allocator: std.mem.Allocator, raw: []const u8) VersionComparator.ParseError![]const u8 {
    _ = SemanticVersion.parse(raw) catch return error.InvalidFormat;
    return allocator.dupe(u8, raw) catch return error.OutOfMemory;
}

fn semanticCompare(local: []const u8, remote: []const u8) VersionRelation {
    const local_ver = SemanticVersion.parse(local) catch return .unknown;
    const remote_ver = SemanticVersion.parse(remote) catch return .unknown;
    return local_ver.compare(remote_ver);
}

/// Numeric versioning comparator.
pub const numeric = VersionComparator{
    .parse = numericParse,
    .compare = numericCompare,
};

fn numericParse(allocator: std.mem.Allocator, raw: []const u8) VersionComparator.ParseError![]const u8 {
    var s = raw;
    if (s.len > 0 and (s[0] == 'v' or s[0] == 'V')) {
        s = s[1..];
    }
    return allocator.dupe(u8, s) catch return error.OutOfMemory;
}

fn numericCompare(local: []const u8, remote: []const u8) VersionRelation {
    var local_iter = std.mem.splitScalar(u8, local, '.');
    var remote_iter = std.mem.splitScalar(u8, remote, '.');

    while (true) {
        const local_part = local_iter.next();
        const remote_part = remote_iter.next();

        if (local_part == null and remote_part == null) return .equal;

        const local_num = if (local_part) |p| std.fmt.parseInt(u32, p, 10) catch 0 else 0;
        const remote_num = if (remote_part) |p| std.fmt.parseInt(u32, p, 10) catch 0 else 0;

        if (local_num > remote_num) return .local_newer;
        if (local_num < remote_num) return .remote_newer;
    }
}

/// Lexical comparator (string comparison).
pub const lexical = VersionComparator{
    .parse = lexicalParse,
    .compare = lexicalCompare,
};

fn lexicalParse(allocator: std.mem.Allocator, raw: []const u8) VersionComparator.ParseError![]const u8 {
    return allocator.dupe(u8, raw) catch return error.OutOfMemory;
}

fn lexicalCompare(local: []const u8, remote: []const u8) VersionRelation {
    const order = std.mem.order(u8, local, remote);
    return switch (order) {
        .lt => .remote_newer,
        .gt => .local_newer,
        .eq => .equal,
    };
}

/// Date-based comparator (YYYY.MM.DD or YYYYMMDD).
pub const date_based = VersionComparator{
    .parse = dateParse,
    .compare = dateCompare,
};

fn dateParse(allocator: std.mem.Allocator, raw: []const u8) VersionComparator.ParseError![]const u8 {
    // Remove separators
    var normalized: std.ArrayListUnmanaged(u8) = .empty;
    for (raw) |c| {
        if (c >= '0' and c <= '9') {
            normalized.append(allocator, c) catch return error.OutOfMemory;
        }
    }
    return normalized.toOwnedSlice(allocator) catch return error.OutOfMemory;
}

fn dateCompare(local: []const u8, remote: []const u8) VersionRelation {
    const local_num = std.fmt.parseInt(u64, local, 10) catch return .unknown;
    const remote_num = std.fmt.parseInt(u64, remote, 10) catch return .unknown;

    if (local_num > remote_num) return .local_newer;
    if (local_num < remote_num) return .remote_newer;
    return .equal;
}

/// Custom format comparator with suffix support (e.g., "0.01.1-release").
pub const custom_format = VersionComparator{
    .parse = customFormatParse,
    .compare = customFormatCompare,
};

fn customFormatParse(allocator: std.mem.Allocator, raw: []const u8) VersionComparator.ParseError![]const u8 {
    return allocator.dupe(u8, raw) catch return error.OutOfMemory;
}

fn customFormatCompare(local: []const u8, remote: []const u8) VersionRelation {
    var gpa = std.heap.GeneralPurposeAllocator(.{}){};
    defer _ = gpa.deinit();
    const allocator = gpa.allocator();

    const local_ver = CustomVersion.parse(allocator, local, ".") catch return .unknown;
    defer allocator.free(local_ver.parts);

    const remote_ver = CustomVersion.parse(allocator, remote, ".") catch return .unknown;
    defer allocator.free(remote_ver.parts);

    return local_ver.compare(remote_ver);
}

/// Compare two version strings using a comparator.
pub fn compareVersions(
    allocator: std.mem.Allocator,
    comparator: VersionComparator,
    local: []const u8,
    remote: []const u8,
) !VersionRelation {
    const parsed_local = try comparator.parse(allocator, local);
    defer allocator.free(parsed_local);

    const parsed_remote = try comparator.parse(allocator, remote);
    defer allocator.free(parsed_remote);

    return comparator.compare(parsed_local, parsed_remote);
}

/// Create a custom comparator with specific configuration.
pub fn createCustomComparator(
    parse_fn: *const fn (std.mem.Allocator, []const u8) VersionComparator.ParseError![]const u8,
    compare_fn: *const fn ([]const u8, []const u8) VersionRelation,
) VersionComparator {
    return VersionComparator{
        .parse = parse_fn,
        .compare = compare_fn,
    };
}

// Tests
test "SemanticVersion.parse basic" {
    const v = try SemanticVersion.parse("1.2.3");
    try std.testing.expectEqual(@as(u32, 1), v.major);
    try std.testing.expectEqual(@as(u32, 2), v.minor);
    try std.testing.expectEqual(@as(u32, 3), v.patch);
}

test "SemanticVersion.parse with v prefix" {
    const v = try SemanticVersion.parse("v2.0.0");
    try std.testing.expectEqual(@as(u32, 2), v.major);
}

test "SemanticVersion.parse with prerelease" {
    const v = try SemanticVersion.parse("1.0.0-alpha");
    try std.testing.expectEqualStrings("alpha", v.prerelease.?);
}

test "SemanticVersion.parse with leading zeros" {
    const v = try SemanticVersion.parse("0.01.1");
    try std.testing.expectEqual(@as(u32, 0), v.major);
    try std.testing.expectEqual(@as(u32, 1), v.minor);
    try std.testing.expectEqual(@as(u32, 1), v.patch);
}

test "SemanticVersion.parse with suffix" {
    const v = try SemanticVersion.parse("0.01.1-release");
    try std.testing.expectEqual(@as(u32, 0), v.major);
    try std.testing.expectEqual(@as(u32, 1), v.minor);
    try std.testing.expectEqual(@as(u32, 1), v.patch);
    try std.testing.expectEqualStrings("release", v.prerelease.?);
}

test "SemanticVersion.compare newer" {
    const v1 = try SemanticVersion.parse("1.0.0");
    const v2 = try SemanticVersion.parse("2.0.0");
    try std.testing.expectEqual(VersionRelation.remote_newer, v1.compare(v2));
}

test "SemanticVersion.compare equal" {
    const v1 = try SemanticVersion.parse("1.2.3");
    const v2 = try SemanticVersion.parse("1.2.3");
    try std.testing.expectEqual(VersionRelation.equal, v1.compare(v2));
}

test "semantic comparator" {
    const allocator = std.testing.allocator;
    const result = try compareVersions(allocator, semantic, "1.0.0", "2.0.0");
    try std.testing.expectEqual(VersionRelation.remote_newer, result);
}

test "numeric comparator" {
    const allocator = std.testing.allocator;
    const result = try compareVersions(allocator, numeric, "1.2", "1.10");
    try std.testing.expectEqual(VersionRelation.remote_newer, result);
}

test "lexical comparator" {
    const allocator = std.testing.allocator;
    const result = try compareVersions(allocator, lexical, "alpha", "beta");
    try std.testing.expectEqual(VersionRelation.remote_newer, result);
}

test "date_based comparator" {
    const allocator = std.testing.allocator;
    const result = try compareVersions(allocator, date_based, "2024.01.01", "2024.06.15");
    try std.testing.expectEqual(VersionRelation.remote_newer, result);
}

test "custom_format comparator with suffix" {
    const allocator = std.testing.allocator;
    const result = try compareVersions(allocator, custom_format, "0.01.1-alpha", "0.01.1-release");
    try std.testing.expectEqual(VersionRelation.remote_newer, result);
}
