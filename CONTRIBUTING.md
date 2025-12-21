# Contributing to updater.zig

Thank you for your interest in contributing to updater.zig! This document provides guidelines and information for contributors.

## Code of Conduct

Please be respectful and constructive in all interactions. We welcome contributors of all skill levels.

## Getting Started

1. Fork the repository
2. Clone your fork:
   ```bash
   git clone https://github.com/YOUR_USERNAME/updater.zig.git
   cd updater.zig
   ```
3. Create a branch for your changes:
   ```bash
   git checkout -b feature/your-feature-name
   ```

## Development Setup

### Prerequisites

- Zig 0.15.0 or later
- Git

### Building

```bash
# Build the library
zig build

# Run tests
zig build test --summary all

# Run examples
zig build examples

# Format code
zig fmt src/ examples/
```

## Making Changes

### Code Style

- Use `zig fmt` to format all code
- Follow Zig naming conventions (snake_case for functions/variables, PascalCase for types)
- Add documentation comments for public APIs
- Keep functions focused and single-purpose

### Testing

- Add tests for all new functionality
- Ensure all existing tests pass
- Test on multiple platforms if possible

```bash
# Run all tests
zig build test --summary all

# Run with verbose output
zig build test --summary all 2>&1
```

### Documentation

- Update documentation for any API changes
- Add examples for new features
- Keep README.md up to date

## Submitting Changes

1. Commit your changes with clear, descriptive messages:

   ```bash
   git commit -m "feat: add custom comparator support"
   ```

2. Push to your fork:

   ```bash
   git push origin feature/your-feature-name
   ```

3. Open a Pull Request with:
   - Clear description of changes
   - Reference to any related issues
   - Test results

### Commit Message Format

Use conventional commits:

- `feat:` - New feature
- `fix:` - Bug fix
- `docs:` - Documentation changes
- `test:` - Adding or updating tests
- `refactor:` - Code refactoring
- `chore:` - Maintenance tasks

## Reporting Issues

When reporting issues, please include:

- Zig version (`zig version`)
- Operating system and version
- Steps to reproduce
- Expected vs actual behavior
- Error messages (if any)

## Feature Requests

We welcome feature requests! Please:

- Search existing issues first
- Describe the use case
- Explain how it should work
- Consider implementation complexity

## Questions

For questions about usage or implementation:

- Check the [documentation](https://muhammad-fiaz.github.io/updater.zig/)
- Search existing issues
- Open a new issue with the `question` label

## License

By contributing, you agree that your contributions will be licensed under the MIT License.

## Thank You!

Your contributions help make updater.zig better for everyone!
