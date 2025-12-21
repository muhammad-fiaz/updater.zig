//! Version comparison example with all supported formats.

const std = @import("std");
const updater = @import("updater");

pub fn main() !void {
    var gpa = std.heap.GeneralPurposeAllocator(.{}){};
    defer _ = gpa.deinit();
    const allocator = gpa.allocator();

    std.debug.print("\n", .{});
    std.debug.print("updater.zig - Version Comparison Example\n", .{});
    std.debug.print("=========================================\n", .{});
    std.debug.print("\n", .{});

    std.debug.print("--- Example 1: Semantic Versioning ---\n", .{});

    const semver_cases = [_]struct { local: []const u8, remote: []const u8, expected: []const u8 }{
        .{ .local = "1.0.0", .remote = "1.0.1", .expected = "remote_newer" },
        .{ .local = "2.0.0", .remote = "1.9.9", .expected = "local_newer" },
        .{ .local = "1.0.0", .remote = "1.0.0", .expected = "equal" },
        .{ .local = "v1.0.0", .remote = "1.0.1", .expected = "remote_newer" },
        .{ .local = "1.0.0-alpha", .remote = "1.0.0", .expected = "remote_newer" },
        .{ .local = "1.0.0", .remote = "1.0.0-beta", .expected = "local_newer" },
    };

    for (semver_cases) |case| {
        const result = try updater.version.compareVersions(
            allocator,
            updater.version.semantic,
            case.local,
            case.remote,
        );
        std.debug.print("  {s} vs {s} -> {s} (expected: {s})\n", .{
            case.local,
            case.remote,
            @tagName(result),
            case.expected,
        });
    }
    std.debug.print("\n", .{});

    std.debug.print("--- Example 2: Custom Version Format (0.01.1-release) ---\n", .{});

    const custom_cases = [_]struct { local: []const u8, remote: []const u8, expected: []const u8 }{
        .{ .local = "0.01.1", .remote = "0.01.2", .expected = "remote_newer" },
        .{ .local = "0.01.1-release", .remote = "0.01.1-beta", .expected = "local_newer" },
        .{ .local = "0.01.1-alpha", .remote = "0.01.1-release", .expected = "remote_newer" },
        .{ .local = "0.02.0-release", .remote = "0.01.9-release", .expected = "local_newer" },
        .{ .local = "v0.01.1", .remote = "0.01.2", .expected = "remote_newer" },
    };

    for (custom_cases) |case| {
        const result = try updater.version.compareVersions(
            allocator,
            updater.version.custom_format,
            case.local,
            case.remote,
        );
        std.debug.print("  {s} vs {s} -> {s} (expected: {s})\n", .{
            case.local,
            case.remote,
            @tagName(result),
            case.expected,
        });
    }
    std.debug.print("\n", .{});

    std.debug.print("--- Example 3: Suffix Ranking ---\n", .{});

    std.debug.print("  Suffix priority (highest to lowest):\n", .{});
    std.debug.print("    release (100) > stable (99) > final (98)\n", .{});
    std.debug.print("    rc (50) > beta (30) > alpha (20) > dev (10) > nightly (5)\n", .{});
    std.debug.print("\n", .{});

    const suffix_cases = [_]struct { local: []const u8, remote: []const u8 }{
        .{ .local = "1.0.0-alpha", .remote = "1.0.0-beta" },
        .{ .local = "1.0.0-beta", .remote = "1.0.0-rc" },
        .{ .local = "1.0.0-rc", .remote = "1.0.0-release" },
        .{ .local = "1.0.0-dev", .remote = "1.0.0-nightly" },
    };

    for (suffix_cases) |case| {
        const result = try updater.version.compareVersions(
            allocator,
            updater.version.custom_format,
            case.local,
            case.remote,
        );
        std.debug.print("  {s} vs {s} -> {s}\n", .{
            case.local,
            case.remote,
            @tagName(result),
        });
    }
    std.debug.print("\n", .{});

    std.debug.print("--- Example 4: Numeric Versioning ---\n", .{});

    const numeric_cases = [_]struct { local: []const u8, remote: []const u8 }{
        .{ .local = "1.2", .remote = "1.10" },
        .{ .local = "1.9", .remote = "1.10" },
        .{ .local = "2.0", .remote = "1.999" },
        .{ .local = "1.2.3.4", .remote = "1.2.3.5" },
    };

    for (numeric_cases) |case| {
        const result = try updater.version.compareVersions(
            allocator,
            updater.version.numeric,
            case.local,
            case.remote,
        );
        std.debug.print("  {s} vs {s} -> {s}\n", .{
            case.local,
            case.remote,
            @tagName(result),
        });
    }
    std.debug.print("\n", .{});

    std.debug.print("--- Example 5: Date-Based Versioning ---\n", .{});

    const date_cases = [_]struct { local: []const u8, remote: []const u8 }{
        .{ .local = "2024.01.01", .remote = "2024.06.15" },
        .{ .local = "2024.12.31", .remote = "2025.01.01" },
        .{ .local = "20240101", .remote = "20240615" },
    };

    for (date_cases) |case| {
        const result = try updater.version.compareVersions(
            allocator,
            updater.version.date_based,
            case.local,
            case.remote,
        );
        std.debug.print("  {s} vs {s} -> {s}\n", .{
            case.local,
            case.remote,
            @tagName(result),
        });
    }
    std.debug.print("\n", .{});

    std.debug.print("--- Example 6: Direct SemanticVersion Usage ---\n", .{});

    const v1 = try updater.SemanticVersion.parse("0.01.1-release");
    const v2 = try updater.SemanticVersion.parse("0.02.0-beta");

    std.debug.print("  Parsed v1: {d}.{d}.{d}", .{ v1.major, v1.minor, v1.patch });
    if (v1.prerelease) |pre| std.debug.print("-{s}", .{pre});
    std.debug.print("\n", .{});

    std.debug.print("  Parsed v2: {d}.{d}.{d}", .{ v2.major, v2.minor, v2.patch });
    if (v2.prerelease) |pre| std.debug.print("-{s}", .{pre});
    std.debug.print("\n", .{});

    const cmp_result = v1.compare(v2);
    std.debug.print("  Comparison: {s}\n", .{@tagName(cmp_result)});
    std.debug.print("\n", .{});

    std.debug.print("--- Example 7: CustomVersion Parsing ---\n", .{});

    const cv1 = try updater.CustomVersion.parse(allocator, "0.01.1-release", ".");
    defer allocator.free(cv1.parts);

    std.debug.print("  Parsed: parts=[", .{});
    for (cv1.parts, 0..) |part, i| {
        if (i > 0) std.debug.print(", ", .{});
        std.debug.print("{d}", .{part});
    }
    std.debug.print("]", .{});
    if (cv1.suffix) |s| std.debug.print(" suffix={s}", .{s});
    std.debug.print("\n", .{});

    const cv2 = try updater.CustomVersion.parse(allocator, "version0.02.0-beta", ".");
    defer allocator.free(cv2.parts);

    std.debug.print("  Parsed: parts=[", .{});
    for (cv2.parts, 0..) |part, i| {
        if (i > 0) std.debug.print(", ", .{});
        std.debug.print("{d}", .{part});
    }
    std.debug.print("]", .{});
    if (cv2.suffix) |s| std.debug.print(" suffix={s}", .{s});
    std.debug.print("\n", .{});

    const cv_result = cv1.compare(cv2);
    std.debug.print("  Comparison: {s}\n", .{@tagName(cv_result)});
    std.debug.print("\n", .{});

    std.debug.print("--- Example 8: Custom Comparator ---\n", .{});

    const major_only = updater.version.createCustomComparator(
        majorOnlyParse,
        majorOnlyCompare,
    );

    const major_result = try updater.version.compareVersions(
        allocator,
        major_only,
        "1.9.9",
        "2.0.0",
    );
    std.debug.print("  1.9.9 vs 2.0.0 (major only): {s}\n", .{@tagName(major_result)});
    std.debug.print("\n", .{});

    std.debug.print("=========================================\n", .{});
    std.debug.print("Version Examples Complete!\n", .{});
    std.debug.print("=========================================\n", .{});
    std.debug.print("\n", .{});
    std.debug.print("Available comparators:\n", .{});
    std.debug.print("  - updater.version.semantic      (SemVer: 1.2.3)\n", .{});
    std.debug.print("  - updater.version.custom_format (Custom: 0.01.1-release)\n", .{});
    std.debug.print("  - updater.version.numeric       (Numeric: 1.2, 1.10)\n", .{});
    std.debug.print("  - updater.version.date_based    (CalVer: 2024.01.15)\n", .{});
    std.debug.print("  - updater.version.lexical       (String: alpha, beta)\n", .{});
    std.debug.print("\n", .{});
}

fn majorOnlyParse(allocator: std.mem.Allocator, raw: []const u8) updater.version.VersionComparator.ParseError![]const u8 {
    var s = raw;
    if (s.len > 0 and (s[0] == 'v' or s[0] == 'V')) {
        s = s[1..];
    }

    var iter = std.mem.splitScalar(u8, s, '.');
    const major = iter.next() orelse return error.InvalidFormat;

    return allocator.dupe(u8, major) catch return error.OutOfMemory;
}

fn majorOnlyCompare(local: []const u8, remote: []const u8) updater.version.VersionRelation {
    const local_num = std.fmt.parseInt(u32, local, 10) catch return .unknown;
    const remote_num = std.fmt.parseInt(u32, remote, 10) catch return .unknown;

    if (local_num > remote_num) return .local_newer;
    if (local_num < remote_num) return .remote_newer;
    return .equal;
}
