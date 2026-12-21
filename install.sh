#!/usr/bin/env bash
# ✨ wick installer — pretty zsh + terminal colors + Claude Code status line (Linux & macOS)
# Usage: ./install.sh [--lang en|ka] [--theme NAME] [--no-packages] [--no-font] [--no-terminal] [--no-claude] [--no-codex]
set -euo pipefail

REPO="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
DEST="$HOME/.config/wick"
STATE="$DEST/state"
MARK="# wick"

FONT_NEW=0
LANG_OPT="" THEME_OPT="" DO_PKGS=1 DO_FONT=1 DO_GNOME=1 DO_CLAUDE=1 DO_CODEX=1
while [ $# -gt 0 ]; do
  case "$1" in
    --lang) [ $# -ge 2 ] || { echo "--lang needs a value: en | ka" >&2; exit 1; }
            LANG_OPT="$2"; shift ;;
    --lang=*) LANG_OPT="${1#*=}" ;;
    --theme) [ $# -ge 2 ] || { echo "--theme needs a name (ls themes/)" >&2; exit 1; }
             THEME_OPT="$2"; shift ;;
    --theme=*) THEME_OPT="${1#*=}" ;;
    --no-packages) DO_PKGS=0 ;;
    --no-font) DO_FONT=0 ;;
    --no-terminal|--no-gnome) DO_GNOME=0 ;;
    --no-claude) DO_CLAUDE=0 ;;
    --no-codex) DO_CODEX=0 ;;
    -h|--help) sed -n '2,3p' "$0" | sed 's/^# \{0,1\}//'; exit 0 ;;
    *) echo "Unknown option: $1" >&2; exit 1 ;;
  esac
  shift
done
if [ -n "$THEME_OPT" ] && [ ! -f "$REPO/themes/$THEME_OPT.theme" ]; then
  echo "unknown theme: $THEME_OPT — one of: $(cd "$REPO/themes" && ls *.theme | sed 's/\.theme$//' | tr '\n' ' ')" >&2; exit 1
fi

# ── pretty output ───────────────────────────────────────────────────
P=$'\033[38;2;203;166;247m' G=$'\033[38;2;166;227;161m' Y=$'\033[38;2;249;226;175m'
Bl=$'\033[38;2;137;180;250m' D=$'\033[38;2;108;112;134m' Bo=$'\033[1m' R=$'\033[0m'
step() { printf '\n%s%s▸ %s%s\n' "$P" "$Bo" "$*" "$R"; }
ok()   { printf '  %s✓%s %s\n' "$G" "$R" "$*"; }
warn() { printf '  %s!%s %s\n' "$Y" "$R" "$*"; }
info() { printf '  %s·%s %s%s%s\n' "$D" "$R" "$D" "$*" "$R"; }
have() { command -v "$1" >/dev/null 2>&1; }
OS=$(uname -s)
# sed -i differs between GNU and BSD sed; this works on both and keeps symlinks
sedi() { local t; t=$(mktemp); sed "$1" "$2" > "$t" && cat "$t" > "$2"; rm -f "$t"; }
# Homebrew may not be on PATH yet (fresh Mac, brew just installed)
if [ "$OS" = Darwin ]; then
  for b in /opt/homebrew /usr/local; do
    [ -x "$b/bin/brew" ] && { case ":$PATH:" in *":$b/bin:"*) ;; *) PATH="$b/bin:$PATH" ;; esac; break; }
  done
fi

printf '%s%s\n  ✨ wick%s  %scolors · prompt · Claude Code status line%s\n' "$P" "$Bo" "$R" "$D" "$R"

if [ -z "$LANG_OPT" ]; then
  # re-install: keep the language already chosen in config.sh
  # || true: on a first install config.sh doesn't exist yet, and with pipefail a failed sed would end the script
  cur=$(sed -n 's/^WICK_LANG=\([a-z]*\).*/\1/p' "$DEST/config.sh" 2>/dev/null | head -n1) || true
  if [ -t 0 ]; then
    read -rp "  Greeting & notification language [en/ka] (${cur:-en}): " LANG_OPT || true
  fi
  LANG_OPT="${LANG_OPT:-${cur:-en}}"
fi
[[ "$LANG_OPT" == ka || "$LANG_OPT" == en ]] || { echo "--lang must be en or ka" >&2; exit 1; }

mkdir -p "$DEST/claude" "$DEST/codex" "$DEST/bin" "$STATE" "$HOME/.local/bin"
# owner only: state/ keeps backups of your Claude and Codex settings, which may hold keys
chmod 700 "$DEST" "$STATE"

# Rewrite a file in place (keeps symlinks such as a dotfile-managed settings.json intact)
write_over() { cat "$1" > "$2" && rm -f "$1"; }

# ── 1. packages ─────────────────────────────────────────────────────
if [ "$DO_PKGS" = 1 ]; then
  step "Packages"
  if [ "$OS" = Darwin ]; then
    if have brew; then
      want=(zsh git jq fzf bat fd eza zoxide btop fastfetch starship zsh-autosuggestions zsh-syntax-highlighting)
      info "brew install ${want[*]}"
      blog="$STATE/brew.log"
      HOMEBREW_NO_AUTO_UPDATE=1 brew install --quiet "${want[@]}" > "$blog" 2>&1 \
        || { info "retrying after brew update"; brew update --quiet >> "$blog" 2>&1; brew install --quiet "${want[@]}" >> "$blog" 2>&1; }
      # say what is really there — brew can fail for one formula and still install the rest
      have_f=" $(brew list --formula -1 2>/dev/null | tr '\n' ' ') " missing=()
      for p in "${want[@]}"; do [[ "$have_f" == *" $p "* ]] || missing+=("$p"); done
      if [ ${#missing[@]} -eq 0 ]; then
        ok "Homebrew packages installed"
      else
        warn "brew couldn't install: ${missing[*]}"
        tail -n 5 "$blog" | while IFS= read -r l; do info "$l"; done
        info "full log: ${blog/#$HOME/~} · retry: brew install ${missing[*]}"
      fi
      # notifications with an [Update now] button
      have alerter || { brew install --quiet vjeantet/tap/alerter >/dev/null 2>&1 && ok "alerter (Update button in notifications)"; } \
        || info "alerter not installed — update notifications won't have a button"
    else
      warn "Homebrew not found — install it from https://brew.sh and re-run (or install zsh, jq, fzf, starship yourself)"
    fi
  elif have apt-get; then
    want=(zsh git curl jq fzf bat fd-find eza zoxide btop fastfetch fontconfig xz-utils
          libnotify-bin pulseaudio-utils x11-utils zsh-autosuggestions zsh-syntax-highlighting
          python3-tomli)  # Python < 3.11 (Ubuntu 22.04) has no TOML reader; the Codex step needs one
    # update first: on a fresh system (VM, container) the package lists are empty
    sudo apt-get update -qq >/dev/null 2>&1 || warn "apt-get update reported problems (often unrelated third-party repos), continuing"
    avail=()
    for p in "${want[@]}"; do apt-cache show "$p" >/dev/null 2>&1 && avail+=("$p"); done
    info "installing: ${avail[*]}"
    sudo DEBIAN_FRONTEND=noninteractive apt-get install -y -qq "${avail[@]}" >/dev/null
    ok "apt packages installed"
    for p in "${want[@]}"; do [[ " ${avail[*]} " == *" $p "* ]] || info "not in your apt repos, skipped: $p"; done
  else
    warn "apt-get not found — install zsh, jq, fzf, bat, fd, eza, zoxide yourself"
  fi
  # Debian names some binaries differently
  have batcat && ! have bat && ln -sf "$(command -v batcat)" "$HOME/.local/bin/bat" && ok "bat → batcat"
  have fdfind && ! have fd && ln -sf "$(command -v fdfind)" "$HOME/.local/bin/fd" && ok "fd → fdfind"
  if ! have starship && [ ! -x "$HOME/.local/bin/starship" ]; then
    curl -fsSL https://starship.rs/install.sh | sh -s -- -y -b "$HOME/.local/bin" >/dev/null
    touch "$STATE/installed-starship"
    ok "starship installed to ~/.local/bin"
  else
    ok "starship already installed"
  fi
  # eza (ls with icons) isn't in older apt repos such as Ubuntu 22.04's: use the official binary
  if [ "$OS" = Linux ] && ! have eza && [ ! -x "$HOME/.local/bin/eza" ]; then
    case "$(uname -m)" in x86_64|amd64) arch=x86_64 ;; aarch64|arm64) arch=aarch64 ;; *) arch="" ;; esac
    if [ -n "$arch" ] && curl -fsSL "https://github.com/eza-community/eza/releases/latest/download/eza_${arch}-unknown-linux-gnu.tar.gz" \
         | tar -xz -C "$HOME/.local/bin" ./eza 2>/dev/null && [ -x "$HOME/.local/bin/eza" ]; then
      touch "$STATE/installed-eza"
      ok "eza installed to ~/.local/bin (ls with icons)"
    else
      rm -f "$HOME/.local/bin/eza"
      info "eza not installed — ls works, just without icons"
    fi
  fi
fi

# ── 2. Nerd Font with Georgian glyphs ───────────────────────────────
if [ "$DO_FONT" = 1 ]; then
  step "Font (DejaVu Sans Mono Nerd Font — includes Georgian + icons)"
  # (no `cmd | grep -q` under pipefail: grep quits early, cmd gets SIGPIPE, the test fails)
  if [ "$OS" = Darwin ]; then
    if grep -q DejaVuSansMNerdFont <<<"$(ls "$HOME/Library/Fonts" /Library/Fonts 2>/dev/null)"; then ok "already installed"
    elif have brew && brew install --quiet --cask font-dejavu-sans-mono-nerd-font >/dev/null 2>&1; then ok "installed (Homebrew)"
    else warn "couldn't install it — brew install --cask font-dejavu-sans-mono-nerd-font"; fi
  elif grep -q "DejaVuSansM Nerd Font Mono" <<<"$(fc-list 2>/dev/null)"; then
    ok "already installed"
  else
    fdir="$HOME/.local/share/fonts/wick"
    mkdir -p "$fdir"
    # a failed download (offline, proxy, no xz) is a warning, not the end of the install
    if curl -fsSL https://github.com/ryanoasis/nerd-fonts/releases/latest/download/DejaVuSansMono.tar.xz | tar -xJ -C "$fdir" 2>/dev/null; then
      fc-cache -f >/dev/null 2>&1 || true
      FONT_NEW=1
      ok "installed to $fdir"
    else
      warn "couldn't download the font (network? needs curl and xz-utils) — icons may show as boxes; re-run ./install.sh to retry"
    fi
  fi
fi

# ── 3. config files ─────────────────────────────────────────────────
step "Config files → ~/.config/wick"
install -m 644 "$REPO/config/wick.zsh"      "$DEST/wick.zsh"
install -m 755 "$REPO/claude/statusline.sh" "$DEST/claude/statusline.sh"
install -m 755 "$REPO/claude/notify.sh"     "$DEST/claude/notify.sh"
install -m 755 "$REPO/codex/configure.py"   "$DEST/codex/configure.py"
install -m 755 "$REPO/bin/wick"     "$DEST/bin/wick"
rm -rf "$DEST/themes"; mkdir -p "$DEST/themes"; cp "$REPO"/themes/*.theme "$DEST/themes/"
ln -sfn "$DEST/bin/wick" "$HOME/.local/bin/wick"
ok "helper command: wick (doctor · preview · notify-test · set)"
# the AI behind `ai`: the one you have (Claude Code first)
AI_DEFAULT=claude; ! have claude && have codex && AI_DEFAULT=codex
# every setting: default | comment. Existing values in config.sh are never overwritten.
settings=(
  "WICK_LANG=$LANG_OPT|en | ka — greeting & notification language"
  "WICK_GREETING=1|1 = one-line greeting in new terminals"
  "WICK_NOTIFY=1|1 = desktop notification when Claude finishes / waits"
  "WICK_SOUND=1|1 = play a sound with the notification"
  "WICK_NOTIFY_ALWAYS=0|1 = notify even while a terminal window is focused"
  "WICK_NOTIFY_IDLE=0|1 = also notify on 'Claude is waiting for your input'"
  "WICK_SL_K8S=1|1 = Kubernetes context in the Claude status line"
  "WICK_SL_COST=1|1 = ≈API cost estimate in the Claude status line"
  "WICK_K8S_PROMPT=typing|☸ in the prompt: typing = while you type kubectl/helm/k9s … · always"
  "WICK_PROD_GUARD=1|1 = confirm mutating kubectl/helm on a prod context"
  "WICK_DIRHIST=1|1 = remember commands per directory (here, Alt+R)"
  "WICK_AI=$AI_DEFAULT|AI behind \`ai\` and Alt+E: claude (Claude Code) | codex"
  "WICK_AI_MODEL=|model for \`ai\`; empty = haiku for claude, your default for codex"
  "WICK_THEME=catppuccin-mocha|color theme — change with: wick theme"
  "WICK_AUTO_UPDATE=0|1 = install updates by itself (else: a notification with an Update button)"
  "WICK_UPDATE_CHECK=1|1 = check for wick updates once a day (in the background)"
)
if [ -f "$DEST/config.sh" ]; then
  sedi "s/^WICK_LANG=[a-z]*/WICK_LANG=$LANG_OPT/" "$DEST/config.sh"
  added=0
  for kv in "${settings[@]}"; do
    grep -q "^${kv%%=*}=" "$DEST/config.sh" && continue
    printf '%-22s # %s\n' "${kv%%|*}" "${kv#*|}" >> "$DEST/config.sh"; added=$((added + 1))
  done
  msg="kept your config.sh (language → $LANG_OPT"
  [ "$added" -gt 0 ] && msg+=", $added new setting(s) added"
  ok "$msg)"
else
  { echo "# wick settings (shell syntax; read by zsh and the Claude hooks)"
    echo "# change from the shell with:  wick set <key> <value>"
    for kv in "${settings[@]}"; do printf '%-22s # %s\n' "${kv%%|*}" "${kv#*|}"; done
  } > "$DEST/config.sh"
  ok "wrote config.sh"
fi

# starship prompt — never clobber edits the user made to our starship.toml
sst="$HOME/.config/starship.toml"
if [ -f "$sst" ] && ! grep -q "^# wick — " "$sst"; then
  [ -f "$STATE/starship.toml.bak" ] || cp "$sst" "$STATE/starship.toml.bak"
  info "backed up your old starship.toml"
fi
if [ -f "$sst" ] && grep -q "^# wick — " "$sst" && [ -f "$STATE/starship.installed.toml" ] \
   && ! cmp -s "$sst" "$STATE/starship.installed.toml" && ! cmp -s "$sst" "$REPO/config/starship.toml"; then
  cp "$REPO/config/starship.toml" "$DEST/starship.toml.new"
  warn "you edited ~/.config/starship.toml — kept it; the new default is in $DEST/starship.toml.new"
else
  mkdir -p "$(dirname "$sst")"; install -m 644 "$REPO/config/starship.toml" "$sst"
  cp "$REPO/config/starship.toml" "$STATE/starship.installed.toml"
  ok "starship prompt"
fi

# ~/.zshrc hook
touch "$HOME/.zshrc"
if grep -q "$MARK\$" "$HOME/.zshrc"; then
  ok "~/.zshrc already loads wick"
else
  cp "$HOME/.zshrc" "$STATE/zshrc.bak"
  if [ -n "$(tail -c1 "$HOME/.zshrc")" ]; then echo >> "$HOME/.zshrc"; touch "$STATE/zshrc-added-newline"; fi
  printf '[ -f "$HOME/.config/wick/wick.zsh" ] && source "$HOME/.config/wick/wick.zsh"  %s\n' "$MARK" >> "$HOME/.zshrc"
  ok "added one line to ~/.zshrc"
fi
# git: cache untracked-file scans — makes git status (and the prompt) much faster in big repos
if command -v git >/dev/null && [ -z "$(git config --global --get core.untrackedCache 2>/dev/null)" ]; then
  git config --global core.untrackedCache true && touch "$STATE/git-untrackedcache" && ok "git: core.untrackedCache = true (faster prompt in big repos)"
fi
if [ "$(basename "${SHELL:-}")" != zsh ]; then
  warn "your login shell is ${SHELL:-unknown}; switch with:  chsh -s \$(command -v zsh)"
fi

# ── 4. GNOME Terminal profile ───────────────────────────────────────
if [ "$DO_GNOME" = 1 ] && [ "$OS" = Darwin ]; then
  : # Terminal.app gets its profile after the theme is chosen (the end of this script)
elif [ "$DO_GNOME" = 1 ]; then
  step "GNOME Terminal (Catppuccin Mocha profile)"
  if have gsettings && have dconf && grep -qx org.gnome.Terminal.ProfilesList <<<"$(gsettings list-schemas 2>/dev/null)"; then
    base=/org/gnome/terminal/legacy/profiles:
    verb=updated
    if [ -f "$STATE/gnome-profile-id" ]; then
      id=$(cat "$STATE/gnome-profile-id")
    else
      id=$(cat /proc/sys/kernel/random/uuid); verb=created
      echo "$id" > "$STATE/gnome-profile-id"
      gsettings get org.gnome.Terminal.ProfilesList default | tr -d "'" > "$STATE/gnome-prev-default"
    fi
    k="$base/:$id/"
    dconf write "${k}visible-name" "'✨ wick'"
    dconf write "${k}use-theme-colors" false
    dconf write "${k}background-color" "'#1E1E2E'"
    dconf write "${k}foreground-color" "'#CDD6F4'"
    dconf write "${k}bold-color-same-as-fg" true
    dconf write "${k}cursor-colors-set" true
    dconf write "${k}cursor-background-color" "'#F5E0DC'"
    dconf write "${k}cursor-foreground-color" "'#1E1E2E'"
    dconf write "${k}highlight-colors-set" true
    dconf write "${k}highlight-background-color" "'#585B70'"
    dconf write "${k}highlight-foreground-color" "'#CDD6F4'"
    dconf write "${k}palette" "['#45475A','#F38BA8','#A6E3A1','#F9E2AF','#89B4FA','#F5C2E7','#94E2D5','#BAC2DE','#585B70','#F38BA8','#A6E3A1','#F9E2AF','#89B4FA','#F5C2E7','#94E2D5','#A6ADC8']"
    dconf write "${k}use-system-font" false
    # a list, not one name: a terminal that can't see the Nerd Font yet (it was started before
    # the font was installed) then uses the plain DejaVu Sans Mono — the same letters, no icons.
    # With one name it would fall back to a proportional font, which looks broken in a terminal.
    # "Nerd Font", not "Nerd Font Mono": the same letters, but icons keep their full size
    # (the Mono variant squeezes every icon into one cell, too small to read at this size).
    dconf write "${k}font" "'DejaVuSansM Nerd Font,DejaVu Sans Mono,monospace 11'"
    dconf write "${k}cell-height-scale" 1.1
    dconf write "${k}use-transparent-background" true
    dconf write "${k}background-transparency-percent" 8
    dconf write "${k}cursor-shape" "'ibeam'"
    dconf write "${k}cursor-blink-mode" "'on'"
    dconf write "${k}audible-bell" false
    list=$(gsettings get org.gnome.Terminal.ProfilesList list)
    if [[ "$list" != *"$id"* ]]; then
      if [[ "$list" == "@as []" || "$list" == "[]" ]]; then list="['$id']"; else list="${list%]}, '$id']"; fi
      gsettings set org.gnome.Terminal.ProfilesList list "$list"
    fi
    gsettings set org.gnome.Terminal.ProfilesList default "$id"
    ok "profile '✨ wick' $verb and set as default (your old profile is untouched)"
  else
    info "GNOME Terminal not found — skipped. Use any terminal with the 'DejaVuSansM Nerd Font Mono' font."
  fi

  # inner padding so text doesn't touch the window edge (GTK3 terminals)
  css="$HOME/.config/gtk-3.0/gtk.css"
  mkdir -p "$(dirname "$css")"; touch "$css"
  if ! grep -q "wick:start" "$css"; then
    printf '/* wick:start */\nvte-terminal { padding: 10px 14px; }\n/* wick:end */\n' >> "$css"
    ok "window padding (applies after all terminal windows are closed and reopened)"
  fi
fi

# ── 5. Claude Code: status line + notification hooks ────────────────
if [ "$DO_CLAUDE" = 1 ]; then
  step "Claude Code (status line, notifications)"
  if ! have jq; then
    warn "jq is required for this step — skipped"
  else
    dirs=("$HOME/.claude")
    [ -n "${CLAUDE_CONFIG_DIR:-}" ] && dirs+=("$CLAUDE_CONFIG_DIR")
    for d in "$HOME"/.claude-*/; do [ -f "$d/settings.json" ] && dirs+=("${d%/}"); done
    SL="$DEST/claude/statusline.sh" NT="$DEST/claude/notify.sh"
    while IFS= read -r d; do
      [ -d "$d" ] || continue
      f="$d/settings.json"; [ -s "$f" ] || echo '{}' > "$f"
      if ! jq empty "$f" 2>/dev/null; then
        warn "$f is not valid JSON — left untouched (fix it and re-run)"; continue
      fi
      tag=$(basename "$d")
      [ -f "$STATE/$tag.settings.json.bak" ] || cp "$f" "$STATE/$tag.settings.json.bak"
      # remember a pre-existing (non wick) status line so uninstall can restore it
      prev=$(jq -c '.statusLine // empty' "$f")
      if [ -n "$prev" ] && [[ "$prev" != *wick* ]]; then echo "$prev" > "$STATE/$tag.statusLine.json"; fi
      tmp=$(mktemp)
      jq --arg sl "$SL" --arg nt "$NT" '
        def strip: map(select((.hooks // []) | all((.command // "") | contains("/.config/wick/") | not)));
        def ours: [{"hooks":[{"type":"command","command":$nt,"timeout":10}]}];
        .statusLine = {"type":"command","command":$sl,"padding":1}
        | .hooks = (.hooks // {})
        | .hooks.Stop         = ((.hooks.Stop // [])         | strip) + ours
        | .hooks.Notification = ((.hooks.Notification // []) | strip) + ours
      ' "$f" > "$tmp" && write_over "$tmp" "$f"
      ok "$d/settings.json"
    done < <(printf '%s\n' "${dirs[@]}" | awk '!seen[$0]++')
    info "restart Claude Code to see the status line"
  fi
fi

# ── 6. Codex: theme, status line, tab title, notifications ──────────
CODEX_DIR="${CODEX_HOME:-$HOME/.codex}"
if [ "$DO_CODEX" = 1 ] && { [ -d "$CODEX_DIR" ] || have codex; }; then
  step "Codex (theme, status line, tab title, notifications)"
  if ! have python3; then
    warn "python3 is required to edit Codex's config.toml — skipped"
  else
    mkdir -p "$CODEX_DIR"
    cf="$CODEX_DIR/config.toml"
    # remember every config we touch (CODEX_HOME may differ at uninstall time): "<created>\t<path>"
    if ! grep -qxF "$cf" <(cut -f2- "$STATE/codex-configs" 2>/dev/null); then
      if [ -f "$cf" ]; then
        printf '0\t%s\n' "$cf" >> "$STATE/codex-configs"
        cp "$cf" "$STATE/codex.config.toml.$(date +%Y%m%d%H%M%S).bak"
      else
        printf '1\t%s\n' "$cf" >> "$STATE/codex-configs"
      fi
    fi
    rc=0; notes=$(python3 "$DEST/codex/configure.py" install "$cf" "$DEST/claude/notify.sh" 2>&1) || rc=$?
    case $rc in
      0) ok "$cf"; [ -n "$notes" ] && while IFS= read -r n; do info "$n"; done <<<"$notes" ;;
      2) warn "$cf is not valid TOML — left untouched (fix it and re-run)" ;;
      3) if [ "$OS" = Darwin ]; then warn "Codex step needs Python ≥ 3.11 (brew install python) — skipped"
         else warn "Codex step needs Python ≥ 3.11 (or: sudo apt install python3-tomli) — skipped"; fi ;;
      *) warn "could not update $cf: $notes" ;;
    esac
    info "restart Codex to see it"
  fi
fi

# color theme: --theme, else the one you picked before, else Catppuccin Mocha
theme=${THEME_OPT:-$(sed -n 's/^WICK_THEME=\([a-z0-9-]*\).*/\1/p' "$DEST/config.sh" 2>/dev/null | head -n1)}
[ -f "$DEST/themes/${theme:-x}.theme" ] || theme=catppuccin-mocha
"$DEST/bin/wick" theme "$theme" >/dev/null && ok "theme: $theme  (change any time: wick theme)"

# ── macOS terminals ─────────────────────────────────────────────────
if [ "$DO_GNOME" = 1 ] && [ "$OS" = Darwin ]; then
  step "Terminal colors"
  if [ -d /System/Applications/Utilities/Terminal.app ] || [ -d /Applications/Utilities/Terminal.app ]; then
    if out=$("$DEST/bin/wick" terminal 2>&1); then
      ok "Terminal.app: profile '✨ wick' (theme, Nerd Font, Option as Meta) set as default — your old profile is untouched"
    else
      warn "Terminal.app profile not set up: ${out##*$'\n'}  (retry: wick terminal)"
    fi
  fi
  [ -d /Applications/iTerm.app ] && info "iTerm2: a '✨ wick' profile follows your theme — make it the default in Settings → Profiles"
  info "Ghostty and kitty follow the theme automatically"
fi

# remember where we were installed from, for `wick update` and the daily update check
printf '%s\n' "$REPO" > "$STATE/repo"
git -C "$REPO" rev-parse HEAD > "$STATE/version" 2>/dev/null || rm -f "$STATE/version"
rm -f "$STATE/update-available"; touch "$STATE/last-check"     # just installed: next check tomorrow

if [ "$FONT_NEW" = 1 ]; then
  # terminals that are already running don't know a font installed after they started,
  # and a new window or tab belongs to the same running terminal
  printf '\n%s%s  ✨ Done!%s The font is new, so %sclose ALL terminal windows%s, then open one.\n' "$G" "$Bo" "$R" "$Bl" "$R"
  printf '  %sA new tab or window is not enough. Icons still boxes after that? Log out and back in.%s\n' "$Y" "$R"
else
  printf '\n%s%s  ✨ Done!%s Open a %snew terminal window%s (or run: exec zsh).\n' "$G" "$Bo" "$R" "$Bl" "$R"
fi
printf '  %sCheck it: wick doctor · Settings: wick set … · Undo: ./uninstall.sh%s\n\n' "$D" "$R"
