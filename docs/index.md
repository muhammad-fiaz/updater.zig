---
layout: home

hero:
  name: updater.zig
  text: Update Checker & Auto-Updater for Zig
  tagline: Production-grade update management with multi-provider support, custom versioning, and flexible configurations
  actions:
    - theme: brand
      text: Get Started
      link: /guide/getting-started
    - theme: alt
      text: View on GitHub
      link: https://github.com/muhammad-fiaz/updater.zig

features:
  - icon: 🔄
    title: Multi-Provider Support
    details: GitHub, GitLab, Codeberg, and custom/self-hosted providers out of the box
  - icon: 📦
    title: Auto-Update
    details: Download and install updates automatically with configurable workflows
  - icon: 🎯
    title: Flexible Versioning
    details: Semantic, custom (0.01.1-release), date-based, and numeric version formats
  - icon: 💬
    title: Custom Messages
    details: Full control over what messages are displayed, when, and how
  - icon: 🔒
    title: Privacy First
    details: Global opt-out, CI detection, and no surprise networking
  - icon: ⚡
    title: Zero Dependencies
    details: Pure Zig implementation with no external runtime dependencies
---

## Quick Start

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

## Installation

```bash
zig fetch --save https://github.com/muhammad-fiaz/updater.zig/archive/refs/tags/v0.1.0.tar.gz
```

## Requirements

- Zig 0.15.0 or later
- Network access (only when checking is enabled)
