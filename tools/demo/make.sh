#!/usr/bin/env bash
# Re-render every README screenshot/GIF in Docker (made-up data only):  tools/demo/make.sh
set -euo pipefail
cd "$(dirname "$0")/../.."
out=$PWD/screenshots; work=$(mktemp -d); trap 'rm -rf "$work"' EXIT
chmod 777 "$work"
docker build -q -t wick-demo -f tools/demo/Dockerfile . >/dev/null

# VHS theme JSON from a wick theme file
vhs_theme() {
  local f=themes/$1.theme
  awk -F= -v id="$1" '
    $1=="bg"{bg=$2} $1=="fg"{fg=$2} $1=="cursor"{cu=$2} $1=="sel"{se=$2} $1=="ansi"{n=split($2,a,",")}
    END{ split("black red green yellow blue magenta cyan white brightBlack brightRed brightGreen brightYellow brightBlue brightMagenta brightCyan brightWhite", k, " ")
         printf "{\"name\":\"%s\",\"background\":\"%s\",\"foreground\":\"%s\",\"cursor\":\"%s\",\"selection\":\"%s\"", id, bg, fg, cu, se
         for (i = 1; i <= 16; i++) printf ",\"%s\":\"%s\"", k[i], a[i]
         printf "}" }' "$f"
}

run() { docker run --rm --hostname devbox -v "$work":/out -v "$work":/tapes wick-demo "/tapes/$1"; }

# 1. the main demo
sed "s|^Set Theme .*|Set Theme $(vhs_theme catppuccin-mocha)|" tools/demo/hero.tape > "$work/hero.tape"
# 2. the theme picker
sed "s|^Set Theme .*|Set Theme $(vhs_theme catppuccin-mocha)|" tools/demo/picker.tape > "$work/picker.tape"
# 3. Claude Code status line
sed "s|^Set Theme .*|Set Theme $(vhs_theme catppuccin-mocha)|" tools/demo/statusline.tape > "$work/statusline.tape"
# 4. one still per theme, in that theme's terminal colors
for t in catppuccin-mocha tokyo-night dracula nord gruvbox-dark rose-pine catppuccin-latte kanagawa one-dark; do
  sed "s|^Set Theme .*|Set Theme $(vhs_theme "$t")|; s|@THEME@|$t|g" tools/demo/theme.tape > "$work/theme-$t.tape"
done
for t in "$work"/*.tape; do echo "▸ $(basename "$t")"; run "$(basename "$t")" >/dev/null 2>&1 || echo "  failed: $t"; done
rm -f "$work"/_scratch*; cp "$work"/*.gif "$work"/*.png "$out"/
ls -la "$out"
