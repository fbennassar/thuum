# project-packaging — thuum

## Purpose
Installer, MIT license, README quickstart, and CONTRIBUTING.md for open-source release.

## Requirements

**PP-1: Make Install**
The system SHALL provide a `make install` target that copies `thuum.sh` to `~/.local/bin/thuum` (executable) and creates `~/.config/thuum/` if absent.

| Scenario | Given | When | Then |
|----------|-------|------|------|
| Fresh install | no prior install | `make install` | binary at `~/.local/bin/thuum`, config dir exists |
| Fallback | system lacks `make` | `./install.sh` run | identical result via standalone script |

**PP-2: Uninstall**
The system SHALL provide `make uninstall` that removes the installed binary from `~/.local/bin/thuum`.

**PP-3: Documentation**
The repository MUST contain: MIT `LICENSE`, `README.md` with quickstart (install → configure → play in under 3 minutes), and `CONTRIBUTING.md` with code style and PR process.

| Scenario | Given | When | Then |
|----------|-------|------|------|
| New user onboarding | repo cloned | follows README quickstart | installs, configures a game, launches in <3 min |
