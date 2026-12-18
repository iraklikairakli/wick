# Changelog

All notable changes to wick. Versions follow [Semantic Versioning](https://semver.org).
Each release's notes are taken from this file.

## [Unreleased]

### Added
- macOS support (beta): Homebrew install, the Nerd Font cask, notifications through Notification Center with sound, and an **Update now** button via `alerter`. Every script also runs on the bash 3.2 that macOS ships.
- `wick theme` also colors iTerm2 (a `✨ wick` dynamic profile), Ghostty and kitty, on Linux and macOS. `./uninstall.sh` removes these again.
- `wick update` follows a rewritten published history when you have no commits of your own in the clone.
- `wick gnome` makes `✨ wick` the default GNOME Terminal profile again, and `wick doctor` warns when it isn't. Without wick's font, icons show as boxes and Georgian letters overlap.
- New README demo GIFs and screenshots, recorded with VHS in Docker from made-up data (`tools/demo/make.sh`).

### Fixed
- The `wick theme` preview now fills the whole preview pane with the theme's background.
- The test suite can no longer change the real desktop's GNOME settings: it uses stand-ins for `gsettings` and `dconf`.
- The greeting falls back to `$USERNAME` when `$USER` is unset (for example in containers).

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
