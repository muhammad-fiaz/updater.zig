//! Core types and error definitions for updater.zig.
//!
//! This module defines the fundamental types used throughout the library,
//! including configuration structs, error types, and result types.

const std = @import("std");
const version = @import("version.zig");

/// Detailed error information with context.
pub const ErrorInfo = struct {
    code: ErrorCode,
    message: []const u8,
    details: ?[]const u8 = null,
    suggestion: ?[]const u8 = null,

    pub fn format(self: ErrorInfo) []const u8 {
        return self.message;
    }
};

/// Error codes for categorizing errors.
pub const ErrorCode = enum {
    // Network errors (1xx)
    connection_failed,
    connection_timeout,
    dns_resolution_failed,
    ssl_handshake_failed,
    network_unreachable,

    // HTTP errors (2xx)
    http_bad_request,
    http_unauthorized,
    http_forbidden,
    http_not_found,
    http_rate_limited,
    http_server_error,
    http_unknown_status,

    // Parse errors (3xx)
    invalid_json,
    missing_field,
    invalid_field_type,
    malformed_response,

    // Configuration errors (4xx)
    invalid_url,
    invalid_config,
    missing_required_field,

    // File errors (5xx)
    file_not_found,
    file_read_error,
    file_write_error,
    permission_denied,

    // Update errors (6xx)
    download_failed,
    checksum_mismatch,
    install_failed,
    backup_failed,
    rollback_failed,

    // Other
    unknown,
};

/// Get a human-readable description for an error code.
pub fn getErrorDescription(code: ErrorCode) ErrorInfo {
    return switch (code) {
        .connection_failed => .{
            .code = code,
            .message = "Failed to establish connection to the server",
            .details = "The server may be down, or there may be network connectivity issues",
            .suggestion = "Check your internet connection and try again later",
        },
        .connection_timeout => .{
            .code = code,
            .message = "Connection timed out",
            .details = "The server took too long to respond",
            .suggestion = "Try increasing the timeout value or check server status",
        },
        .dns_resolution_failed => .{
            .code = code,
            .message = "DNS resolution failed",
            .details = "Could not resolve the hostname to an IP address",
            .suggestion = "Check the URL and your DNS settings",
        },
        .ssl_handshake_failed => .{
            .code = code,
            .message = "SSL/TLS handshake failed",
            .details = "Could not establish a secure connection",
            .suggestion = "Check if the server supports HTTPS and certificates are valid",
        },
        .network_unreachable => .{
            .code = code,
            .message = "Network is unreachable",
            .details = "No route to the host could be found",
            .suggestion = "Check your network configuration and firewall settings",
        },
        .http_bad_request => .{
            .code = code,
            .message = "Bad request (HTTP 400)",
            .details = "The server could not understand the request",
            .suggestion = "Check the repository owner and name are correct",
        },
        .http_unauthorized => .{
            .code = code,
            .message = "Unauthorized (HTTP 401)",
            .details = "Authentication is required but was not provided or is invalid",
            .suggestion = "Provide a valid auth_token in your configuration",
        },
        .http_forbidden => .{
            .code = code,
            .message = "Forbidden (HTTP 403)",
            .details = "You do not have permission to access this resource",
            .suggestion = "Check repository visibility or use a token with proper scopes",
        },
        .http_not_found => .{
            .code = code,
            .message = "Not found (HTTP 404)",
            .details = "The repository or release was not found",
            .suggestion = "Verify the owner/repo names and that a release exists",
        },
        .http_rate_limited => .{
            .code = code,
            .message = "Rate limited (HTTP 429)",
            .details = "Too many requests have been made to the API",
            .suggestion = "Wait before retrying or use an auth_token for higher limits",
        },
        .http_server_error => .{
            .code = code,
            .message = "Server error (HTTP 5xx)",
            .details = "The server encountered an internal error",
            .suggestion = "This is a server-side issue, try again later",
        },
        .http_unknown_status => .{
            .code = code,
            .message = "Unexpected HTTP status code",
            .details = "The server returned an unexpected response",
            .suggestion = "Check the API documentation or server logs",
        },
        .invalid_json => .{
            .code = code,
            .message = "Invalid JSON response",
            .details = "The server response could not be parsed as JSON",
            .suggestion = "The API may have changed or the server returned an error page",
        },
        .missing_field => .{
            .code = code,
            .message = "Required field missing in response",
            .details = "Expected field 'tag_name' or 'html_url' not found",
            .suggestion = "Ensure a valid release exists with proper metadata",
        },
        .invalid_field_type => .{
            .code = code,
            .message = "Invalid field type in response",
            .details = "A field had an unexpected type",
            .suggestion = "The API format may have changed",
        },
        .malformed_response => .{
            .code = code,
            .message = "Malformed API response",
            .details = "The response structure was not as expected",
            .suggestion = "Check if the API endpoint is correct",
        },
        .invalid_url => .{
            .code = code,
            .message = "Invalid URL",
            .details = "The constructed URL is malformed",
            .suggestion = "Check the owner, repo, and base_url values",
        },
        .invalid_config => .{
            .code = code,
            .message = "Invalid configuration",
            .details = "The update configuration is incomplete or invalid",
            .suggestion = "Ensure provider, owner, repo, and current_version are set",
        },
        .missing_required_field => .{
            .code = code,
            .message = "Missing required configuration field",
            .details = "A required field was not provided",
            .suggestion = "Check that all required fields are set in UpdateConfig",
        },
        .file_not_found => .{
            .code = code,
            .message = "File not found",
            .details = "The specified file does not exist",
            .suggestion = "Check the file path",
        },
        .file_read_error => .{
            .code = code,
            .message = "Failed to read file",
            .details = "Could not read the file contents",
            .suggestion = "Check file permissions and availability",
        },
        .file_write_error => .{
            .code = code,
            .message = "Failed to write file",
            .details = "Could not write to the file",
            .suggestion = "Check disk space and write permissions",
        },
        .permission_denied => .{
            .code = code,
            .message = "Permission denied",
            .details = "Insufficient permissions for the operation",
            .suggestion = "Run with elevated privileges or check file permissions",
        },
        .download_failed => .{
            .code = code,
            .message = "Download failed",
            .details = "Could not download the update file",
            .suggestion = "Check the download URL and network connection",
        },
        .checksum_mismatch => .{
            .code = code,
            .message = "Checksum verification failed",
            .details = "The downloaded file hash does not match expected value",
            .suggestion = "The file may be corrupted or tampered with, try re-downloading",
        },
        .install_failed => .{
            .code = code,
            .message = "Installation failed",
            .details = "Could not install the update",
            .suggestion = "Check install command and permissions",
        },
        .backup_failed => .{
            .code = code,
            .message = "Backup failed",
            .details = "Could not create backup of current version",
            .suggestion = "Check disk space and write permissions",
        },
        .rollback_failed => .{
            .code = code,
            .message = "Rollback failed",
            .details = "Could not restore from backup",
            .suggestion = "Manual restoration may be required",
        },
        .unknown => .{
            .code = code,
            .message = "Unknown error",
            .details = "An unexpected error occurred",
            .suggestion = "Check logs for more details",
        },
    };
}

/// HTTP header for API requests.
pub const HttpHeader = struct {
    name: []const u8,
    value: []const u8,
};

/// Git hosting provider abstraction.
pub const GitProvider = struct {
    name: []const u8,
    buildLatestUrl: *const fn (std.mem.Allocator, []const u8, []const u8) std.mem.Allocator.Error![]const u8,
    parseLatest: *const fn (std.mem.Allocator, []const u8) ParseError!ReleaseInfo,
    headers: []const HttpHeader = &.{},
    base_url: ?[]const u8 = null,

    pub const ParseError = error{
        InvalidJson,
        InvalidFormat,
        MissingField,
        OutOfMemory,
    };
};

/// Information about a release.
pub const ReleaseInfo = struct {
    tag: []const u8,
    url: []const u8,
    name: ?[]const u8 = null,
    body: ?[]const u8 = null,
    download_url: ?[]const u8 = null,
    prerelease: bool = false,
    draft: bool = false,
    published_at: ?[]const u8 = null,

    /// Free all allocated memory.
    pub fn deinit(self: *ReleaseInfo, allocator: std.mem.Allocator) void {
        allocator.free(self.tag);
        allocator.free(self.url);
        if (self.name) |n| allocator.free(n);
        if (self.body) |b| allocator.free(b);
        if (self.download_url) |d| allocator.free(d);
        if (self.published_at) |p| allocator.free(p);
    }
};

/// Message customization configuration.
pub const MessageConfig = struct {
    show_update_available: bool = true,
    show_up_to_date: bool = true,
    show_skipped: bool = false,
    show_errors: bool = true,
    show_network_errors: bool = false,
    silent: bool = false,

    update_available_message: ?[]const u8 = null,
    up_to_date_message: ?[]const u8 = null,
    error_message: ?[]const u8 = null,
    message_prefix: ?[]const u8 = null,
    message_suffix: ?[]const u8 = null,
    custom_download_url: ?[]const u8 = null,
    update_command: ?[]const u8 = null,
};

/// Auto-update configuration.
pub const AutoUpdateConfig = struct {
    enabled: bool = false,
    auto_download: bool = false,
    auto_install: bool = false,
    prompt_before_update: bool = true,
    backup_current: bool = true,
    download_dir: ?[]const u8 = null,
    verify_checksum: bool = true,
    expected_checksum: ?[]const u8 = null,
    install_command: ?[]const u8 = null,
    pre_update_command: ?[]const u8 = null,
    post_update_command: ?[]const u8 = null,
    restart_after_update: bool = false,
    restart_command: ?[]const u8 = null,
};

/// Version format configuration.
pub const VersionFormat = struct {
    major_digits: u32 = 1,
    minor_digits: u32 = 1,
    patch_digits: u32 = 1,
    separator: []const u8 = ".",
    allow_leading_zeros: bool = false,
    prefix: ?[]const u8 = null,
    suffix_pattern: ?[]const u8 = null,
    strip_prefix: bool = false,
    strip_suffix: bool = false,
};

/// Main update configuration.
pub const UpdateConfig = struct {
    enabled: bool = true,
    background: bool = false,
    interval_seconds: u64 = 3600,
    timeout_ms: u64 = 10000,
    provider: GitProvider,
    owner: []const u8,
    repo: []const u8,
    current_version: []const u8,
    auth_token: ?[]const u8 = null,
    comparator: ?version.VersionComparator = null,
    include_prereleases: bool = false,
    on_update: ?*const fn (UpdateResult) void = null,

    messages: MessageConfig = .{},
    auto_update: AutoUpdateConfig = .{},
    version_format: VersionFormat = .{},
};

/// Reason for skipping update check.
pub const SkipReason = enum {
    none,
    config_disabled,
    globally_disabled,
    ci_environment,
    network_error,
    provider_error,
    rate_limited,
    timeout,
};

/// Result of an update check.
pub const UpdateResult = struct {
    has_update: bool = false,
    skipped: bool = false,
    skip_reason: SkipReason = .none,
    current_version: []const u8,
    latest_version: ?[]const u8 = null,
    release_url: ?[]const u8 = null,
    download_url: ?[]const u8 = null,
    release_info: ?ReleaseInfo = null,
    error_message: ?[]const u8 = null,
    error_code: ?ErrorCode = null,
    display_message: ?[]const u8 = null,
};

/// Update error types with detailed information.
pub const UpdateError = error{
    // Network
    ConnectionFailed,
    ConnectionTimeout,
    DnsResolutionFailed,
    SslHandshakeFailed,
    NetworkUnreachable,

    // HTTP
    HttpBadRequest,
    HttpUnauthorized,
    HttpForbidden,
    HttpNotFound,
    HttpRateLimited,
    HttpServerError,
    HttpError,

    // Parse
    InvalidJson,
    MissingField,
    InvalidFormat,
    ParseError,

    // Config
    InvalidUrl,
    InvalidConfig,
    MissingRequiredField,

    // File
    FileNotFound,
    FileReadError,
    FileWriteError,
    PermissionDenied,

    // Update
    DownloadFailed,
    ChecksumMismatch,
    InstallFailed,
    BackupFailed,
    RollbackFailed,
    NoDownloadUrl,
    CommandFailed,

    // Other
    OutOfMemory,
    ReadFailed,
    HashFailed,
    GloballyDisabled,
    BackgroundCheckingDisabled,
};

/// Get detailed error information for an UpdateError.
pub fn getUpdateErrorInfo(err: UpdateError) ErrorInfo {
    return switch (err) {
        error.ConnectionFailed => getErrorDescription(.connection_failed),
        error.ConnectionTimeout => getErrorDescription(.connection_timeout),
        error.DnsResolutionFailed => getErrorDescription(.dns_resolution_failed),
        error.SslHandshakeFailed => getErrorDescription(.ssl_handshake_failed),
        error.NetworkUnreachable => getErrorDescription(.network_unreachable),
        error.HttpBadRequest => getErrorDescription(.http_bad_request),
        error.HttpUnauthorized => getErrorDescription(.http_unauthorized),
        error.HttpForbidden => getErrorDescription(.http_forbidden),
        error.HttpNotFound => getErrorDescription(.http_not_found),
        error.HttpRateLimited => getErrorDescription(.http_rate_limited),
        error.HttpServerError => getErrorDescription(.http_server_error),
        error.HttpError => getErrorDescription(.http_unknown_status),
        error.InvalidJson => getErrorDescription(.invalid_json),
        error.MissingField => getErrorDescription(.missing_field),
        error.InvalidFormat => getErrorDescription(.invalid_field_type),
        error.ParseError => getErrorDescription(.malformed_response),
        error.InvalidUrl => getErrorDescription(.invalid_url),
        error.InvalidConfig => getErrorDescription(.invalid_config),
        error.MissingRequiredField => getErrorDescription(.missing_required_field),
        error.FileNotFound => getErrorDescription(.file_not_found),
        error.FileReadError => getErrorDescription(.file_read_error),
        error.FileWriteError => getErrorDescription(.file_write_error),
        error.PermissionDenied => getErrorDescription(.permission_denied),
        error.DownloadFailed => getErrorDescription(.download_failed),
        error.ChecksumMismatch => getErrorDescription(.checksum_mismatch),
        error.InstallFailed => getErrorDescription(.install_failed),
        error.BackupFailed => getErrorDescription(.backup_failed),
        error.RollbackFailed => getErrorDescription(.rollback_failed),
        else => getErrorDescription(.unknown),
    };
}

// Tests
test "ErrorCode descriptions" {
    const info = getErrorDescription(.connection_failed);
    try std.testing.expect(info.message.len > 0);
    try std.testing.expect(info.details != null);
    try std.testing.expect(info.suggestion != null);
}

test "UpdateError info" {
    const info = getUpdateErrorInfo(error.HttpNotFound);
    try std.testing.expectEqual(ErrorCode.http_not_found, info.code);
}

test "MessageConfig defaults" {
    const config = MessageConfig{};
    try std.testing.expect(config.show_update_available);
    try std.testing.expect(!config.silent);
}

test "AutoUpdateConfig defaults" {
    const config = AutoUpdateConfig{};
    try std.testing.expect(!config.enabled);
    try std.testing.expect(config.prompt_before_update);
    try std.testing.expect(config.backup_current);
}

test "VersionFormat defaults" {
    const format = VersionFormat{};
    try std.testing.expectEqualStrings(".", format.separator);
}

test "SkipReason enum" {
    const reason: SkipReason = .network_error;
    try std.testing.expectEqual(SkipReason.network_error, reason);
}
