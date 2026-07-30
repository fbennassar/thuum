# cli-interface — thuum

## Purpose
getopts-based argument parsing for `--logs`, `--help`, `--version` flags.

## Requirements

**CI-1: Flag Parsing**
The system SHALL parse flags via `getopts`. Supported: `-l`/`--logs`, `-h`/`--help`, `-v`/`--version`.

| Scenario | Given | When | Then |
|----------|-------|------|------|
| Help | — | `thuum --help` or `-h` | prints usage text, exits 0 |
| Version | — | `thuum --version` or `-v` | prints version string, exits 0 |
| Unknown flag | — | `thuum --foo` | prints error + usage hint, exits 1 |
| Combined | `--logs` passed | game launched | attached mode activated, no other side effects |
