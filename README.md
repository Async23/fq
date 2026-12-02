# fq

[![CI](https://github.com/Async23/fq/actions/workflows/ci.yml/badge.svg?style=flat-square)](https://github.com/Async23/fq/actions/workflows/ci.yml)
[![Release](https://img.shields.io/github/v/release/Async23/fq?style=flat-square)](https://github.com/Async23/fq/releases/latest)
[![Platform: macOS 13+](https://img.shields.io/badge/macOS-13%2B-000000?style=flat-square&logo=apple&logoColor=white)](Package.swift)
[![Swift 6.0](https://img.shields.io/badge/Swift-6.0-F05138?style=flat-square&logo=swift&logoColor=white)](Package.swift)
[![License: MIT](https://img.shields.io/github/license/Async23/fq?style=flat-square)](LICENSE)

**English** · [简体中文](README_CN.md)

`fq` is a native terminal counterpart to macOS **Force Quit Applications** (`Cmd + Option + Esc`): run a single command, filter regular GUI applications in a zero-dependency Swift TUI, select one or more targets, and confirm graceful quit or force quit.

Instead of wrapping `fzf` or listing every Unix process like `btop`, `fq` queries `NSWorkspace.shared.runningApplications` and scopes strictly to `activationPolicy == .regular` desktop apps—matching what macOS treats as user-facing applications.

<picture>
  <source media="(prefers-color-scheme: dark)" srcset="docs/assets/preview-dark.svg" />
  <source media="(prefers-color-scheme: light)" srcset="docs/assets/preview-light.svg" />
  <img alt="fq macOS terminal application picker TUI preview (synthetic demo data)" src="docs/assets/preview-light.svg" width="100%" />
</picture>

## Installation

### Option 1: Prebuilt Universal Binary (Recommended, macOS 13+)

Download `fq-v0.1.0-macos-universal.tar.gz` (Apple Silicon + Intel) from [GitHub Releases](https://github.com/Async23/fq/releases/latest) and verify its SHA-256 checksum:

```sh
curl -fsSLO https://github.com/Async23/fq/releases/download/v0.1.0/fq-v0.1.0-macos-universal.tar.gz
curl -fsSLO https://github.com/Async23/fq/releases/download/v0.1.0/checksums.txt
shasum -a 256 --check --ignore-missing checksums.txt
tar -xzf fq-v0.1.0-macos-universal.tar.gz
install -d ~/.local/bin && install -m 0755 fq ~/.local/bin/fq
```

### Option 2: Build from Source

Requires macOS 13+ and Xcode Command Line Tools (Swift 6.0+):

```sh
git clone https://github.com/Async23/fq.git
cd fq
make install
```

Installs to `~/.local/bin/fq` by default.

## Usage

```sh
fq                         # interactive picker (defaults to Force Quit on confirm)
fq safari                  # open pre-filtered by "safari"
fq --quit                  # default to graceful quit (equivalent to app-level Cmd-Q)
fq --list                  # list regular GUI apps non-interactively
fq --json code             # output matching apps as JSON
```

### Navigation & Batch Selection

- **Vim-style browsing**: `j` / `k` (`↓` / `↑`) moves selection; `h` / `l` (`←` / `→`) cycles sort modes (Smart, Name, PID, State); `r` reverses sort order; `u` pauses/resumes live UI updates.
- **Multi-select & visual range**: `Space` toggles `✓` on the current app; `v` starts visual range selection (`j` / `k` to expand, `v` or `Space` to commit, `Esc` to cancel); `a` selects all visible matches, `i` inverts visible selection, and `x` clears marks.
- **Scoped filter mode**: `f` or `/` edits a filter across app name, Bundle ID, and PID. Click the footer to apply, restore, or clear it. Bracketed paste inserts a single line and is ignored as a command in browse mode.
- **Full mouse & scrollbar support**: wheel scrolls the viewport, clicking focuses a row and clicking again toggles `✓`, overflow lists render a clickable/draggable scrollbar, and header/footer controls are clickable.
- **Review before quitting**: `Enter` opens the default action (`K` for Force Quit, `t` for graceful Quit). The confirmation lists every target, including marks outside the current filter. Scroll to review the names. A `✓` marks an available target and `×` marks one that has exited. Press or click `y` to execute, or press `n`, `Esc`, `Enter`, or `Space` to return. If all marks disappear before you open confirmation, select a target again. Batch actions process the frontmost app **last**.
- **Clean terminal & signal lifecycle**: `Ctrl-Z` / `SIGTSTP`, `fg` resume, and `SIGINT` / `SIGTERM` / `SIGHUP` / `SIGQUIT` restore mouse mode, cursor visibility, and alternate screen state cleanly.

Run `fq --help` for all CLI flags.

## Process Identity & Safety Boundaries

`fq` enumerates `NSWorkspace.shared.runningApplications` filtered to `activationPolicy == .regular`:

- Includes regular desktop GUI apps (including hidden or windowless regular apps).
- Excludes CLI binaries, background daemons, and menu-bar-only agents.
- Does not claim to replicate WindowServer's private "Not Responding" badge, as macOS provides no stable public API for hung-app state.
- **PID-reuse protection**: immediately before signaling each target, `fq` re-verifies **PID + Bundle ID + process launch timestamp** against the latest live snapshot. Even if the UI list was paused with `u`, exited or recycled PIDs are skipped rather than signaling an unrelated process.

## Architecture & Development

```sh
make format       # format Swift sources
make check        # format lint, unit tests, and release build
```

The package is split into three targets:

- `FQCore`: pure Swift CLI option parsing, candidate models, fuzzy matching, and selection state machine (testable without AppKit or a live TTY).
- `FQMacOS`: AppKit workspace enumeration/termination adapters, raw terminal renderer, signal/paste/mouse decoders, and command orchestration.
- `fq`: thin executable entrypoint.

## License

[MIT](LICENSE)
