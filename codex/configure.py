#!/usr/bin/env python3
"""wick — add / remove our settings in Codex's config.toml.

  configure.py install   <config.toml> <notify-script>
  configure.py uninstall <config.toml>
  configure.py check     <config.toml>

Edits are line-based so the user's formatting, comments and line endings
survive; every line we add ends with "# wick" so uninstall removes
exactly those lines. Settings the user already has are never overwritten.

Safety net: every candidate edit is parsed back and only written if it means
exactly "the user's config + our keys" — so an edit can never land inside a
multi-line string, redefine a table, or change anything else.

Exit codes: 0 ok · 1 refused / error · 2 not valid TOML (untouched) ·
            3 no TOML parser (Python < 3.11 without the tomli package)
"""
import copy
import os
import re
import sys

try:
    import tomllib
except ImportError:
    try:
        import tomli as tomllib
    except ImportError:
        tomllib = None

MARK = "# wick"
NOEOL = "[no-eol]"   # in our separator comment: we had to add a final newline
NOTE = "# ✨ Codex look & feel from wick (./uninstall.sh removes it)"
STATUS = ["model-with-reasoning", "fast-mode", "current-dir", "git-branch",
          "context-used", "five-hour-limit", "weekly-limit"]
TITLE = ["run-state", "project-name"]
TUI_KEYS = [  # (key, python value) — rendered with toml()
    ("theme", "catppuccin-mocha"),
    ("status_line", STATUS),
    ("status_line_use_colors", True),
    ("terminal_title", TITLE),
]
HEADER = re.compile(r'^\s*\[\[?\s*([^\[\]]+?)\s*\]\]?\s*(#.*)?$')


class Invalid(Exception):
    pass


def toml(v):
    if isinstance(v, bool):
        return "true" if v else "false"
    if isinstance(v, str):
        return '"' + v.replace("\\", "\\\\").replace('"', '\\"') + '"'
    if isinstance(v, list):
        return "[" + ", ".join(toml(x) for x in v) + "]"
    raise TypeError(v)


def parse(text):
    try:
        return tomllib.loads(text)
    except tomllib.TOMLDecodeError as e:
        raise Invalid(str(e))


def read(path):
    if not os.path.exists(path):
        return ""
    try:
        with open(path, encoding="utf-8", newline="") as f:   # newline="": keep CRLF as is
            return f.read()
    except UnicodeDecodeError as e:
        raise Invalid(f"not UTF-8: {e}")


def write(path, text):
    mode = "r+" if os.path.exists(path) else "w"
    with open(path, mode, encoding="utf-8", newline="") as f:  # in place: keeps symlinks
        f.seek(0)
        f.write(text)
        f.truncate()


def body(line):
    return line.rstrip("\r\n")


def scan(lines):
    """Per line: ("header", table) | ("code", table) | ("inner", table).

    "inner" = the line starts inside a multi-line string / array / inline table,
    so it is data, never a header or a key."""
    info, table, mode, depth = [], None, None, 0
    for line in lines:
        inside = mode is not None or depth > 0
        if not inside and HEADER.match(body(line)):
            table = HEADER.match(body(line)).group(1).strip()
            info.append(("header", table))
            continue
        info.append(("inner" if inside else "code", table))
        i, n = 0, len(line)
        while i < n:
            if mode == '"""':
                if line[i] == "\\":
                    i += 2
                elif line.startswith('"""', i):
                    mode, i = None, i + 3
                else:
                    i += 1
                continue
            if mode == "'''":
                if line.startswith("'''", i):
                    mode, i = None, i + 3
                else:
                    i += 1
                continue
            c = line[i]
            if c == "#":
                break
            if line.startswith('"""', i) or line.startswith("'''", i):
                mode, i = line[i:i + 3], i + 3
            elif c == '"':
                i += 1
                while i < n and line[i] not in '"\r\n':
                    i += 2 if line[i] == "\\" else 1
                i += 1
            elif c == "'":
                j = line.find("'", i + 1)
                i = n if j < 0 else j + 1
            else:
                if c in "[{":
                    depth += 1
                elif c in "]}":
                    depth = max(0, depth - 1)
                i += 1
    return info


def is_ours(line, kind):
    return kind != "inner" and body(line).endswith(MARK)


def strip_ours(lines):
    """Drop our lines. A [tui] header we added stays (unmarked) if the user put keys under it."""
    info = scan(lines)
    out, noeol = [], False
    for i, line in enumerate(lines):
        kind = info[i][0]
        if not is_ours(line, kind):
            out.append(line)
            continue
        noeol = noeol or NOEOL in line
        if kind == "header":
            for j in range(i + 1, len(lines)):
                if info[j][0] == "header":
                    break
                b = body(lines[j]).strip()
                if b and not b.startswith("#") and not is_ours(lines[j], info[j][0]):
                    eol = line[len(body(line)):]
                    out.append(body(line)[: -len(MARK)].rstrip() + eol)
                    break
    return out, noeol


def drop_final_eol(text):
    return text[:-2] if text.endswith("\r\n") else text[:-1] if text.endswith("\n") else text


def install(path, notify):
    text = read(path)
    parse(text)                                     # invalid → exit 2, untouched
    lines, noeol = strip_ours(text.splitlines(keepends=True))
    base_text = "".join(lines)
    if noeol:
        base_text = drop_final_eol(base_text)
        lines = base_text.splitlines(keepends=True)
    base = parse(base_text)
    eol = "\r\n" if "\r\n" in text else "\n"
    notes = []

    pre = []                                          # lines for the very top
    want = copy.deepcopy(base)
    if "notify" in base:
        notes.append("kept your own `notify` program (Codex allows only one)")
    else:
        pre.append(f"notify = {toml([notify])}  {MARK}{eol}")
        want["notify"] = [notify]

    tui = base.get("tui", {})
    if not isinstance(tui, dict):
        tui = {}
    kept = [k for k, _ in TUI_KEYS if k in tui]
    if kept:
        notes.append("kept your own [tui] " + ", ".join(kept))
    add = [(k, v) for k, v in TUI_KEYS if k not in tui]
    want_tui = copy.deepcopy(want)
    if add:
        want_tui.setdefault("tui", {})
        for k, v in add:
            want_tui["tui"][k] = v
    keylines = [f"{k} = {toml(v)}  {MARK}{eol}" for k, v in add]

    def candidates():
        info = scan(lines)
        hdr = next((i for i, (kind, t) in enumerate(info) if kind == "header" and t == "tui"), None)
        if hdr is not None:                           # 1. under the user's [tui]
            yield pre + lines[:hdr + 1] + keylines + lines[hdr + 1:]
        tail = list(lines)                            # 2. a new [tui] table at the end
        sep = NOTE
        if tail and not tail[-1].endswith("\n"):
            tail[-1] += eol
            sep += " " + NOEOL
        yield pre + tail + [f"{sep}  {MARK}{eol}", f"[tui]  {MARK}{eol}"] + keylines
        # 3. dotted keys at the top (when `tui.x = …` already defines the table)
        yield pre + ["tui." + l for l in keylines] + lines

    result = None
    if add:
        for cand in candidates():
            new = "".join(cand)
            try:
                if parse(new) == want_tui:
                    result = new
                    break
            except Invalid:
                continue
        if result is None:
            notes.append("could not add the [tui] settings (is `tui` an inline table?) — skipped them")
    if result is None:
        result = "".join(pre + lines)
        if parse(result) != want:
            print("refusing to write: the edit would change your other settings", file=sys.stderr)
            return 1
    if result != text:
        write(path, result)
    for n in notes:
        print(n)
    return 0


def uninstall(path):
    text = read(path)
    if not text:
        return 0
    parse(text)
    lines, noeol = strip_ours(text.splitlines(keepends=True))
    new = "".join(lines)
    if noeol:
        new = drop_final_eol(new)
    if new == text:
        return 0
    parse(new)
    write(path, new)
    return 0


def check(path):
    if not os.path.exists(path):
        print("missing")
        return 1
    text = read(path)
    parse(text)
    lines = text.splitlines(keepends=True)
    n = sum(1 for line, (kind, _) in zip(lines, scan(lines)) if is_ours(line, kind))
    print(f"{n} wick line(s)")
    return 0 if n else 1


def main(argv):
    cmd, args = (argv[1], argv[2:]) if len(argv) > 1 else ("", [])
    fn = {"install": (install, 2), "uninstall": (uninstall, 1), "check": (check, 1)}.get(cmd)
    if not fn or len(args) != fn[1]:
        print(__doc__, file=sys.stderr)
        return 1
    if tomllib is None:
        print("needs Python ≥ 3.11 (or the tomli package) to edit TOML safely", file=sys.stderr)
        return 3
    try:
        return fn[0](*args)
    except Invalid as e:
        print(f"not valid TOML: {e}", file=sys.stderr)
        return 2
    except OSError as e:
        print(str(e), file=sys.stderr)
        return 1


if __name__ == "__main__":
    sys.exit(main(sys.argv))
