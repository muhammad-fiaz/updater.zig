//! Main module for updater.zig library.
//!
//! Author: Muhammad Fiaz
//! License: MIT
//! Repository: https://github.com/muhammad-fiaz/updater.zig

const std = @import("std");

pub const core = @import("core.zig");
pub const version = @import("version.zig");
pub const providers = @import("providers.zig");
pub const runtime = @import("runtime.zig");
pub const build_integration = @import("build_integration.zig");

pub const GitProvider = core.GitProvider;
pub const ReleaseInfo = core.ReleaseInfo;
pub const UpdateConfig = core.UpdateConfig;
pub const UpdateResult = core.UpdateResult;
pub const UpdateError = core.UpdateError;
pub const SkipReason = core.SkipReason;
pub const HttpHeader = core.HttpHeader;
pub const MessageConfig = core.MessageConfig;
pub const AutoUpdateConfig = core.AutoUpdateConfig;
pub const VersionFormat = core.VersionFormat;

pub const VersionComparator = version.VersionComparator;
pub const VersionRelation = version.VersionRelation;
pub const SemanticVersion = version.SemanticVersion;
pub const CustomVersion = version.CustomVersion;

pub const VERSION = "0.1.0";
pub const NAME = "updater.zig";
pub const REPOSITORY = "https://github.com/muhammad-fiaz/updater.zig";
pub const DOCS_URL = "https://muhammad-fiaz.github.io/updater.zig/";

pub fn checkForUpdates(allocator: std.mem.Allocator, config: UpdateConfig) !UpdateResult {
    if (isGloballyDisabled()) {
        return UpdateResult{
            .has_update = false,
            .skipped = true,
            .skip_reason = .globally_disabled,
            .current_version = config.current_version,
            .display_message = if (!config.messages.silent and config.messages.show_skipped)
                "Update check disabled via environment variable"
            else
                null,
        };
    }

    if (!config.enabled) {
        return UpdateResult{
            .has_update = false,
            .skipped = true,
            .skip_reason = .config_disabled,
            .current_version = config.current_version,
            .display_message = if (!config.messages.silent and config.messages.show_skipped)
                "Update check disabled in configuration"
            else
                null,
        };
    }

    if (isCI()) {
        return UpdateResult{
            .has_update = false,
            .skipped = true,
            .skip_reason = .ci_environment,
            .current_version = config.current_version,
            .display_message = if (!config.messages.silent and config.messages.show_skipped)
                "Update check skipped in CI environment"
            else
                null,
        };
    }

    return runtime.performCheck(allocator, config);
}

pub fn checkGitHub(
    allocator: std.mem.Allocator,
    owner: []const u8,
    repo: []const u8,
    current_version: []const u8,
) !UpdateResult {
    return checkForUpdates(allocator, .{
        .provider = providers.github,
        .owner = owner,
        .repo = repo,
        .current_version = current_version,
    });
}

pub fn checkGitLab(
    allocator: std.mem.Allocator,
    owner: []const u8,
    repo: []const u8,
    current_version: []const u8,
) !UpdateResult {
    return checkForUpdates(allocator, .{
        .provider = providers.gitlab,
        .owner = owner,
        .repo = repo,
        .current_version = current_version,
    });
}

pub fn checkCodeberg(
    allocator: std.mem.Allocator,
    owner: []const u8,
    repo: []const u8,
    current_version: []const u8,
) !UpdateResult {
    return checkForUpdates(allocator, .{
        .provider = providers.codeberg,
        .owner = owner,
        .repo = repo,
        .current_version = current_version,
    });
}

pub fn startBackgroundChecker(allocator: std.mem.Allocator, config: UpdateConfig) !*runtime.BackgroundChecker {
    if (isGloballyDisabled()) {
        return error.GloballyDisabled;
    }
    if (!config.background) {
        return error.BackgroundCheckingDisabled;
    }
    return runtime.BackgroundChecker.start(allocator, config);
}

pub const AutoUpdater = struct {
    allocator: std.mem.Allocator,
    config: UpdateConfig,
    download_path: ?[]const u8 = null,
    backup_path: ?[]const u8 = null,

    pub fn init(allocator: std.mem.Allocator, config: UpdateConfig) AutoUpdater {
        return .{
            .allocator = allocator,
            .config = config,
        };
    }

    pub fn deinit(self: *AutoUpdater) void {
        if (self.download_path) |p| self.allocator.free(p);
        if (self.backup_path) |p| self.allocator.free(p);
    }

    pub fn checkAndUpdate(self: *AutoUpdater) !UpdateResult {
        const result = try checkForUpdates(self.allocator, self.config);

        if (result.has_update and self.config.auto_update.enabled) {
            if (self.config.auto_update.prompt_before_update) {
                return result;
            }

            if (self.config.auto_update.auto_download) {
                try self.download(result);

                if (self.config.auto_update.auto_install) {
                    try self.install();
                }
            }
        }

        return result;
    }

    pub fn download(self: *AutoUpdater, result: UpdateResult) !void {
        if (self.config.auto_update.pre_update_command) |cmd| {
            try executeCommand(self.allocator, cmd);
        }

        const download_url = result.download_url orelse result.release_url orelse return error.NoDownloadUrl;

        const download_dir = self.config.auto_update.download_dir orelse getTempDir();
        const filename = getFilenameFromUrl(download_url);
        const filepath = try std.fmt.allocPrint(self.allocator, "{s}/{s}", .{ download_dir, filename });

        try downloadFile(self.allocator, download_url, filepath);

        if (self.config.auto_update.verify_checksum) {
            if (self.config.auto_update.expected_checksum) |expected| {
                const actual = try computeFileChecksum(self.allocator, filepath);
                defer self.allocator.free(actual);
                if (!std.mem.eql(u8, actual, expected)) {
                    self.allocator.free(filepath);
                    return error.ChecksumMismatch;
                }
            }
        }

        self.download_path = filepath;
    }

    pub fn install(self: *AutoUpdater) !void {
        if (self.config.auto_update.backup_current) {
            try self.backupCurrent();
        }

        if (self.config.auto_update.install_command) |cmd| {
            try executeCommand(self.allocator, cmd);
        }

        if (self.config.auto_update.post_update_command) |cmd| {
            try executeCommand(self.allocator, cmd);
        }

        if (self.config.auto_update.restart_after_update) {
            if (self.config.auto_update.restart_command) |cmd| {
                try executeCommand(self.allocator, cmd);
            }
        }
    }

    pub fn backupCurrent(self: *AutoUpdater) !void {
        var path_buf: [std.fs.max_path_bytes]u8 = undefined;
        const exe_path = std.fs.selfExePath(&path_buf) catch return;

        const backup_path = try std.fmt.allocPrint(self.allocator, "{s}.backup", .{exe_path});
        self.backup_path = backup_path;

        std.fs.copyFileAbsolute(exe_path, backup_path, .{}) catch return;
    }

    pub fn rollback(self: *AutoUpdater) !void {
        if (self.backup_path) |backup| {
            var path_buf: [std.fs.max_path_bytes]u8 = undefined;
            const exe_path = std.fs.selfExePath(&path_buf) catch return error.RollbackFailed;
            std.fs.copyFileAbsolute(backup, exe_path, .{}) catch return error.RollbackFailed;
        }
    }

    pub fn cleanup(self: *AutoUpdater) void {
        if (self.download_path) |p| {
            std.fs.cwd().deleteFile(p) catch {};
            self.allocator.free(p);
            self.download_path = null;
        }
        if (self.backup_path) |p| {
            std.fs.cwd().deleteFile(p) catch {};
            self.allocator.free(p);
            self.backup_path = null;
        }
    }
};

pub fn checkAndUpdate(allocator: std.mem.Allocator, config: UpdateConfig) !UpdateResult {
    var updater_instance = AutoUpdater.init(allocator, config);
    defer updater_instance.deinit();
    return updater_instance.checkAndUpdate();
}

pub fn downloadUpdate(allocator: std.mem.Allocator, result: UpdateResult, config: UpdateConfig) !void {
    var updater_instance = AutoUpdater.init(allocator, config);
    defer updater_instance.deinit();
    try updater_instance.download(result);
}

pub fn installUpdate(allocator: std.mem.Allocator, result: UpdateResult, config: UpdateConfig) !void {
    _ = result;
    var updater_instance = AutoUpdater.init(allocator, config);
    defer updater_instance.deinit();
    try updater_instance.install();
}

pub fn executeCommand(allocator: std.mem.Allocator, command: []const u8) !void {
    var args: std.ArrayListUnmanaged([]const u8) = .empty;
    defer args.deinit(allocator);

    if (@import("builtin").os.tag == .windows) {
        try args.append(allocator, "cmd.exe");
        try args.append(allocator, "/c");
    } else {
        try args.append(allocator, "/bin/sh");
        try args.append(allocator, "-c");
    }
    try args.append(allocator, command);

    var child = std.process.Child.init(args.items, allocator);
    child.stderr_behavior = .Ignore;
    child.stdout_behavior = .Ignore;
    const term = try child.spawnAndWait();

    if (term.Exited != 0) {
        return error.CommandFailed;
    }
}

pub fn downloadFile(allocator: std.mem.Allocator, url: []const u8, filepath: []const u8) !void {
    const uri = std.Uri.parse(url) catch return error.InvalidUrl;

    var client = std.http.Client{ .allocator = allocator };
    defer client.deinit();

    var req = client.request(.GET, uri, .{}) catch return error.ConnectionFailed;
    defer req.deinit();

    req.sendBodiless() catch return error.ConnectionFailed;

    var redirect_buffer: [4096]u8 = undefined;
    var response = req.receiveHead(&redirect_buffer) catch return error.ConnectionFailed;

    if (response.head.status != .ok) {
        return error.DownloadFailed;
    }

    const reader = response.reader(&.{});
    const body = reader.*.readAlloc(allocator, 100 * 1024 * 1024) catch return error.DownloadFailed;
    defer allocator.free(body);

    const file = std.fs.cwd().createFile(filepath, .{}) catch return error.DownloadFailed;
    defer file.close();
    file.writeAll(body) catch return error.DownloadFailed;
}

pub fn computeFileChecksum(allocator: std.mem.Allocator, filepath: []const u8) ![]const u8 {
    const file = std.fs.cwd().openFile(filepath, .{}) catch return error.FileNotFound;
    defer file.close();

    const content = file.readToEndAlloc(allocator, 100 * 1024 * 1024) catch return error.ReadFailed;
    defer allocator.free(content);

    var hash: [32]u8 = undefined;
    std.crypto.hash.sha2.Sha256.hash(content, &hash, .{});

    var hex: [64]u8 = undefined;
    _ = std.fmt.bufPrint(&hex, "{}", .{std.fmt.fmtSliceHexLower(&hash)}) catch return error.HashFailed;

    return allocator.dupe(u8, &hex) catch return error.OutOfMemory;
}

fn getTempDir() []const u8 {
    if (@import("builtin").os.tag == .windows) {
        return "C:\\Temp";
    } else {
        return "/tmp";
    }
}

fn getFilenameFromUrl(url: []const u8) []const u8 {
    if (std.mem.lastIndexOf(u8, url, "/")) |idx| {
        return url[idx + 1 ..];
    }
    return "download";
}

pub fn formatUpdateMessage(allocator: std.mem.Allocator, result: UpdateResult, config: UpdateConfig) ![]const u8 {
    if (config.messages.silent) {
        return allocator.dupe(u8, "") catch return error.OutOfMemory;
    }

    var message: std.ArrayListUnmanaged(u8) = .empty;
    errdefer message.deinit(allocator);

    const writer = message.writer(allocator);

    if (config.messages.message_prefix) |prefix| {
        try writer.print("{s}\n", .{prefix});
    }

    if (result.has_update) {
        if (config.messages.show_update_available) {
            if (config.messages.update_available_message) |custom_msg| {
                try writer.print("{s}\n", .{custom_msg});
            } else {
                try writer.print("Update available!\n", .{});
                try writer.print("Current version: {s}\n", .{result.current_version});
                if (result.latest_version) |latest| {
                    try writer.print("Latest version:  {s}\n", .{latest});
                }
            }

            const download_url = config.messages.custom_download_url orelse result.release_url;
            if (download_url) |u| {
                try writer.print("Download: {s}\n", .{u});
            }

            if (config.messages.update_command) |cmd| {
                try writer.print("Update command: {s}\n", .{cmd});
            }
        }
    } else if (!result.skipped) {
        if (config.messages.show_up_to_date) {
            if (config.messages.up_to_date_message) |custom_msg| {
                try writer.print("{s}\n", .{custom_msg});
            } else {
                try writer.print("You are running the latest version ({s})\n", .{result.current_version});
            }
        }
    } else {
        if (config.messages.show_skipped) {
            try writer.print("Update check skipped: {s}\n", .{@tagName(result.skip_reason)});
        }
    }

    if (config.messages.message_suffix) |suffix| {
        try writer.print("{s}\n", .{suffix});
    }

    return message.toOwnedSlice(allocator);
}

pub fn printUpdateMessage(result: UpdateResult, config: UpdateConfig) void {
    var gpa = std.heap.GeneralPurposeAllocator(.{}){};
    defer _ = gpa.deinit();

    const message = formatUpdateMessage(gpa.allocator(), result, config) catch return;
    defer gpa.allocator().free(message);

    if (message.len > 0) {
        std.debug.print("{s}", .{message});
    }
}

pub fn isGloballyDisabled() bool {
    const disable_var = std.process.getEnvVarOwned(
        std.heap.page_allocator,
        "ZIG_UPDATE_CHECK_DISABLE",
    ) catch return false;
    defer std.heap.page_allocator.free(disable_var);
    return true;
}

pub fn isCI() bool {
    const ci_vars = [_][]const u8{
        "CI",
        "CONTINUOUS_INTEGRATION",
        "GITHUB_ACTIONS",
        "GITLAB_CI",
        "CIRCLECI",
        "TRAVIS",
        "JENKINS_URL",
        "BUILDKITE",
        "DRONE",
        "AZURE_PIPELINES",
        "TEAMCITY_VERSION",
        "BITBUCKET_PIPELINES",
    };

    for (ci_vars) |var_name| {
        const val = std.process.getEnvVarOwned(
            std.heap.page_allocator,
            var_name,
        ) catch continue;
        std.heap.page_allocator.free(val);
        return true;
    }
    return false;
}

pub fn configBuilder() ConfigBuilder {
    return ConfigBuilder{};
}

pub const ConfigBuilder = struct {
    config: UpdateConfig = undefined,
    _provider: ?GitProvider = null,
    _owner: ?[]const u8 = null,
    _repo: ?[]const u8 = null,
    _version: ?[]const u8 = null,

    pub fn provider(self: *ConfigBuilder, p: GitProvider) *ConfigBuilder {
        self._provider = p;
        return self;
    }

    pub fn owner(self: *ConfigBuilder, o: []const u8) *ConfigBuilder {
        self._owner = o;
        return self;
    }

    pub fn repo(self: *ConfigBuilder, r: []const u8) *ConfigBuilder {
        self._repo = r;
        return self;
    }

    pub fn currentVersion(self: *ConfigBuilder, v: []const u8) *ConfigBuilder {
        self._version = v;
        return self;
    }

    pub fn silentMode(self: *ConfigBuilder) *ConfigBuilder {
        self.config.messages.silent = true;
        return self;
    }

    pub fn enableAutoUpdate(self: *ConfigBuilder) *ConfigBuilder {
        self.config.auto_update.enabled = true;
        return self;
    }

    pub fn customMessage(self: *ConfigBuilder, msg: []const u8) *ConfigBuilder {
        self.config.messages.update_available_message = msg;
        return self;
    }

    pub fn customDownloadUrl(self: *ConfigBuilder, url: []const u8) *ConfigBuilder {
        self.config.messages.custom_download_url = url;
        return self;
    }

    pub fn updateCommand(self: *ConfigBuilder, cmd: []const u8) *ConfigBuilder {
        self.config.messages.update_command = cmd;
        return self;
    }

    pub fn build(self: *ConfigBuilder) !UpdateConfig {
        return UpdateConfig{
            .provider = self._provider orelse return error.InvalidConfig,
            .owner = self._owner orelse return error.InvalidConfig,
            .repo = self._repo orelse return error.InvalidConfig,
            .current_version = self._version orelse return error.InvalidConfig,
            .messages = self.config.messages,
            .auto_update = self.config.auto_update,
        };
    }
};

test "isCI detection" {
    _ = isCI();
}

test "isGloballyDisabled detection" {
    _ = isGloballyDisabled();
}

test "checkForUpdates respects disabled config" {
    const allocator = std.testing.allocator;

    const result = try checkForUpdates(allocator, .{
        .enabled = false,
        .provider = providers.github,
        .owner = "test",
        .repo = "test",
        .current_version = "1.0.0",
    });

    try std.testing.expect(result.skipped);
    try std.testing.expectEqual(SkipReason.config_disabled, result.skip_reason);
}

test "ConfigBuilder creates valid config" {
    var builder = configBuilder();
    _ = builder.provider(providers.github)
        .owner("test")
        .repo("test")
        .currentVersion("1.0.0")
        .silentMode();

    const config = builder.build() catch unreachable;
    try std.testing.expect(config.messages.silent);
}

test "ConfigBuilder with auto-update" {
    var builder = configBuilder();
    _ = builder.provider(providers.github)
        .owner("test")
        .repo("test")
        .currentVersion("1.0.0")
        .enableAutoUpdate();

    const config = builder.build() catch unreachable;
    try std.testing.expect(config.auto_update.enabled);
}

test "ConfigBuilder with custom message" {
    var builder = configBuilder();
    _ = builder.provider(providers.github)
        .owner("test")
        .repo("test")
        .currentVersion("1.0.0")
        .customMessage("New version!")
        .customDownloadUrl("https://example.com")
        .updateCommand("zig fetch");

    const config = builder.build() catch unreachable;
    try std.testing.expectEqualStrings("New version!", config.messages.update_available_message.?);
    try std.testing.expectEqualStrings("https://example.com", config.messages.custom_download_url.?);
    try std.testing.expectEqualStrings("zig fetch", config.messages.update_command.?);
}

test "formatUpdateMessage for skipped check" {
    const allocator = std.testing.allocator;

    const result = UpdateResult{
        .has_update = false,
        .skipped = true,
        .skip_reason = .config_disabled,
        .current_version = "1.0.0",
    };

    const config = UpdateConfig{
        .provider = providers.github,
        .owner = "test",
        .repo = "test",
        .current_version = "1.0.0",
        .messages = .{
            .show_skipped = true,
        },
    };

    const message = try formatUpdateMessage(allocator, result, config);
    defer allocator.free(message);

    try std.testing.expect(std.mem.indexOf(u8, message, "skipped") != null);
}

test "formatUpdateMessage silent mode" {
    const allocator = std.testing.allocator;

    const result = UpdateResult{
        .has_update = true,
        .skipped = false,
        .current_version = "1.0.0",
        .latest_version = "2.0.0",
    };

    const config = UpdateConfig{
        .provider = providers.github,
        .owner = "test",
        .repo = "test",
        .current_version = "1.0.0",
        .messages = .{
            .silent = true,
        },
    };

    const message = try formatUpdateMessage(allocator, result, config);
    defer allocator.free(message);

    try std.testing.expectEqual(@as(usize, 0), message.len);
}

test "getFilenameFromUrl extracts filename" {
    const filename = getFilenameFromUrl("https://example.com/releases/v1.0.0/app.tar.gz");
    try std.testing.expectEqualStrings("app.tar.gz", filename);
}

test "getFilenameFromUrl handles no slash" {
    const filename = getFilenameFromUrl("app.tar.gz");
    try std.testing.expectEqualStrings("download", filename);
}

test "getTempDir returns valid path" {
    const temp = getTempDir();
    try std.testing.expect(temp.len > 0);
}

test "AutoUpdater initialization" {
    const allocator = std.testing.allocator;

    var updater_instance = AutoUpdater.init(allocator, .{
        .provider = providers.github,
        .owner = "test",
        .repo = "test",
        .current_version = "1.0.0",
        .auto_update = .{
            .enabled = true,
        },
    });
    defer updater_instance.deinit();

    try std.testing.expect(updater_instance.config.auto_update.enabled);
}

test "AutoUpdater cleanup" {
    const allocator = std.testing.allocator;

    var updater_instance = AutoUpdater.init(allocator, .{
        .provider = providers.github,
        .owner = "test",
        .repo = "test",
        .current_version = "1.0.0",
    });

    updater_instance.cleanup();
    try std.testing.expect(updater_instance.download_path == null);
    try std.testing.expect(updater_instance.backup_path == null);
}
