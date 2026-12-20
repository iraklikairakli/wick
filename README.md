<div align="center">

# 🕯️ wick

**A fast, good-looking terminal for people who live in zsh, Kubernetes, Claude Code and Codex.**

[![CI](https://github.com/iraklikairakli/wick/actions/workflows/ci.yml/badge.svg)](https://github.com/iraklikairakli/wick/actions/workflows/ci.yml)
[![Release](https://img.shields.io/github/v/release/iraklikairakli/wick?color=cba6f7)](https://github.com/iraklikairakli/wick/releases)
[![License: MIT](https://img.shields.io/badge/license-MIT-89b4fa)](LICENSE)
![Linux](https://img.shields.io/badge/Linux-apt-a6e3a1)
![macOS](https://img.shields.io/badge/macOS-Homebrew-a6e3a1)

One command to install, one command to undo.

<img src="screenshots/demo.gif" alt="wick: the prompt, ☸ appearing while you type kubectl, the prod guard stopping a delete on shop-prod, ai turning words into a command, and Alt+R recalling what you ran in this directory" width="100%">

</div>

What you just saw:

1. **The prompt** shows git and the clock, and **☸ the cluster appears only while you type `kubectl`**, so you know where a command is going before you press Enter.
2. On a **production** cluster it turns 🔥 red, and `kubectl delete` **asks first**.
3. **`ai show the 5 biggest files here`** puts the command on your prompt. Nothing runs until you press Enter.
4. **Alt+R** lists what you ran *in this directory*.

| ⚡ Fast | 🛡️ Safe | 🤖 Integrated | 🎨 Themed | ↩️ Reversible |
|---|---|---|---|---|
| ~60 ms to open a terminal, ~8 ms per prompt, even in big repos (`wick bench`) | Production clusters ask before mutating `kubectl` / `helm` | Status line, notifications and tab titles for Claude Code and Codex | 9 themes for the terminal, prompt, fzf and status line at once | Every change is backed up and undone by `./uninstall.sh` |

## Contents

[Install](#install) · [Features](#features) · [Themes](#themes) · [Commands](#commands) · [Configuration](#configuration) · [What it changes](#what-it-changes) · [Uninstall](#uninstall) · [Development](#development)

## Install

Requirements: **Linux** with apt (Ubuntu, Debian, …) or **macOS** with [Homebrew](https://brew.sh). Claude Code, Codex, iTerm2, Ghostty and kitty are optional: their steps are skipped when they are not installed.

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
| `--no-packages` | Don't install packages (apt / Homebrew) |
| `--no-font` | Skip the Nerd Font |
| `--no-terminal` | Don't set up the `✨ wick` terminal profile (GNOME Terminal / Terminal.app) |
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

<img src="screenshots/statusline.png" alt="The Claude Code status line at 12%, 63% and 91% context: model, effort, directory, git, cluster, context bar, lines changed, 5-hour and 7-day usage with reset times, cost and session time" width="100%">

| | |
|---|---|
| **Claude Code status line** | Model, effort and fast mode; directory and git; Kubernetes context; context-window bar; lines changed; **5-hour and 7-day usage** with reset times; estimated cost; session time. Colors go from green to yellow to red as limits fill up. |
| **Codex** | Theme, a status line built from Codex's own items (model, reasoning, directory, git, context, 5-hour and weekly limits) and a live tab title. Settings you already have take precedence. |
| **Notifications** | A desktop notification and a sound when Claude or Codex finishes, showing the first line of the reply, or when Claude needs permission. You only get them when you're not looking at the terminal. |
| **Tab titles** | Tabs running Claude are titled `🤖 project`. |

## Themes

`wick theme` opens a picker with a live preview. Enter applies it everywhere at once: the terminal, the prompt, fzf, `bat` and the Claude Code status line. Or switch directly: `wick theme tokyo-night`.

<img src="screenshots/themes.gif" alt="wick theme: scrolling through the themes with a live preview" width="100%">

| | | |
|:---:|:---:|:---:|
| <img src="screenshots/theme-catppuccin-mocha.png" alt="Catppuccin Mocha"> | <img src="screenshots/theme-tokyo-night.png" alt="Tokyo Night"> | <img src="screenshots/theme-dracula.png" alt="Dracula"> |
| `catppuccin-mocha` (default) | `tokyo-night` | `dracula` |
| <img src="screenshots/theme-gruvbox-dark.png" alt="Gruvbox Dark"> | <img src="screenshots/theme-rose-pine.png" alt="Rosé Pine"> | <img src="screenshots/theme-nord.png" alt="Nord"> |
| `gruvbox-dark` | `rose-pine` | `nord` |
| <img src="screenshots/theme-kanagawa.png" alt="Kanagawa"> | <img src="screenshots/theme-one-dark.png" alt="One Dark"> | <img src="screenshots/theme-catppuccin-latte.png" alt="Catppuccin Latte"> |
| `kanagawa` | `one-dark` | `catppuccin-latte` (light) |

Terminal colors change immediately in **GNOME Terminal**, **Terminal.app**, **Ghostty** and **kitty** (Linux and macOS). On macOS **iTerm2** gets a `✨ wick` profile that follows the theme; make it the default once in Settings → Profiles. A theme is a single file of `key=value` lines in [`themes/`](themes).

### On a Mac

The installer gives **Terminal.app** a `✨ wick` profile (theme colors, the Nerd Font, and **Option as Meta**) and makes it the default; your own profiles are untouched and come back with `./uninstall.sh`. Option as Meta is what makes **Alt+R**, **Alt+E** and fzf's **Alt+C** work: by default the Option key types characters like `®` instead. wick sets the same in iTerm2, Ghostty and kitty (the left Option key; the right one still types special characters). If you switched Terminal.app to another profile, `wick terminal` brings `✨ wick` back.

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
| `wick terminal` | Make `✨ wick` the default profile again (Terminal.app on macOS, GNOME Terminal on Linux) |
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
| Terminal.app (macOS) | A new profile `✨ wick`, set as default (and in the windows that used the old default). Your old profiles are untouched. |
| iTerm2 (macOS) | A dynamic profile `✨ wick` (`~/Library/Application Support/iTerm2/DynamicProfiles/wick.json`) |
| Ghostty / kitty | A theme file, plus two marked lines in their config that select it (only if you haven't set a theme yourself) |
| `~/.config/gtk-3.0/gtk.css` | A marked block with terminal padding |
| `~/.claude*/settings.json` | `statusLine` and `Stop`/`Notification` hooks; your other hooks are kept |
| `~/.codex/config.toml` | `notify` and a few `[tui]` keys, each line marked `# wick` |
| `git config --global` | `core.untrackedCache = true`, only if you haven't set it yourself |
| `~/.local/share/fonts/wick/` | The Nerd Font (on macOS: the Homebrew cask) |
| `~/.local/share/wick/dirhist` | Per-directory history for `here` (mode 600). Commands starting with a space are not recorded. |
| `~/.local/bin/wick` | The `wick` command (a symlink) |

## Uninstall

```bash
./uninstall.sh                # --keep-font keeps the font
```

This restores your terminal profiles and configs, `~/.zshrc`, `starship.toml`, the Claude Code settings, the Codex `config.toml` and git config as they were. Packages (apt / Homebrew) stay installed.

## Development

```bash
tests/run.sh    # ~360 checks in a throw-away $HOME, about 1.5 minutes
```

The tests cover the status line, notifications, Codex config editing, the install, reinstall and uninstall round trip, zsh startup in a real pty, the prod guard, themes, the Terminal.app profile and updates. They need bash, zsh, jq, git and python3, and run in CI on Ubuntu and on macOS (where the scripts run on the bash 3.2 macOS ships). They never touch the real desktop: `gsettings`, `dconf`, `defaults`, `osascript`, `alerter` and notifications are replaced by stand-ins.

Releases: bump `VERSION`, add a section to [`CHANGELOG.md`](CHANGELOG.md), then push a tag (`git tag v1.2.0 && git push origin v1.2.0`). GitHub Actions publishes the release with those notes, a source tarball and the Docker image. Users see it within a day.

The screenshots and GIFs are recorded with [VHS](https://github.com/charmbracelet/vhs) in a Docker container with made-up data (user `alex`, clusters `shop-stage` / `shop-prod`), so they never contain anything from a real machine. To re-record them: `tools/demo/make.sh`.

## License

MIT
