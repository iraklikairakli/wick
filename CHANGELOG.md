# Changelog

All notable changes to wick. Versions follow [Semantic Versioning](https://semver.org).
Each release's notes are taken from this file.

## [Unreleased]

## [1.3.4] - 2026-12-21

### Changed
- GNOME Terminal: icons are now full size. The `✨ wick` profile uses "DejaVuSansM Nerd Font" in place of its "Mono" variant, which squeezed every icon into one cell and made them too small to read. Letters, Georgian included, are the same.
- The prompt and the Claude Code status line put two spaces after an icon, so a full-size icon never touches the text after it. This looks right with both kinds of font, in any terminal.

## [1.3.3] - 2026-12-21

### Fixed
- Right after the first install on Linux, the terminal could look broken: no icons in the prompt, and text in a wide, uneven font. A terminal that is already running doesn't know a font installed after it started, and a new window or tab belongs to the same running terminal. Now:
  - the installer says to close **all** terminal windows when it has just installed the font,
  - `wick doctor` warns when your terminal is older than the font,
  - the `✨ wick` GNOME Terminal profile falls back to the plain DejaVu Sans Mono, so text stays sharp and evenly spaced even before the restart.
- Without a UTF-8 locale (for example root over SSH on a server), every new shell printed `character not in range` and the prompt had no OS icon.

## [1.3.2] - 2026-12-21

wick now installs the same way on Ubuntu 22.04, 24.04 and 26.04, and all three are tested on every change.

### Fixed
- Ubuntu 22.04: `ls` had no icons, because `eza` isn't in its package list. The installer now gets the official `eza` binary when apt doesn't have it (`./uninstall.sh` removes it again).
- Ubuntu 22.04: the Codex status line and theme were skipped, because its Python is older than 3.11. The installer adds `python3-tomli`.
- A failed font download (offline, proxy) stopped the whole install. It is now a warning and the rest is installed.

## [1.3.1] - 2026-12-21

### Fixed
- `./install.sh` on a new machine stopped right after the banner, without a message. It now installs, and asks for the language as before.

### Security
- The CI workflow runs with a read-only GitHub token.

## [1.3.0] - 2026-12-21

wick is for everyone who works in a shell, not only for Kubernetes users. This release makes the everyday parts better: faster startup, an `ai` that is easy to set up and safer, and aliases.

### Added
- `wick alias`: your own aliases without editing files. `wick alias gs 'git status'` adds or changes one, `wick alias` lists them, `wick alias rm gs` removes, `wick alias edit` opens the file. They work at once in the current shell, survive updates, and `wick uninstall` hands them back (`~/.wick-aliases.zsh`).
- `ai` answers questions too: `ai what does chmod 644 mean?` prints a short answer instead of a command.
- `ai` works out of the box with whichever of Claude Code or Codex you have. With neither it says how to install one; when the AI fails it shows the AI's own error (for example that you need to sign in). `wick doctor` shows which one is used.
- `wick uninstall`, so you don't need to remember where the clone is.

### Faster
- A new terminal opens in about 40 ms instead of 54 (measured with `wick bench` on an Apple silicon Mac). The setup code of starship, fzf and zoxide is cached in `~/.cache/wick` and rebuilt when the program changes; the greeting and the Kubernetes context no longer start any programs; the completion system does its full check once a day.

### Security
- `~/.config/wick` and its `state/` folder are now readable only by you. `state/` holds backups of your Claude and Codex settings, which were world-readable copies.
- Control characters are stripped from what `ai` gets back, so a reply can't hide part of a command with escape codes. As before, nothing `ai` writes runs until you press Enter.
- The per-directory history (`here`) skips lines that look like they carry a secret (`password`, `token`, `api_key`, `Authorization`, …).

### Fixed
- `ai what is this?` failed with "zsh: no matches found": zsh read `?`, `*` and `[ ]` in your words as file patterns.
- A command that `ai` returned in \`inline code\` quotes kept the quotes.
- `~/.local/bin` was added to `PATH` again in every nested shell.

### Changed
- The README is rewritten for everyone who uses a terminal, with setup steps for macOS and Linux, an `ai` setup guide, a security and privacy section and troubleshooting. Kubernetes features are described as what they are: optional.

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
