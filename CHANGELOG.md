# Changelog

All notable changes to wick. Versions follow [Semantic Versioning](https://semver.org).
Each release's notes are taken from this file.

## [Unreleased]

## [1.2.0] - 2026-12-21

macOS is now fully supported, tested on a real Mac (macOS 27, Apple silicon).

### Added
- macOS support: Homebrew install, the Nerd Font cask, notifications through Notification Center with sound, and an **Update now** button via `alerter`. Every script also runs on the bash 3.2 that macOS ships.
- **Terminal.app** gets a `✨ wick` profile (theme colors, the Nerd Font, Option as Meta) and makes it the default, like the GNOME Terminal profile on Linux. `wick theme` recolors it at once, in every open window. `wick terminal` makes it the default again, `wick doctor` warns when it isn't, and `./uninstall.sh` puts your old profiles back.
- **Alt+R, Alt+E and Alt+C work on a Mac**: the Option key acts as Alt in the Terminal.app, iTerm2, Ghostty and kitty profiles (in iTerm2, Ghostty and kitty only the left one, so the right one still types special characters).
- `wick theme` also colors iTerm2 (a `✨ wick` dynamic profile), Ghostty and kitty, on Linux and macOS. `./uninstall.sh` removes these again.
- `wick update` follows a rewritten published history when you have no commits of your own in the clone.
- `wick gnome` makes `✨ wick` the default GNOME Terminal profile again, and `wick doctor` warns when it isn't. Without wick's font, icons show as boxes and Georgian letters overlap.
- `--no-terminal` (the old `--no-gnome` still works).
- New README demo GIFs and screenshots, recorded with VHS in Docker from made-up data (`tools/demo/make.sh`).

### Fixed
- macOS: when Homebrew failed, the installer still said "✓ Homebrew packages installed" and left fzf, bat, eza and the rest missing. It now lists what is missing, shows brew's error and keeps the full log in `~/.config/wick/state/brew.log`.
- The test suite hung for up to 6 hours on a Mac with `alerter` installed: it showed a real notification and waited for a click. It now uses stand-ins for `alerter`, `osascript`, `defaults` and `open`, so it can never touch the real desktop or Terminal.app, and runs in about 1.5 minutes.
- A flaky "sound played" test on macOS (the sound starts in the background).
- The `wick theme` preview now fills the whole preview pane with the theme's background.
- The test suite can no longer change the real desktop's GNOME settings: it uses stand-ins for `gsettings` and `dconf`.
- The greeting falls back to `$USERNAME` when `$USER` is unset (for example in containers).
- Removed a dead duplicate of the update code from `bin/wick`.

## [1.1.0] - 2026-12-17

### Changed
- The kube context (☸) no longer shows in every directory. It is global, so it appeared to belong to whatever folder you were in. Now it appears as soon as you start typing `kubectl`, `helm`, `k9s`, `kubectx`, `kubens`, `stern`, `kustomize`, `oc`, `flux`, `argocd`, or an alias for one of them, so you see where a command will go before you press Enter. To show it all the time, run `wick set k8s-prompt always`.

### Fixed
- zsh no longer stops to ask "Ignore insecure directories and continue?" when a completion directory is group-writable.

## [1.0.0] - 2026-12-17

The first public release.

### Prompt and shell
- Starship prompt with git, Kubernetes, language versions, command duration and an exit-code explainer (`✘ 137 KILL`)
- About 60 ms to open a new terminal and about 8 ms per prompt. The prompt uses the git CLI and `core.untrackedCache`, computes the OS icon once and lazy-loads `nvm`.
- Nine color themes with a live-preview picker (`wick theme`). One switch recolors GNOME Terminal, the prompt, fzf and the Claude status line.

### Kubernetes
- Prod guard: mutating `kubectl` and `helm` commands on a production context ask before running
- Production contexts shown as `🔥 ☸ name` in red; EKS ARNs shortened to the cluster name

### Productivity
- `here` and Alt+R: per-directory command history
- `ai` and Alt+E: turn a description into a command, using Claude Code or Codex (`wick set ai`, `wick set ai-model`)
- Update notifications with an **Update now** button, or fully automatic updates (`wick set auto-update on`)

### Claude Code and Codex
- Claude Code status line: model, effort, context bar, 5-hour and 7-day usage, cost, git and Kubernetes
- Codex: theme, status line, tab title and notifications
- Desktop notifications when an agent finishes or needs you

### Tooling
- `wick doctor`, `wick bench`, `wick update`, `wick version`, `wick set`
- Fully reversible install (`./uninstall.sh`) and about 300 automated checks
