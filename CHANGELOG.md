# Changelog

All notable changes to wick. Versions follow [Semantic Versioning](https://semver.org).
Each release's notes are taken from this file.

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
