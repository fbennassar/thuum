# Contributing to thuum

Thanks for your interest in contributing! thuum is a terminal game launcher written
in Bash. Contributions are welcome — here's how to help.

## Code Style

- **Bash**: Follow [Google's Shell Style Guide](https://google.github.io/styleguide/shellguide.html).
  - Use `[[ ]]` for tests, not `[ ]`.
  - Always quote variable expansions: `"$var"`.
  - Use `$(command)` instead of backticks.
  - Functions: `snake_case()`.
  - Constants: `readonly`, UPPER_SNAKE.
- **JSON**: `games.json` is an array of game objects. Keep the schema simple.
- **Commit messages**: [Conventional Commits](https://www.conventionalcommits.org/) —
  `feat:`, `fix:`, `docs:`, `chore:`, etc.

## PR Process

1. **Open an issue first** — describe what you want to change and why.
2. Wait for the issue to get `status:approved`.
3. **Branch**: `feat/description`, `fix/description`, etc. (see `.github/CONTRIBUTING.md`
   for the full branch naming convention).
4. **Implement** with conventional commits.
5. **Run shellcheck**: `shellcheck thuum.sh` — all warnings fixed before review.
6. **Open a PR** against `main` using the PR template.
7. **Add exactly one `type:*` label** to the PR.

## Shellcheck

All shell scripts must pass `shellcheck` without errors. Install it:

```bash
# Debian/Ubuntu
sudo apt install shellcheck

# macOS
brew install shellcheck

# Or use the Makefile target
make shellcheck
```

## What to Work On

- **Good first issues**: tagged with `good first issue` — small, well-scoped tasks.
- **Ideas**: new features, stats improvements, package manager support, CI workflows.
- **Documentation**: README improvements, man page, translations.

## Questions?

Open a discussion or issue on GitHub. Happy launching!
