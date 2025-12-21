# updater.zig

A production-grade update checker and auto-updater for Zig applications, supporting multiple Git hosting providers and flexible configurations.

[![CI](https://github.com/muhammad-fiaz/updater.zig/actions/workflows/ci.yml/badge.svg)](https://github.com/muhammad-fiaz/updater.zig/actions/workflows/ci.yml)
[![License: MIT](https://img.shields.io/badge/License-MIT-yellow.svg)](https://opensource.org/licenses/MIT)

**Documentation:** [https://muhammad-fiaz.github.io/updater.zig/](https://muhammad-fiaz.github.io/updater.zig/)

## Features

- **Multi-Provider Support**: GitHub, GitLab, Codeberg, and custom/self-hosted providers
- **Flexible Versioning**: Semantic versioning, custom formats (0.01.1-release), date-based, numeric
- **Auto-Update**: Download and install updates automatically with configurable workflows
- **Custom Messages**: Full control over what messages are displayed and when
- **Build-Time Checking**: Integrate update checks into your build process
- **Runtime Checking**: Foreground and background update checking
- **Global Opt-Out**: Respect user preferences via environment variables
- **CI Detection**: Automatically disabled in CI environments
- **Zero Surprise Networking**: No network requests without explicit configuration

## Requirements

- Zig 0.15.0 or later
- Network access (only when checking is enabled)

## Installation

### Using `zig fetch` (Recommended)

```bash
zig fetch --save https://github.com/muhammad-fiaz/updater.zig/archive/refs/tags/v0.1.0.tar.gz
```

### In `build.zig`

```zig
const updater_dep = b.dependency("updater", .{
    .target = target,
    .optimize = optimize,
});
exe.root_module.addImport("updater", updater_dep.module("updater"));
```

## Quick Start

### Basic Update Check

```zig
const std = @import("std");
const updater = @import("updater");

pub fn main() !void {
    var gpa = std.heap.GeneralPurposeAllocator(.{}){};
    defer _ = gpa.deinit();
    const allocator = gpa.allocator();

    const result = try updater.checkGitHub(
        allocator,
        "muhammad-fiaz",
        "updater.zig",
        "0.0.1",
    );

    if (result.has_update) {
        std.debug.print("Update available: {s}\n", .{result.latest_version.?});
    }
}
```

### Custom Message Configuration

```zig
const result = try updater.checkForUpdates(allocator, .{
    .provider = updater.providers.github,
    .owner = "muhammad-fiaz",
    .repo = "updater.zig",
    .current_version = "0.0.1",
    .messages = .{
        .show_update_available = true,
        .show_errors = true,
        .show_network_errors = false,
        .update_available_message = "🎉 A new version is available!",
        .custom_download_url = "https://github.com/muhammad-fiaz/updater.zig/releases",
        .update_command = "zig fetch --save <url>",
        .silent = false,
    },
});
```

### Custom Version Format (0.01.1-release)

```zig
const result = try updater.checkForUpdates(allocator, .{
    .provider = updater.providers.github,
    .owner = "owner",
    .repo = "repo",
    .current_version = "0.01.1-release",
    .comparator = updater.version.custom_format,
    .version_format = .{
        .allow_leading_zeros = true,
        .suffix_pattern = "-release",
    },
});
```

### Auto-Update Configuration

```zig
const result = try updater.checkForUpdates(allocator, .{
    .provider = updater.providers.github,
    .owner = "owner",
    .repo = "repo",
    .current_version = "1.0.0",
    .auto_update = .{
        .enabled = true,
        .auto_download = true,
        .auto_install = false,
        .prompt_before_update = true,
        .install_command = "zig build install",
        .pre_update_command = "echo 'Backing up...'",
        .post_update_command = "echo 'Update complete!'",
    },
});
```

## Providers

| Provider           | Type       | Usage                                                              |
| ------------------ | ---------- | ------------------------------------------------------------------ |
| GitHub             | Cloud      | `updater.providers.github`                                         |
| GitLab             | Cloud      | `updater.providers.gitlab`                                         |
| Codeberg           | Cloud      | `updater.providers.codeberg`                                       |
| Self-Hosted Gitea  | On-premise | `updater.providers.gitea("https://git.example.com")`               |
| Self-Hosted GitLab | On-premise | `updater.providers.selfHostedGitlab("https://gitlab.example.com")` |
| Custom             | Any        | `updater.providers.custom(name, buildUrl, parseResponse, headers)` |

## Version Comparators

| Comparator      | Format              | Example             |
| --------------- | ------------------- | ------------------- |
| `semantic`      | SemVer              | 1.2.3, v1.2.3-alpha |
| `custom_format` | Custom with suffix  | 0.01.1-release      |
| `numeric`       | Numeric             | 1.2, 1.10           |
| `date_based`    | Calendar versioning | 2024.01.15          |
| `lexical`       | String comparison   | alpha, beta         |

## Message Control

Control exactly what messages are displayed:

```zig
.messages = .{
    // What to show
    .show_update_available = true,
    .show_up_to_date = true,
    .show_skipped = false,
    .show_errors = true,
    .show_network_errors = false,

    // Custom messages
    .update_available_message = "New version available!",
    .up_to_date_message = "You're on the latest version.",
    .error_message = "Could not check for updates.",

    // Custom URLs and commands
    .custom_download_url = "https://example.com/releases",
    .update_command = "zig fetch --save <url>",

    // Silent mode
    .silent = false,
}
```

## Global Opt-Out

Users can disable update checking globally:

```bash
export ZIG_UPDATE_CHECK_DISABLE=1
```

## Examples

See the `examples/` directory for complete examples:

- `basic.zig` - All basic features and configurations
- `custom_provider.zig` - Creating custom providers
- `runtime_check.zig` - Runtime checking options
- `version_compare.zig` - Version comparison formats

Run examples:

```bash
zig build example
```

## Testing

```bash
zig build test --summary all
```

## API Reference

See the [full documentation](https://muhammad-fiaz.github.io/updater.zig/) for complete API reference.

### Core Types

- `UpdateConfig` - Full configuration for update checking
- `UpdateResult` - Result of an update check
- `MessageConfig` - Message display configuration
- `AutoUpdateConfig` - Auto-update settings
- `VersionFormat` - Custom version format configuration
- `GitProvider` - Provider abstraction

### Main Functions

- `checkForUpdates(allocator, config)` - Perform update check
- `checkGitHub(allocator, owner, repo, version)` - Quick GitHub check
- `checkGitLab(allocator, owner, repo, version)` - Quick GitLab check
- `checkCodeberg(allocator, owner, repo, version)` - Quick Codeberg check
- `startBackgroundChecker(allocator, config)` - Start background checking
- `formatUpdateMessage(allocator, result, config)` - Format display message
- `printUpdateMessage(result, config)` - Print message to stderr

## License

MIT License - Copyright (c) 2025 Muhammad Fiaz

See [LICENSE](LICENSE) for details.
