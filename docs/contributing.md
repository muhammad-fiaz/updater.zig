# Contributing

Thank you for considering contributing to updater.zig.

## Code of Conduct

Please be respectful and constructive in all interactions.

## How to Contribute

### Reporting Bugs

1. Check existing issues to avoid duplicates
2. Use the bug report template
3. Include:
   - Zig version
   - Operating system
   - Steps to reproduce
   - Expected vs actual behavior

### Suggesting Features

1. Check existing issues and discussions
2. Describe the use case
3. Explain why this would benefit the project

### Pull Requests

1. Fork the repository
2. Create a feature branch from `main`
3. Make your changes
4. Run tests: `zig build test`
5. Run formatter: `zig fmt src/ examples/`
6. Submit a pull request

## Development Setup

```bash
# Clone the repository
git clone https://github.com/username/updater.zig.git
cd updater.zig

# Run tests
zig build test

# Run examples
zig build examples

# Check formatting
zig fmt --check src/ examples/

# Build documentation
cd docs
bun install
bun run docs:dev
```

## Coding Standards

### Zig Code

- Follow Zig style guide
- Use `zig fmt` before committing
- Write documentation comments for public APIs
- Add tests for new functionality

### Documentation

- Use clear, professional language
- No emojis in prose
- Include code examples
- Keep examples self-contained

## Testing

- All new features must have tests
- Tests should not make real network requests
- Use mock responses for provider tests

## License

By contributing, you agree that your contributions will be licensed under the MIT License.
