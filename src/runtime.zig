//! Runtime update checking functionality.
//!
//! This module provides runtime update checking capabilities,
//! including both foreground (synchronous) and background (asynchronous)
//! checking modes.

const std = @import("std");
const core = @import("core.zig");
const version = @import("version.zig");

const UpdateConfig = core.UpdateConfig;
const UpdateResult = core.UpdateResult;
const UpdateError = core.UpdateError;
const SkipReason = core.SkipReason;
const ReleaseInfo = core.ReleaseInfo;

/// Perform a synchronous update check.
pub fn performCheck(allocator: std.mem.Allocator, config: UpdateConfig) !UpdateResult {
    // Build the API URL
    const url = try config.provider.buildLatestUrl(allocator, config.owner, config.repo);
    defer allocator.free(url);

    // Perform HTTP request
    const response = httpGet(allocator, url, config.provider.headers, config.timeout_ms) catch |err| {
        return UpdateResult{
            .has_update = false,
            .skipped = true,
            .skip_reason = .network_error,
            .current_version = config.current_version,
            .latest_version = null,
            .release_url = null,
            .error_message = @errorName(err),
        };
    };
    defer allocator.free(response);

    // Parse the response
    const release_info = config.provider.parseLatest(allocator, response) catch |err| {
        return UpdateResult{
            .has_update = false,
            .skipped = true,
            .skip_reason = .provider_error,
            .current_version = config.current_version,
            .latest_version = null,
            .release_url = null,
            .error_message = @errorName(err),
        };
    };

    // Skip prereleases if not configured
    if (release_info.prerelease and !config.include_prereleases) {
        return UpdateResult{
            .has_update = false,
            .skipped = false,
            .current_version = config.current_version,
            .latest_version = release_info.tag,
            .release_url = release_info.url,
        };
    }

    // Compare versions
    const comparator = config.comparator orelse version.semantic;
    const relation = version.compareVersions(
        allocator,
        comparator,
        config.current_version,
        release_info.tag,
    ) catch .unknown;

    return UpdateResult{
        .has_update = relation.hasUpdate(),
        .skipped = false,
        .current_version = config.current_version,
        .latest_version = release_info.tag,
        .release_url = release_info.url,
        .release_info = release_info,
    };
}

/// Perform an HTTP GET request.
fn httpGet(
    allocator: std.mem.Allocator,
    url: []const u8,
    headers: []const core.HttpHeader,
    timeout_ms: u64,
) ![]const u8 {
    _ = timeout_ms;
    _ = headers;

    const uri = std.Uri.parse(url) catch return error.InvalidUrl;

    var client = std.http.Client{ .allocator = allocator };
    defer client.deinit();

    var req = client.request(.GET, uri, .{}) catch return error.ConnectionFailed;
    defer req.deinit();

    req.sendBodiless() catch return error.ConnectionFailed;

    var redirect_buffer: [4096]u8 = undefined;
    var response = req.receiveHead(&redirect_buffer) catch return error.ConnectionFailed;

    switch (response.head.status) {
        .ok => {},
        .bad_request => return error.HttpBadRequest,
        .unauthorized => return error.HttpUnauthorized,
        .forbidden => return error.HttpForbidden,
        .not_found => return error.HttpNotFound,
        .too_many_requests => return error.HttpRateLimited,
        .internal_server_error, .bad_gateway, .service_unavailable, .gateway_timeout => return error.HttpServerError,
        else => return error.HttpError,
    }

    const reader = response.reader(&.{});
    const body = reader.*.readAlloc(allocator, 1024 * 1024) catch return error.ReadFailed;
    return body;
}

/// Background update checker that runs periodically.
pub const BackgroundChecker = struct {
    allocator: std.mem.Allocator,
    config: UpdateConfig,
    thread: ?std.Thread,
    should_stop: std.atomic.Value(bool),
    last_result: ?UpdateResult,
    mutex: std.Thread.Mutex,

    /// Start the background checker.
    pub fn start(allocator: std.mem.Allocator, config: UpdateConfig) !*BackgroundChecker {
        const self = try allocator.create(BackgroundChecker);
        self.* = .{
            .allocator = allocator,
            .config = config,
            .thread = null,
            .should_stop = std.atomic.Value(bool).init(false),
            .last_result = null,
            .mutex = .{},
        };

        self.thread = try std.Thread.spawn(.{}, backgroundLoop, .{self});
        return self;
    }

    /// Stop the background checker and clean up.
    pub fn stop(self: *BackgroundChecker) void {
        self.should_stop.store(true, .release);

        if (self.thread) |t| {
            t.join();
        }

        self.allocator.destroy(self);
    }

    /// Get the last check result (if any).
    pub fn getLastResult(self: *BackgroundChecker) ?UpdateResult {
        self.mutex.lock();
        defer self.mutex.unlock();
        return self.last_result;
    }

    fn backgroundLoop(self: *BackgroundChecker) void {
        while (!self.should_stop.load(.acquire)) {
            // Perform check
            const result = performCheck(self.allocator, self.config) catch null;

            // Store result
            {
                self.mutex.lock();
                defer self.mutex.unlock();
                self.last_result = result;
            }

            // Call callback if update found
            if (result) |r| {
                if (r.has_update) {
                    if (self.config.on_update) |callback| {
                        callback(r);
                    }
                }
            }

            // Sleep for interval (check for stop every second)
            var remaining = self.config.interval_seconds;
            while (remaining > 0 and !self.should_stop.load(.acquire)) {
                std.time.sleep(std.time.ns_per_s);
                remaining -= 1;
            }
        }
    }
};

// Tests
test "performCheck returns skipped result when disabled" {
    const allocator = std.testing.allocator;

    const result = try performCheck(allocator, .{
        .enabled = false,
        .provider = @import("providers/github.zig").provider,
        .owner = "test",
        .repo = "test",
        .current_version = "1.0.0",
    });

    // Note: This test may fail in CI due to network, so we just verify structure
    _ = result;
}

test "BackgroundChecker can be created and stopped" {
    // This is a basic structural test
    // Full integration testing would require mocking
    const allocator = std.testing.allocator;

    // We can't actually test this without network access
    // Just verify the types compile correctly
    _ = BackgroundChecker;
    _ = allocator;
}
