# 🕯️ wick

[![CI](https://github.com/iraklikairakli/wick/actions/workflows/ci.yml/badge.svg)](https://github.com/iraklikairakli/wick/actions/workflows/ci.yml)
[![Release](https://img.shields.io/github/v/release/iraklikairakli/wick?color=cba6f7)](https://github.com/iraklikairakli/wick/releases)
[![License: MIT](https://img.shields.io/badge/license-MIT-89b4fa)](LICENSE)

**A fast, good-looking terminal for people who live in zsh, Kubernetes, Claude Code and Codex.**
One command to install, one command to undo.

![A wick session: prompt, kubectl, the prod guard and the ai helper](screenshots/session.svg)

- **Fast**: about 60 ms to open a new terminal and about 8 ms per prompt, even in large repos.
- **Safe**: mutating `kubectl` and `helm` commands ask first on production clusters, and the prompt turns red there.
- **Integrated**: Claude Code and Codex get a status line, notifications and tab titles.
- **Themed**: 9 color themes with a live preview. One switch recolors the terminal, prompt, fzf and status line.
- **Reversible**: every change is marked, backed up and undone by `./uninstall.sh`.

## Contents

[Install](#install) · [Features](#features) · [Themes](#themes) · [Commands](#commands) · [Configuration](#configuration) · [What it changes](#what-it-changes) · [Uninstall](#uninstall) · [Development](#development)

## Install

Requirements: Ubuntu or Debian (apt) and zsh. GNOME Terminal, Claude Code and Codex are optional; their steps are skipped when they are not installed.

```bash
git clone https://github.com/iraklikairakli/wick.git
cd wick
./install.sh
```

Then open a new terminal window and restart Claude Code or Codex. To check the setup, run `wick doctor`.

**Try it first, without installing anything:**

```bash
docker run -it --rm ghcr.io/iraklikairakli/wick
```

| Option | Effect |
|---|---|
| `--theme NAME` | Color theme (default `catppuccin-mocha`, see [Themes](#themes)) |
| `--lang en\|ka` | Language of the greeting and notifications (English or Georgian) |
| `--no-packages` | Don't install apt packages |
| `--no-font` | Skip the Nerd Font download |
| `--no-gnome` | Don't touch GNOME Terminal |
| `--no-claude` / `--no-codex` | Don't touch Claude Code / Codex settings |

Running `./install.sh` again is safe. It updates files without duplicating anything, keeps your settings and theme, and leaves a `starship.toml` you edited in place (the new default goes to `~/.config/wick/starship.toml.new`).

## Features

### Prompt and shell

| | |
|---|---|
| **Starship prompt** | Directory, git branch and status, Kubernetes context and namespace, language versions, command duration and clock. Segments appear only when relevant. |
| **Exit codes explained** | `✘ 137 KILL` and `✘ 127 NOTFOUND` instead of a bare number. |
| **Greeting** | One line in each new terminal: `🌙 Good evening, you · 19:48 · ☸ context`. |
| **Modern CLI** | `eza`, `bat`, `fzf` (Ctrl+R history, Ctrl+T files, Alt+C directories), `zoxide`, `btop`, autosuggestions and syntax highlighting. |
| **Lazy nvm** | `nvm` loads the first time you use it instead of adding about 300 ms to every new terminal. |

### Kubernetes

| | |
|---|---|
| **Prod guard** | On a production context, `kubectl delete/apply/scale/rollout restart/…` and `helm install/upgrade/uninstall/…` ask `continue? [y/N]` first. Read-only commands, `--dry-run` and scripts are never interrupted. |
| **☸ when it matters** | The kube context is global, so the prompt doesn't show it everywhere. It appears as you start typing `kubectl`, `helm`, `k9s` or an alias for one, so you see where a command will go before you press Enter. `wick set k8s-prompt always` shows it all the time. |
| **Prod at a glance** | Production contexts show as `🔥 ☸ name` in red in the prompt, the greeting and the Claude status line. |
| **Short names** | EKS ARNs (`arn:aws:eks:…:cluster/name`) are shown as just `name`. |

### Productivity

| | |
|---|---|
| **`here`** | The commands you ran in this directory, newest first. `here -r` includes subdirectories, and **Alt+R** opens them in fzf. |
| **`ai`** | `ai find the 5 biggest files here` puts the command on your prompt line; it runs only when you press Enter. You can also type the request and press **Alt+E**. Any language works. By default it uses Claude Code with `haiku` (fast and cheap); `wick set ai codex` switches to Codex, and `wick set ai-model sonnet` picks another model. The model is shown while it thinks. |
| **Updates** | Once a day wick checks for a new [release](https://github.com/iraklikairakli/wick/releases) in the background. When one is out you get a desktop notification with **Update now** and **Later** buttons, listing what changed. `wick set auto-update on` installs releases by itself, and `wick update` works from the terminal. |

### Claude Code and Codex

![Claude Code status line](screenshots/statusline.svg)

| | |
|---|---|
| **Claude Code status line** | Model, effort and fast mode; directory and git; Kubernetes context; context-window bar; lines changed; **5-hour and 7-day usage** with reset times; estimated cost; session time. Colors go from green to yellow to red as limits fill up. |
| **Codex** | Theme, a status line built from Codex's own items (model, reasoning, directory, git, context, 5-hour and weekly limits) and a live tab title. Settings you already have take precedence. |
| **Notifications** | A desktop notification and a sound when Claude or Codex finishes, showing the first line of the reply, or when Claude needs permission. You only get them when you're not looking at the terminal. |
| **Tab titles** | Tabs running Claude are titled `🤖 project`. |

## Themes

Run `wick theme` to browse the themes with a live preview, or `wick theme tokyo-night` to switch directly. The terminal changes immediately; new shells pick up the prompt, fzf and status-line colors.

| | | |
|:---:|:---:|:---:|
| ![Catppuccin Mocha](screenshots/theme-catppuccin-mocha.svg) | ![Tokyo Night](screenshots/theme-tokyo-night.svg) | ![Dracula](screenshots/theme-dracula.svg) |
| `catppuccin-mocha` | `tokyo-night` | `dracula` |
| ![Gruvbox Dark](screenshots/theme-gruvbox-dark.svg) | ![Rosé Pine](screenshots/theme-rose-pine.svg) | ![Catppuccin Latte](screenshots/theme-catppuccin-latte.svg) |
| `gruvbox-dark` | `rose-pine` | `catppuccin-latte` (light) |

`nord`, `one-dark` and `kanagawa` are available as well. A theme is a single file of `key=value` lines in [`themes/`](themes).

## Commands

| Command | |
|---|---|
| `wick doctor` | Check that every piece is installed and wired up |
| `wick bench` | Measure startup and prompt time and show the slowest prompt segments |
| `wick theme [name]` | Pick a theme with a live preview; `wick theme list` lists them |
| `wick set <key> <value>` | Change a setting, e.g. `wick set sound off`, `wick set lang ka`, `wick set ai codex` |
| `wick update` / `wick version` | Update to the newest version and show the changelog / show the installed version |
| `wick preview` | Render the Claude Code status line with sample data |
| `wick notify-test` | Send a test notification |
| `wick config` | Open `config.sh` in `$EDITOR` |
| `here [-r] [N]` | Commands run in this directory |
| `ai <request>` | Turn a description into a command on your prompt line |

## Configuration

Use `wick set …` or edit `~/.config/wick/config.sh`:

```bash
WICK_THEME=catppuccin-mocha   # color theme (wick theme)
WICK_LANG=en                  # en | ka
WICK_GREETING=1               # one-line greeting in new terminals
WICK_NOTIFY=1                 # desktop notifications from Claude Code / Codex
WICK_SOUND=1                  # sound with notifications
WICK_NOTIFY_ALWAYS=0          # 1 = notify even while a terminal is focused
WICK_NOTIFY_IDLE=0            # 1 = also notify on "Claude is waiting for your input"
WICK_SL_K8S=1                 # Kubernetes context in the Claude status line
WICK_SL_COST=1                # estimated cost in the Claude status line
WICK_K8S_PROMPT=typing        # ☸ in the prompt: typing (while you type kubectl/helm/…) | always
WICK_PROD_GUARD=1             # confirm mutating kubectl/helm on production
WICK_DIRHIST=1                # remember commands per directory (here, Alt+R)
WICK_UPDATE_CHECK=1           # daily background check for new releases
WICK_AUTO_UPDATE=0            # 1 = install new releases by itself (else: notification with an Update button)
WICK_AI=claude                # AI behind `ai` and Alt+E: claude | codex
WICK_AI_MODEL=                # empty = haiku (claude) / your Codex default; e.g. sonnet, opus
# WICK_PROD_PATTERN='prod|prd|production|live'   # regex for production contexts
```

To change the prompt layout, edit `~/.config/starship.toml` ([Starship docs](https://starship.rs/config/)).

If you have your own `claude` wrappers (for example separate work and personal profiles), call `_wick_claude <label>` to keep the tab titles:

```zsh
claude-work() { CLAUDE_CONFIG_DIR="$HOME/.claude-work" _wick_claude work "$@" }
```

If you already have an `alias claude=…`, wick leaves it alone.

## What it changes

| Where | What |
|---|---|
| `~/.zshrc` | One line that sources `~/.config/wick/wick.zsh` |
| `~/.config/wick/` | Scripts, settings, the active theme and backups (`state/`) |
| `~/.config/starship.toml` | The prompt (your previous file is backed up) |
| GNOME Terminal | A new profile `✨ wick`, set as default. Your old profile is untouched. |
| `~/.config/gtk-3.0/gtk.css` | A marked block with terminal padding |
| `~/.claude*/settings.json` | `statusLine` and `Stop`/`Notification` hooks; your other hooks are kept |
| `~/.codex/config.toml` | `notify` and a few `[tui]` keys, each line marked `# wick` |
| `git config --global` | `core.untrackedCache = true`, only if you haven't set it yourself |
| `~/.local/share/fonts/wick/` | The Nerd Font |
| `~/.local/share/wick/dirhist` | Per-directory history for `here` (mode 600). Commands starting with a space are not recorded. |
| `~/.local/bin/wick` | The `wick` command (a symlink) |

## Uninstall

```bash
./uninstall.sh                # --keep-font keeps the font
```

This restores your GNOME Terminal profile, `~/.zshrc`, `starship.toml`, the Claude Code settings, the Codex `config.toml` and git config as they were. Apt packages stay installed.

## Development

```bash
tests/run.sh    # ~310 checks in a throw-away $HOME
```

The tests cover the status line, notifications, Codex config editing, the install, reinstall and uninstall round trip, zsh startup in a real pty, the prod guard, themes and updates. They need bash, zsh, jq, git and python3.

Releases: bump `VERSION`, add a section to [`CHANGELOG.md`](CHANGELOG.md), then push a tag (`git tag v1.1.0 && git push origin v1.1.0`). GitHub Actions publishes the release with those notes, a source tarball and the Docker image. Users see it within a day.

The screenshots are generated from wick's own output with invented data (`tools/ansi2svg.py`), so they never contain anything from a real machine.

## License

MIT
