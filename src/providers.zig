//! Built-in Git provider implementations.
//!
//! This module provides ready-to-use implementations for popular Git
//! hosting providers: GitHub, GitLab, and Codeberg.

const std = @import("std");
const core = @import("core.zig");

pub const GitProvider = core.GitProvider;
pub const ReleaseInfo = core.ReleaseInfo;
pub const HttpHeader = core.HttpHeader;

/// GitHub API provider.
pub const github = @import("providers/github.zig").provider;

/// GitLab API provider.
pub const gitlab = @import("providers/gitlab.zig").provider;

/// Codeberg (Gitea) API provider.
pub const codeberg = @import("providers/codeberg.zig").provider;

/// Create a custom Gitea provider for self-hosted instances.
pub fn gitea(base_url: []const u8) GitProvider {
    return @import("providers/custom.zig").createGiteaProvider(base_url);
}

/// Create a custom GitLab provider for self-hosted instances.
pub fn selfHostedGitlab(base_url: []const u8) GitProvider {
    return @import("providers/custom.zig").createGitlabProvider(base_url);
}

/// Create a fully custom provider with user-defined functions.
pub fn custom(
    name: []const u8,
    build_url_fn: *const fn (std.mem.Allocator, []const u8, []const u8) std.mem.Allocator.Error![]const u8,
    parse_fn: *const fn (std.mem.Allocator, []const u8) GitProvider.ParseError!ReleaseInfo,
    headers: []const HttpHeader,
) GitProvider {
    return GitProvider{
        .name = name,
        .buildLatestUrl = build_url_fn,
        .parseLatest = parse_fn,
        .headers = headers,
    };
}

// Tests
test "github provider exists" {
    try std.testing.expectEqualStrings("github", github.name);
}

test "gitlab provider exists" {
    try std.testing.expectEqualStrings("gitlab", gitlab.name);
}

test "codeberg provider exists" {
    try std.testing.expectEqualStrings("codeberg", codeberg.name);
}

test "custom gitea provider" {
    const custom_gitea = gitea("https://git.example.com");
    try std.testing.expectEqualStrings("gitea", custom_gitea.name);
}
