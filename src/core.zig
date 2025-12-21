//! Core types and abstractions for the updater.zig library.
//!
//! This module defines the fundamental types used throughout the library,
//! including provider abstraction, release information, and configuration.

const std = @import("std");

/// HTTP header key-value pair.
pub const HttpHeader = struct {
    name: []const u8,
    value: []const u8,
};

/// Git hosting provider abstraction.
/// Providers implement URL building and response parsing for specific APIs.
pub const GitProvider = struct {
    /// Human-readable name of the provider (e.g., "github", "gitlab")
    name: []const u8,

    /// Build the URL used to fetch the latest release or tag.
    buildLatestUrl: *const fn (
        allocator: std.mem.Allocator,
        owner: []const u8,
        repo: []const u8,
    ) std.mem.Allocator.Error![]const u8,

    /// Parse the API response body and extract release information.
    parseLatest: *const fn (
        allocator: std.mem.Allocator,
        body: []const u8,
    ) ParseError!ReleaseInfo,

    /// Optional request headers (User-Agent, Accept, Auth, etc.)
    headers: []const HttpHeader = &.{},

    /// Base URL for self-hosted instances (null for default cloud URLs)
    base_url: ?[]const u8 = null,

    /// Whether to include prereleases by default
    include_prereleases: bool = false,

    pub const ParseError = error{
        InvalidJson,
        MissingField,
        InvalidFormat,
        OutOfMemory,
    };
};

/// Information about a release from a Git hosting provider.
pub const ReleaseInfo = struct {
    /// The version tag (e.g., "v1.2.3", "1.2.3", "0.01.1-release")
    tag: []const u8,

    /// URL to the release page
    url: []const u8,

    /// Release name/title (optional)
    name: ?[]const u8 = null,

    /// Release body/description/changelog (optional)
    body: ?[]const u8 = null,

    /// Publication timestamp (optional)
    published_at: ?[]const u8 = null,

    /// Whether this is a prerelease
    prerelease: bool = false,

    /// Whether this is a draft
    draft: bool = false,

    /// Download URL for auto-update (optional)
    download_url: ?[]const u8 = null,

    /// Asset URLs for download (optional)
    assets: ?[]const []const u8 = null,

    /// Free allocated memory.
    pub fn deinit(self: *ReleaseInfo, allocator: std.mem.Allocator) void {
        allocator.free(self.tag);
        allocator.free(self.url);
        if (self.name) |n| allocator.free(n);
        if (self.body) |b| allocator.free(b);
        if (self.published_at) |p| allocator.free(p);
        if (self.download_url) |d| allocator.free(d);
    }
};

/// Message display configuration for controlling what messages are shown.
pub const MessageConfig = struct {
    /// Show message when update is available
    show_update_available: bool = true,

    /// Show message when already on latest version
    show_up_to_date: bool = true,

    /// Show message when check is skipped
    show_skipped: bool = false,

    /// Show error messages when check fails
    show_errors: bool = true,

    /// Show network error messages
    show_network_errors: bool = false,

    /// Custom message when update is available (null = use default)
    update_available_message: ?[]const u8 = null,

    /// Custom message when up to date (null = use default)
    up_to_date_message: ?[]const u8 = null,

    /// Custom message when check fails (null = use default)
    error_message: ?[]const u8 = null,

    /// Custom message prefix/header
    message_prefix: ?[]const u8 = null,

    /// Custom message suffix/footer
    message_suffix: ?[]const u8 = null,

    /// Custom download URL to display (overrides provider URL)
    custom_download_url: ?[]const u8 = null,

    /// Custom update command to display
    update_command: ?[]const u8 = null,

    /// Suppress all messages (silent mode)
    silent: bool = false,
};

/// Auto-update configuration.
pub const AutoUpdateConfig = struct {
    /// Enable auto-update functionality
    enabled: bool = false,

    /// Auto-download new version when available
    auto_download: bool = false,

    /// Auto-install after download (requires restart)
    auto_install: bool = false,

    /// Prompt user before updating
    prompt_before_update: bool = true,

    /// Backup current version before update
    backup_current: bool = true,

    /// Custom download directory (null = temp directory)
    download_dir: ?[]const u8 = null,

    /// Custom install command (null = use default)
    install_command: ?[]const u8 = null,

    /// Custom pre-update command
    pre_update_command: ?[]const u8 = null,

    /// Custom post-update command
    post_update_command: ?[]const u8 = null,

    /// Verify download checksum
    verify_checksum: bool = true,

    /// Expected checksum (if known)
    expected_checksum: ?[]const u8 = null,

    /// Restart application after update
    restart_after_update: bool = false,

    /// Custom restart command
    restart_command: ?[]const u8 = null,
};

/// Version format configuration for custom versioning schemes.
pub const VersionFormat = struct {
    /// Number of major version digits (default: 1)
    major_digits: u8 = 1,

    /// Number of minor version digits (default: 1)
    minor_digits: u8 = 1,

    /// Number of patch version digits (default: 1)
    patch_digits: u8 = 1,

    /// Version separator (default: ".")
    separator: []const u8 = ".",

    /// Allow leading zeros (e.g., "0.01.1")
    allow_leading_zeros: bool = true,

    /// Version prefix (e.g., "v" for "v1.0.0")
    prefix: ?[]const u8 = null,

    /// Version suffix pattern (e.g., "-release", "-beta", "-alpha")
    suffix_pattern: ?[]const u8 = null,

    /// Custom version regex pattern for parsing
    custom_pattern: ?[]const u8 = null,

    /// Strip prefix when comparing
    strip_prefix: bool = true,

    /// Strip suffix when comparing
    strip_suffix: bool = false,
};

/// Full update configuration.
pub const UpdateConfig = struct {
    /// Whether update checking is enabled
    enabled: bool = true,

    /// Whether to run checks in background
    background: bool = false,

    /// Check interval in seconds (for background mode)
    interval_seconds: u64 = 86400,

    /// HTTP request timeout in milliseconds
    timeout_ms: u64 = 10000,

    /// Git provider to use
    provider: GitProvider,

    /// Repository owner/organization
    owner: []const u8,

    /// Repository name
    repo: []const u8,

    /// Current version of the application
    current_version: []const u8,

    /// Version comparator to use (null = auto-detect)
    comparator: ?@import("version.zig").VersionComparator = null,

    /// Callback when an update is found (for background mode)
    on_update: ?*const fn (UpdateResult) void = null,

    /// Whether to include prereleases
    include_prereleases: bool = false,

    /// Custom user agent string
    user_agent: ?[]const u8 = null,

    /// Message display configuration
    messages: MessageConfig = .{},

    /// Auto-update configuration
    auto_update: AutoUpdateConfig = .{},

    /// Version format configuration
    version_format: VersionFormat = .{},

    /// Custom headers to send with requests
    custom_headers: ?[]const HttpHeader = null,

    /// Custom API endpoint (overrides provider default)
    custom_endpoint: ?[]const u8 = null,

    /// Authentication token (for private repos)
    auth_token: ?[]const u8 = null,
};

/// Reason for skipping an update check.
pub const SkipReason = enum {
    none,
    globally_disabled,
    config_disabled,
    ci_environment,
    network_error,
    rate_limited,
    provider_error,
    timeout,
    auth_required,
    not_found,
};

/// Result of an update check.
pub const UpdateResult = struct {
    /// Whether a newer version is available
    has_update: bool,

    /// Whether the check was skipped
    skipped: bool = false,

    /// Reason for skipping (if skipped)
    skip_reason: SkipReason = .none,

    /// Current version string
    current_version: []const u8,

    /// Latest available version (null if check failed/skipped)
    latest_version: ?[]const u8 = null,

    /// URL to the latest release (null if check failed/skipped)
    release_url: ?[]const u8 = null,

    /// Full release info (optional)
    release_info: ?ReleaseInfo = null,

    /// Error message if the check failed
    error_message: ?[]const u8 = null,

    /// Download URL for auto-update
    download_url: ?[]const u8 = null,

    /// Whether auto-update is possible
    can_auto_update: bool = false,

    /// Formatted message to display to user
    display_message: ?[]const u8 = null,
};

/// Errors that can occur during update checking.
pub const UpdateError = error{
    GloballyDisabled,
    BackgroundCheckingDisabled,
    NetworkError,
    Timeout,
    ProviderError,
    ParseError,
    RateLimited,
    InvalidConfig,
    OutOfMemory,
    TlsError,
    ConnectionRefused,
    DnsError,
    AuthenticationRequired,
    NotFound,
    DownloadFailed,
    InstallFailed,
    ChecksumMismatch,
};

// Tests
test "ReleaseInfo can be created and freed" {
    const allocator = std.testing.allocator;

    var info = ReleaseInfo{
        .tag = try allocator.dupe(u8, "v1.0.0"),
        .url = try allocator.dupe(u8, "https://example.com"),
    };
    defer info.deinit(allocator);

    try std.testing.expectEqualStrings("v1.0.0", info.tag);
}

test "UpdateConfig has sensible defaults" {
    const github = @import("providers/github.zig").provider;
    const config = UpdateConfig{
        .provider = github,
        .owner = "test",
        .repo = "test",
        .current_version = "1.0.0",
    };

    try std.testing.expect(config.enabled);
    try std.testing.expect(!config.background);
    try std.testing.expectEqual(@as(u64, 86400), config.interval_seconds);
}

test "MessageConfig defaults are correct" {
    const config = MessageConfig{};

    try std.testing.expect(config.show_update_available);
    try std.testing.expect(config.show_up_to_date);
    try std.testing.expect(!config.show_skipped);
    try std.testing.expect(config.show_errors);
    try std.testing.expect(!config.silent);
}

test "AutoUpdateConfig defaults are safe" {
    const config = AutoUpdateConfig{};

    try std.testing.expect(!config.enabled);
    try std.testing.expect(!config.auto_download);
    try std.testing.expect(!config.auto_install);
    try std.testing.expect(config.prompt_before_update);
    try std.testing.expect(config.backup_current);
}

test "VersionFormat supports custom patterns" {
    const format = VersionFormat{
        .major_digits = 1,
        .minor_digits = 2,
        .patch_digits = 1,
        .allow_leading_zeros = true,
        .suffix_pattern = "-release",
    };

    try std.testing.expect(format.allow_leading_zeros);
    try std.testing.expectEqualStrings("-release", format.suffix_pattern.?);
}
