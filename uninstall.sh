#!/usr/bin/env bash
# ✨ wick uninstaller — reverts everything install.sh changed.
# Installed apt packages are kept (other things may use them).
# Usage: ./uninstall.sh [--keep-font]
set -uo pipefail

DEST="$HOME/.config/wick"
STATE="$DEST/state"
KEEP_FONT=0
for a in "$@"; do
  case "$a" in
    --keep-font) KEEP_FONT=1 ;;
    -h|--help) sed -n '2,4p' "$0" | sed 's/^# \{0,1\}//'; exit 0 ;;
    *) echo "Unknown option: $a" >&2; exit 1 ;;
  esac
done

P=$'\033[38;2;203;166;247m' G=$'\033[38;2;166;227;161m' Y=$'\033[38;2;249;226;175m'
D=$'\033[38;2;108;112;134m' Bo=$'\033[1m' R=$'\033[0m'
step() { printf '\n%s%s▸ %s%s\n' "$P" "$Bo" "$*" "$R"; }
ok()   { printf '  %s✓%s %s\n' "$G" "$R" "$*"; }
warn() { printf '  %s!%s %s\n' "$Y" "$R" "$*"; }
have() { command -v "$1" >/dev/null 2>&1; }
sedi() { local t; t=$(mktemp); sed "$1" "$2" > "$t" && cat "$t" > "$2"; rm -f "$t"; }

printf '%s%s\n  ✨ wick — uninstall%s\n' "$P" "$Bo" "$R"
[ -d "$DEST" ] || { warn "wick is not installed (no $DEST)"; exit 0; }

# ── zsh ─────────────────────────────────────────────────────────────
step "Shell"
if [ -f "$HOME/.zshrc" ] && grep -q "# wick$" "$HOME/.zshrc"; then
  cp "$HOME/.zshrc" "$HOME/.zshrc.before-wick-uninstall"
  sedi '/# wick$/d' "$HOME/.zshrc"
  # we added a newline to a file that had none — take it back off
  if [ -f "$STATE/zshrc-added-newline" ] && [ -s "$HOME/.zshrc" ] && [ -z "$(tail -c1 "$HOME/.zshrc")" ]; then
    perl -e 'truncate $ARGV[0], (-s $ARGV[0]) - 1' "$HOME/.zshrc"
  fi
  ok "removed the wick line from ~/.zshrc"
fi
if [ -f "$STATE/starship.toml.bak" ]; then
  cp "$STATE/starship.toml.bak" "$HOME/.config/starship.toml"; ok "restored your previous starship.toml"
elif grep -q "^# wick — " "$HOME/.config/starship.toml" 2>/dev/null; then
  rm -f "$HOME/.config/starship.toml"; ok "removed starship.toml"
fi
if [ -f "$STATE/git-untrackedcache" ] && [ "$(git config --global --get core.untrackedCache 2>/dev/null)" = true ]; then
  git config --global --unset core.untrackedCache && ok "git: removed core.untrackedCache"
fi
if [ -f "$STATE/installed-starship" ] && [ -x "$HOME/.local/bin/starship" ]; then
  rm -f "$HOME/.local/bin/starship"; ok "removed starship binary"
fi
if [ -f "$STATE/installed-eza" ] && [ -x "$HOME/.local/bin/eza" ]; then
  rm -f "$HOME/.local/bin/eza"; ok "removed eza binary"
fi

# ── GNOME Terminal ──────────────────────────────────────────────────
step "GNOME Terminal"
if [ -f "$STATE/gnome-profile-id" ] && have gsettings && have dconf; then
  id=$(cat "$STATE/gnome-profile-id")
  prev=$(cat "$STATE/gnome-prev-default" 2>/dev/null || true)
  list=$(gsettings get org.gnome.Terminal.ProfilesList list)
  newlist=$(sed -e "s/, '$id'//; s/'$id', //; s/'$id'//" <<<"$list")
  [ "$newlist" = "[]" ] && newlist="@as []"
  # previous default if it still exists, otherwise the first remaining profile
  [ -n "$prev" ] && [[ "$newlist" == *"'$prev'"* ]] || prev=$(grep -oE "[0-9a-f-]{36}" <<<"$newlist" | head -n1)
  [ -n "$prev" ] && gsettings set org.gnome.Terminal.ProfilesList default "$prev"
  gsettings set org.gnome.Terminal.ProfilesList list "$newlist"
  dconf reset -f "/org/gnome/terminal/legacy/profiles:/:$id/"
  ok "removed '✨ wick' profile, restored your previous default"
fi
css="$HOME/.config/gtk-3.0/gtk.css"
if [ -f "$css" ] && grep -q "wick:start" "$css"; then
  sedi '/wick:start/,/wick:end/d' "$css"
  [ -s "$css" ] || rm -f "$css"
  ok "removed window padding"
fi

# ── Terminal.app · iTerm2 · Ghostty · kitty ─────────────────────────
if [ -f "$STATE/terminal-app" ] && [ -x "$DEST/bin/wick" ]; then
  "$DEST/bin/wick" _terminal-remove || warn "Terminal.app: remove the '✨ wick' profile in Settings → Profiles"
fi
it="$HOME/Library/Application Support/iTerm2/DynamicProfiles/wick.json"
[ -f "$it" ] && rm -f "$it" && ok "removed the iTerm2 '✨ wick' profile"
gt="${XDG_CONFIG_HOME:-$HOME/.config}/ghostty/themes/wick" kt="${XDG_CONFIG_HOME:-$HOME/.config}/kitty/wick-theme.conf"
[ -f "$gt" ] && rm -f "$gt" && rmdir "$(dirname "$gt")" 2>/dev/null; [ -f "$kt" ] && rm -f "$kt"
if [ -f "$STATE/term-configs" ]; then
  while IFS= read -r f; do   # drop our comment line and the one setting after it
    [ -f "$f" ] && grep -q '^# wick: ' "$f" || continue
    sedi '/^# wick: /{N;d;}' "$f"
    # we added a newline to a file that had none — take it back off
    if grep -qxF "$f" "$STATE/term-configs-nonl" 2>/dev/null && [ -s "$f" ] && [ -z "$(tail -c1 "$f")" ]; then
      perl -e 'truncate $ARGV[0], (-s $ARGV[0]) - 1' "$f"
    fi
    [ -s "$f" ] || rm -f "$f"
    ok "${f/#$HOME/~}: wick colors removed"
  done < <(awk '!seen[$0]++' "$STATE/term-configs")
fi

# ── Claude Code ─────────────────────────────────────────────────────
step "Claude Code"
if have jq; then
  for f in "$HOME/.claude/settings.json" "${CLAUDE_CONFIG_DIR:+$CLAUDE_CONFIG_DIR/settings.json}" "$HOME"/.claude-*/settings.json; do
    if [ -z "$f" ] || [ ! -f "$f" ] || ! grep -q "wick" "$f"; then continue; fi
    jq empty "$f" 2>/dev/null || { warn "$f is not valid JSON — remove wick entries by hand"; continue; }
    tag=$(basename "$(dirname "$f")")
    prev="null"; [ -f "$STATE/$tag.statusLine.json" ] && prev=$(cat "$STATE/$tag.statusLine.json")
    tmp=$(mktemp)
    jq --argjson prev "$prev" '
      def strip: map(select((.hooks // []) | all((.command // "") | contains("/.config/wick/") | not)));
      (if (.statusLine.command // "" | contains("/.config/wick/"))
         then (if $prev == null then del(.statusLine) else .statusLine = $prev end) else . end)
      | if .hooks then
          .hooks.Stop |= (if . then strip else . end)
          | .hooks.Notification |= (if . then strip else . end)
          | .hooks |= with_entries(select(.value != null and .value != []))
          | if .hooks == {} then del(.hooks) else . end
        else . end
    ' "$f" > "$tmp" && cat "$tmp" > "$f" && ok "$f"   # cat keeps symlinks intact
    rm -f "$tmp"
  done
else
  warn "jq not found — remove statusLine/hooks mentioning wick from ~/.claude/settings.json by hand"
fi

# ── Codex ───────────────────────────────────────────────────────────
# every config.toml install touched (recorded) + the current one
KEEP_DEST=0
codex_cfgs=$( { cut -f2- "$STATE/codex-configs" 2>/dev/null; echo "${CODEX_HOME:-$HOME/.codex}/config.toml"; } | awk '!seen[$0]++')
while IFS= read -r cf; do
  [ -n "$cf" ] && [ -f "$cf" ] && grep -q "# wick" "$cf" || continue
  step "Codex"
  if have python3 && [ -f "$DEST/codex/configure.py" ] && python3 "$DEST/codex/configure.py" uninstall "$cf"; then
    ok "$cf"
    if grep -qxF "1	$cf" "$STATE/codex-configs" 2>/dev/null && [ ! -s "$cf" ]; then rm -f "$cf"; fi
  else
    # never guess with sed: a [tui] header we added may now hold the user's own keys
    warn "could not clean $cf — remove the lines ending in '# wick' by hand"
    KEEP_DEST=1
  fi
done <<<"$codex_cfgs"

# ── font & files ────────────────────────────────────────────────────
step "Files"
if [ "$KEEP_FONT" = 0 ] && [ -d "$HOME/.local/share/fonts/wick" ]; then
  rm -rf "$HOME/.local/share/fonts/wick"; fc-cache -f >/dev/null 2>&1; ok "removed font"
fi
[ -L "$HOME/.local/bin/wick" ] && rm -f "$HOME/.local/bin/wick" && ok "removed wick command"
CACHE="${XDG_CACHE_HOME:-$HOME/.cache}/wick"
[ -d "$CACHE" ] && rm -f "$CACHE"/init-*.zsh && rmdir "$CACHE" 2>/dev/null
# your own aliases are not ours to delete
if grep -q '^alias ' "$DEST/aliases.zsh" 2>/dev/null; then
  cp "$DEST/aliases.zsh" "$HOME/.wick-aliases.zsh" && ok "kept your aliases in ~/.wick-aliases.zsh (source it from ~/.zshrc, or delete it)"
fi
if [ "$KEEP_DEST" = 1 ]; then
  # Codex still points at our notify.sh — keep the scripts (and the backups in state/)
  rm -f "$DEST/wick.zsh" "$DEST/config.sh"
  warn "kept ~/.config/wick (Codex still uses it; backups are in its state/ folder)"
else
  rm -rf "$DEST"
  ok "removed ~/.config/wick"
fi

printf '\n%s%s  Done.%s Open a new terminal window and restart Claude Code.\n' "$G" "$Bo" "$R"
printf '  %sPackages (fzf, bat, eza, …) were left installed.%s\n\n' "$D" "$R"
