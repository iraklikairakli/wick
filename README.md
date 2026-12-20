<div align="center">

# 🕯️ wick

**Your terminal, made fast, good-looking and AI-assisted. One command to install, one to undo.**

[![CI](https://github.com/iraklikairakli/wick/actions/workflows/ci.yml/badge.svg)](https://github.com/iraklikairakli/wick/actions/workflows/ci.yml)
[![Release](https://img.shields.io/github/v/release/iraklikairakli/wick?color=cba6f7)](https://github.com/iraklikairakli/wick/releases)
[![License: MIT](https://img.shields.io/badge/license-MIT-89b4fa)](LICENSE)
![Linux](https://img.shields.io/badge/Linux-apt-a6e3a1)
![macOS](https://img.shields.io/badge/macOS-Homebrew-a6e3a1)

<img src="screenshots/demo.gif" alt="wick: the prompt with git status and clock, ai turning words into a command, Alt+R recalling what you ran in this directory, and a confirmation before a risky command on production" width="100%">

</div>

wick sets up the terminal you already use (Terminal.app, iTerm2, GNOME Terminal, Ghostty, kitty) for everyday work in zsh. It is for anyone who works in a shell: developers in any language, system administrators, data and platform engineers, students. It is not a new terminal app and not a framework: it is a small set of shell files that you can read, and remove with one command.

| ⚡ Fast | 🤖 AI on the command line | 🎨 Themed | 🔒 Careful | ↩️ Reversible |
|---|---|---|---|---|
| About 40 ms to open a terminal and 12 ms per prompt (`wick bench` measures yours) | `ai find files bigger than 100 MB` writes the command for you to check | 9 themes for terminal, prompt, fzf and status line at once | Nothing AI writes runs by itself; no keys stored; no telemetry | Every change is backed up and undone by `wick uninstall` |

## Contents

[Install](#install) · [First five minutes](#first-five-minutes) · [Features](#features) · [Themes](#themes) · [Commands](#commands) · [Configuration](#configuration) · [Security and privacy](#security-and-privacy) · [Performance](#performance) · [What it changes](#what-it-changes) · [Uninstall](#uninstall) · [Troubleshooting](#troubleshooting) · [Development](#development)

## Install

**macOS** (needs [Homebrew](https://brew.sh)) and **Linux** (Ubuntu, Debian and other apt systems) use the same three lines:

```bash
git clone https://github.com/iraklikairakli/wick.git
cd wick
./install.sh
```

Then open a new terminal window. `wick doctor` checks that every piece is in place and tells you how to fix what isn't.

| | macOS | Linux |
|---|---|---|
| Packages | Homebrew: fzf, bat, eza, fd, zoxide, starship, … | apt: the same tools (asks for `sudo` once) |
| Font | DejaVu Sans Mono Nerd Font (Homebrew cask) | the same font, into `~/.local/share/fonts/wick` |
| Terminal profile | Terminal.app: a `✨ wick` profile, set as default. iTerm2: a `✨ wick` profile to pick. | GNOME Terminal: a `✨ wick` profile, set as default |
| Ghostty, kitty | follow the theme by themselves | follow the theme by themselves |
| Shell | zsh (already the macOS default) | zsh is installed; if it isn't your login shell yet: `chsh -s $(command -v zsh)` |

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
| `--no-terminal` | Don't create the `✨ wick` terminal profile |
| `--no-claude` / `--no-codex` | Don't touch Claude Code / Codex settings |

Running `./install.sh` again is safe: it updates files without duplicating anything and keeps your settings, theme, aliases and any `starship.toml` you edited.

## First five minutes

```bash
wick doctor                      # is everything set up?
wick theme                       # pick colors with a live preview
ai show the 5 biggest files here # words → a command on your prompt line (needs Claude Code or Codex)
wick alias gs 'git status'       # your own shortcut, kept across updates
z proj                           # jump to a directory you use often (zoxide)
```

Keys worth knowing: **Ctrl+R** searches history, **Ctrl+T** finds a file, **Alt+C** changes directory, **Alt+R** lists what you ran *in this directory*, **Alt+E** turns the line you typed into a command. On a Mac, Alt is the Option key (wick's terminal profiles make it work, see [On a Mac](#on-a-mac)).

### Setting up `ai`

`ai` uses an AI command-line tool that you install and sign in to yourself. wick stores no API key and talks to no service on its own.

1. Install one of them, then run it once to sign in:

   | | Install | Sign in |
   |---|---|---|
   | [Claude Code](https://claude.com/claude-code) | `curl -fsSL https://claude.ai/install.sh \| bash` | `claude` |
   | [Codex](https://developers.openai.com/codex) | `npm install -g @openai/codex` | `codex` |

2. That's it. If you have both, choose with `wick set ai claude` or `wick set ai codex`; if you have one, wick uses it.

`wick doctor` shows which one `ai` will use. If `ai` gets no answer it prints the tool's own error (for example that you need to sign in).

## Features

### The prompt

| | |
|---|---|
| **Only what matters** | Directory, git branch and status, the version of the language in the project you are in (Node, Python, Go, Rust, Java, Ruby, PHP), how long the last command took, and the clock. A segment shows only when it applies. |
| **Exit codes explained** | `✘ 137 KILL` and `✘ 127 NOTFOUND` instead of a bare number. |
| **Greeting** | One line in each new terminal: `🌙 Good evening, you · 19:48`. `wick set greeting off` removes it. |

### `ai`: words in, a command out

```console
❯ ai find every file changed in the last hour
❯ find . -type f -mmin -60          ← appears on your prompt line. Edit it, or press Enter.

❯ ai what does chmod 644 mean?
🤖 644 = rw-r--r--: the owner can read and write, everyone else can only read.
```

- **Nothing runs by itself.** The command is placed on your prompt line; it runs when you press Enter.
- A question that no command answers gets a short answer instead.
- Any language works: `ai იპოვე დიდი ფაილები`.
- Typed a sentence already? Press **Alt+E** and the line becomes the command. This also works for text with quotes or apostrophes, which the shell would otherwise try to interpret.
- Fast and cheap by default (Claude's `haiku`). `wick set ai-model sonnet` picks another model; the model is shown while it thinks.

### History that knows where you were

| | |
|---|---|
| **`here`** | The commands you ran in this directory, newest first. `here -r` includes subdirectories; **Alt+R** opens them in fzf. Useful when you return to a project after a month and need "that command". |
| **fzf** | Ctrl+R history, Ctrl+T files (with a preview), Alt+C directories. |
| **zoxide** | `z name` jumps to a directory you visit often. |
| **Suggestions** | Commands are suggested from your history as you type (→ accepts) and highlighted green or red before you run them. |

### Your aliases

```bash
wick alias gs 'git status'       # add or change
wick alias serve 'python3 -m http.server 8000'
wick alias                       # list them
wick alias rm gs                 # remove
wick alias edit                  # open the file in $EDITOR
```

An alias works at once in the shell where you added it and in every new one. They live in `~/.config/wick/aliases.zsh`, a plain file that is yours: updates never touch it, and `wick uninstall` hands it back to you.

### Better defaults for everyday tools

`ls` is [`eza`](https://eza.rocks) (icons, git status), `cat` is [`bat`](https://github.com/sharkdp/bat) (syntax highlighting), `top` is [`btop`](https://github.com/aristocratos/btop). Each applies only if the tool is installed, and the original is one word away (`command ls`). `nvm`, if you use it, loads the first time you need it instead of adding about 300 ms to every new terminal.

### AI coding agents: Claude Code and Codex

<img src="screenshots/statusline.png" alt="The Claude Code status line at 12%, 63% and 91% context: model, effort, directory, git, context bar, lines changed, 5-hour and 7-day usage with reset times, cost and session time" width="100%">

If you use these, wick adds (and skips all of it if you don't):

| | |
|---|---|
| **Claude Code status line** | Model, effort and fast mode; directory and git; context-window bar; lines changed; **5-hour and 7-day usage** with reset times; estimated cost; session time. Green to yellow to red as limits fill up. |
| **Codex** | Theme, a status line built from Codex's own items and a live tab title. Settings you already have take precedence. |
| **Notifications** | A desktop notification and a sound when the agent finishes (with the first line of its reply) or needs your permission. Only when you are not looking at the terminal. |
| **Tab titles** | Tabs running Claude are titled `🤖 project`. |

### Kubernetes (only if you use it)

Everything here stays out of the way until `kubectl` or `helm` is on your machine.

| | |
|---|---|
| **☸ when it matters** | The cluster shows in the prompt as soon as you start typing `kubectl`, `helm`, `k9s` or an alias for one, so you see where a command will go before you press Enter. |
| **Production guard** | On a production context, commands that change things (`kubectl delete/apply/scale`, `helm upgrade`, …) ask `continue? [y/N]` first. Read-only commands, `--dry-run` and scripts are never interrupted. |
| **Prod at a glance** | Production contexts show as `🔥 ☸ name` in red. Which names count as production is a setting (`WICK_PROD_PATTERN`). |

### Updates

Once a day wick checks for a new [release](https://github.com/iraklikairakli/wick/releases) in the background. When one is out you get a desktop notification with **Update now** and **Later** buttons listing what changed. `wick update` does it from the terminal; `wick set auto-update on` installs releases by itself; `wick set update-check off` stops the check.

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

Terminal colors change immediately in **Terminal.app**, **GNOME Terminal**, **Ghostty** and **kitty**. **iTerm2** gets a `✨ wick` profile that follows the theme; make it the default once in Settings → Profiles. A theme is a single file of `key=value` lines in [`themes/`](themes), so adding your own is copying one file.

### On a Mac

The installer gives **Terminal.app** a `✨ wick` profile (theme colors, the Nerd Font, and **Option as Meta**) and makes it the default; your own profiles are untouched and come back when you uninstall. Option as Meta is what makes **Alt+R**, **Alt+E** and **Alt+C** work: by default the Option key types characters like `®` instead. wick sets the same in iTerm2, Ghostty and kitty (the left Option key; the right one still types special characters). If you switched Terminal.app to another profile, `wick terminal` brings `✨ wick` back.

## Commands

| Command | |
|---|---|
| `wick doctor` | Check that every piece is installed and wired up, with the fix for each problem |
| `wick bench` | Measure startup and prompt time and show the slowest prompt segments |
| `wick theme [name]` | Pick a theme with a live preview; `wick theme list` lists them |
| `wick alias [name 'command']` | Your aliases: list, add or change; `wick alias rm name`; `wick alias edit` |
| `wick set <key> <value>` | Change a setting, e.g. `wick set sound off`, `wick set lang ka`, `wick set ai codex` |
| `wick update` / `wick version` | Update to the newest release and show what changed / show the installed version |
| `wick terminal` | Make `✨ wick` the default terminal profile again (Terminal.app, GNOME Terminal) |
| `wick preview` | Render the Claude Code status line with sample data |
| `wick notify-test` | Send a test notification |
| `wick config` | Open `config.sh` in `$EDITOR` |
| `wick uninstall` | Remove wick and put everything back |
| `ai <request>` | Turn a description into a command on your prompt line (also **Alt+E**) |
| `here [-r] [N]` | Commands run in this directory (also **Alt+R**) |

## Configuration

Use `wick set …` or edit `~/.config/wick/config.sh`:

```bash
WICK_THEME=catppuccin-mocha   # color theme (wick theme)
WICK_LANG=en                  # en | ka
WICK_GREETING=1               # one-line greeting in new terminals
WICK_AI=claude                # AI behind `ai` and Alt+E: claude | codex
WICK_AI_MODEL=                # empty = haiku (claude) / your Codex default; e.g. sonnet, opus
WICK_DIRHIST=1                # remember commands per directory (here, Alt+R)
WICK_UPDATE_CHECK=1           # daily background check for new releases
WICK_AUTO_UPDATE=0            # 1 = install new releases by itself (else: a notification with a button)
WICK_NOTIFY=1                 # desktop notifications from Claude Code / Codex
WICK_SOUND=1                  # sound with notifications
WICK_NOTIFY_ALWAYS=0          # 1 = notify even while a terminal is focused
WICK_NOTIFY_IDLE=0            # 1 = also notify on "Claude is waiting for your input"
WICK_SL_COST=1                # estimated cost in the Claude status line
WICK_SL_K8S=1                 # Kubernetes context in the Claude status line
WICK_K8S_PROMPT=typing        # ☸ in the prompt: typing (while you type kubectl/helm/…) | always
WICK_PROD_GUARD=1             # confirm changing kubectl/helm commands on production
# WICK_PROD_PATTERN='prod|prd|production|live'   # regex for production contexts
```

To change the prompt layout, edit `~/.config/starship.toml` ([Starship docs](https://starship.rs/config/)). wick never overwrites your edits; a new default goes to `~/.config/wick/starship.toml.new`.

If you have your own `claude` wrappers (for example separate work and personal profiles), call `_wick_claude <label>` to keep the tab titles:

```zsh
claude-work() { CLAUDE_CONFIG_DIR="$HOME/.claude-work" _wick_claude work "$@" }
```

## Security and privacy

- **AI never runs anything.** `ai` and Alt+E only put text on your prompt line; you read it and press Enter. Control characters are stripped from the reply so nothing can be hidden in it. The AI tool is started with no tools (Claude) or in a read-only sandbox (Codex): it cannot read or change your files.
- **What `ai` sends:** the words you typed, your OS type, and the path of the current directory. No file contents, no history, no environment variables. It goes through the Claude Code or Codex CLI you signed in to, under that account.
- **No keys, no telemetry.** wick stores no credentials and contacts nothing except GitHub (the daily update check, a `git fetch` of this repository; turn it off with `wick set update-check off`).
- **Private files.** `~/.config/wick` is readable only by you (it holds backups of your Claude and Codex settings). The per-directory history is mode 600, skips commands that start with a space, and skips lines that look like they carry a secret (`password`, `token`, `api_key`, `Authorization`, …).
- **Updates** come from the git repository you cloned, over the remote you set, and only to tagged releases. Automatic installation is off by default.
- **The installer** asks for `sudo` only for `apt` on Linux, never on macOS. Two downloads are not from your package manager: the Nerd Font on Linux (from the [Nerd Fonts releases](https://github.com/ryanoasis/nerd-fonts/releases)) and Starship on systems whose apt doesn't carry it (the official [starship.rs](https://starship.rs) installer). `--no-font` and `--no-packages` skip them.

Found a security problem? Please open an issue, or a private security advisory on GitHub.

## Performance

Speed is a feature here, and it is measured rather than assumed. On an Apple silicon Mac:

| | |
|---|---|
| New terminal (zsh startup with everything loaded) | about 40 ms |
| Prompt after each command | about 12 ms |

`wick bench` measures both on your machine and names the slowest prompt segments. How it stays fast: the setup code of starship, fzf and zoxide is cached and re-read instead of re-run (rebuilt when the program is upgraded); the greeting, the Kubernetes context and the per-directory history use shell builtins instead of starting programs; the completion system is fully checked once a day; `nvm` loads on first use; the update check runs detached. No background process stays running.

## What it changes

| Where | What |
|---|---|
| `~/.zshrc` | One line that sources `~/.config/wick/wick.zsh` |
| `~/.config/wick/` | Scripts, settings, your aliases, the active theme and backups (`state/`) |
| `~/.config/starship.toml` | The prompt (your previous file is backed up) |
| GNOME Terminal (Linux) | A new profile `✨ wick`, set as default. Your old profile is untouched. |
| Terminal.app (macOS) | A new profile `✨ wick`, set as default (and in the windows that used the old default). Your old profiles are untouched. |
| iTerm2 (macOS) | A dynamic profile `✨ wick` (`~/Library/Application Support/iTerm2/DynamicProfiles/wick.json`) |
| Ghostty / kitty | A theme file, plus two marked lines in their config that select it (only if you haven't set a theme yourself) |
| `~/.config/gtk-3.0/gtk.css` (Linux) | A marked block with terminal padding |
| `~/.claude*/settings.json` | `statusLine` and `Stop`/`Notification` hooks; your other hooks are kept |
| `~/.codex/config.toml` | `notify` and a few `[tui]` keys, each line marked `# wick` |
| `git config --global` | `core.untrackedCache = true`, only if you haven't set it yourself |
| Font | Linux: `~/.local/share/fonts/wick/`. macOS: the Homebrew cask. |
| `~/.local/share/wick/dirhist` | Per-directory history for `here` (mode 600) |
| `~/.cache/wick/` | Cached setup code of starship, fzf and zoxide |
| `~/.local/bin/wick` | The `wick` command (a symlink) |

## Uninstall

```bash
wick uninstall                # or ./uninstall.sh in the clone; --keep-font keeps the font
```

This restores your terminal profiles and configs, `~/.zshrc`, `starship.toml`, the Claude Code settings, the Codex `config.toml` and git config as they were. Your aliases are saved to `~/.wick-aliases.zsh`. Packages (apt / Homebrew) stay installed.

## Troubleshooting

| Problem | Fix |
|---|---|
| Icons show as boxes | The terminal isn't using the Nerd Font. `wick terminal` (Terminal.app, GNOME Terminal), or pick the `✨ wick` profile in iTerm2, or set the font `DejaVuSansM Nerd Font Mono` in your terminal. |
| Alt+R / Alt+E type odd characters on a Mac | The Option key isn't acting as Alt. `wick terminal`, or in your terminal's settings turn on "Use Option as Meta key". |
| `ai` says "no answer" | It prints the reason underneath. Usually the AI tool isn't signed in: run `claude` (or `codex`) once. |
| `ai what's this` waits for more input | The apostrophe opens a quote in the shell. Type the sentence and press **Alt+E** instead, or leave the apostrophe out. |
| Something else looks wrong | `wick doctor` checks every piece and prints the fix. |
| The installer couldn't install some packages (macOS) | It lists them; the full Homebrew log is in `~/.config/wick/state/brew.log`. |

## Development

```bash
tests/run.sh    # ~400 checks in a throw-away $HOME, about 2 minutes
```

The tests cover the status line, notifications, Codex config editing, the install, reinstall and uninstall round trip, zsh startup in a real pty, `ai` (including that it never runs what it gets back), aliases, the init cache, the prod guard, themes, the Terminal.app profile and updates. They need bash, zsh, jq, git and python3, and run in CI on Ubuntu and on macOS (where the scripts run on the bash 3.2 macOS ships). They never touch the real desktop: `gsettings`, `dconf`, `defaults`, `osascript`, `alerter` and notifications are replaced by stand-ins.

Releases: bump `VERSION`, add a section to [`CHANGELOG.md`](CHANGELOG.md), then push a tag (`git tag v1.3.0 && git push origin v1.3.0`). GitHub Actions publishes the release with those notes, a source tarball and the Docker image. Users see it within a day.

The screenshots and GIFs are recorded with [VHS](https://github.com/charmbracelet/vhs) in a Docker container with made-up data, so they never contain anything from a real machine. To re-record them: `tools/demo/make.sh`.

## License

MIT
