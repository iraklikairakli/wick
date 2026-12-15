#!/usr/bin/env python3
"""Render 24-bit ANSI terminal output (stdin) as an SVG "window" (stdout).

  ansi2svg.py [--title T] [--bg #RRGGBB] [--fg #RRGGBB] [--cols N] < output.ansi > out.svg

Used to make the README screenshots from wick's own output, so they never
contain anything from a real machine. Handles SGR 0/1/22/39/49, 38;2 and
48;2 colors, and ESC[K (fill the rest of the line with the background).
"""
import argparse
import html
import re
import sys
import unicodedata

CW, LH, FS, PAD, BAR = 8.6, 20, 14, 18, 34   # char width, line height, font size, padding, title bar
SGR = re.compile(r"\x1b\[([0-9;]*)([A-Za-z])")


def width(ch):
    if 0xE000 <= ord(ch) <= 0xF8FF or ord(ch) >= 0xF0000:   # Nerd Font icons
        return 1
    return 2 if unicodedata.east_asian_width(ch) in "WF" else 1


def clean(ch):
    # Nerd Font glyphs don't exist in the viewer's fonts — use a plain stand-in
    return "●" if (0xE000 <= ord(ch) <= 0xF8FF or ord(ch) >= 0xF0000) else ch


def parse(text, fg0, bg0):
    rows = []
    for raw in text.rstrip("\n").split("\n"):
        fg, bg, bold = fg0, None, False
        cells, fill, col, pos = [], None, 0, 0
        for m in list(SGR.finditer(raw)) + [None]:
            chunk = raw[pos:m.start()] if m else raw[pos:]
            for ch in chunk.replace("\r", ""):
                if ch == "\ufe0f":
                    continue
                cells.append((col, clean(ch), fg, bg, bold))
                col += width(ch)
            if not m:
                break
            pos = m.end()
            if m.group(2) == "K":
                fill = bg
                continue
            if m.group(2) != "m":
                continue
            p = [int(x) if x else 0 for x in m.group(1).split(";")] or [0]
            i = 0
            while i < len(p):
                c = p[i]
                if c == 0:
                    fg, bg, bold = fg0, None, False
                elif c == 1:
                    bold = True
                elif c == 22:
                    bold = False
                elif c == 39:
                    fg = fg0
                elif c == 49:
                    bg = None
                elif c in (38, 48) and i + 4 < len(p) and p[i + 1] == 2:
                    rgb = "#%02x%02x%02x" % tuple(p[i + 2:i + 5])
                    if c == 38:
                        fg = rgb
                    else:
                        bg = rgb
                    i += 4
                i += 1
        rows.append((cells, fill, col))
    return rows


def render(rows, title, bg0, cols):
    cols = max(cols, max((r[2] for r in rows), default=0) + 1)
    w = int(PAD * 2 + cols * CW)
    h = int(BAR + PAD * 2 + len(rows) * LH)
    out = [f'<svg xmlns="http://www.w3.org/2000/svg" width="{w}" height="{h}" viewBox="0 0 {w} {h}">',
           f'<rect width="{w}" height="{h}" rx="10" fill="{bg0}"/>',
           f'<rect width="{w}" height="{BAR}" rx="10" fill="#000" fill-opacity=".18"/>',
           f'<rect y="{BAR - 10}" width="{w}" height="10" fill="{bg0}"/>']
    for i, c in enumerate(("#f38ba8", "#f9e2af", "#a6e3a1")):
        out.append(f'<circle cx="{18 + i * 20}" cy="{BAR / 2}" r="6" fill="{c}"/>')
    out.append(f'<text x="{w / 2}" y="{BAR / 2 + 5}" text-anchor="middle" font-family="sans-serif" '
               f'font-size="13" fill="#9399b2">{html.escape(title)}</text>')
    out.append(f'<g font-family="\'JetBrains Mono\',\'DejaVu Sans Mono\',Menlo,Consolas,monospace" font-size="{FS}" xml:space="preserve">')
    for y, (cells, fill, end) in enumerate(rows):
        top = BAR + PAD + y * LH
        base = top + LH - 6
        if fill:
            out.append(f'<rect x="{PAD + end * CW:.1f}" y="{top}" width="{(cols - end) * CW:.1f}" height="{LH}" fill="{fill}"/>')
        for col, ch, fg, bg, bold in cells:
            if bg:
                out.append(f'<rect x="{PAD + col * CW:.1f}" y="{top}" width="{CW * width(ch) + .6:.1f}" height="{LH}" fill="{bg}"/>')
        for col, ch, fg, bg, bold in cells:
            if ch != " ":
                b = ' font-weight="bold"' if bold else ""
                out.append(f'<text x="{PAD + col * CW:.1f}" y="{base}" fill="{fg}"{b}>{html.escape(ch)}</text>')
    out.append("</g></svg>")
    return "\n".join(out) + "\n"


def main():
    a = argparse.ArgumentParser()
    a.add_argument("--title", default="wick")
    a.add_argument("--bg", default="#1e1e2e")
    a.add_argument("--fg", default="#cdd6f4")
    a.add_argument("--cols", type=int, default=0)
    o = a.parse_args()
    sys.stdout.write(render(parse(sys.stdin.read(), o.fg, o.bg), o.title, o.bg, o.cols))


if __name__ == "__main__":
    main()
