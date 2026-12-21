#!/usr/bin/env bash
# wick test suite — runs entirely inside a throw-away $HOME.
# Usage: tests/run.sh            (needs: bash, zsh, jq, git)
set -uo pipefail
exec </dev/null   # nothing here may wait on stdin (in CI it is a pipe that never closes)

REPO="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
SANDBOX=$(mktemp -d)
trap 'rm -rf "$SANDBOX"' EXIT
export HOME="$SANDBOX/home" XDG_CACHE_HOME="$SANDBOX/home/.cache"
unset XDG_CONFIG_HOME XDG_DATA_HOME XDG_STATE_HOME   # CI runners set these; keep everything in the sandbox
unset CLAUDE_CONFIG_DIR CODEX_HOME KUBECONFIG DISPLAY WAYLAND_DISPLAY TMUX TERM_PROGRAM
mkdir -p "$HOME" "$SANDBOX/bin"
export PATH="$SANDBOX/bin:$PATH"
SL="$REPO/claude/statusline.sh" NT="$REPO/claude/notify.sh"
# never touch the real desktop's settings: a tiny file-backed gsettings/dconf
mkdir -p "$SANDBOX/gs"
cat > "$SANDBOX/bin/gsettings" <<'EOF'
#!/usr/bin/env bash
d="$GS_DIR"
case $1 in
  list-schemas) echo org.gnome.Terminal.ProfilesList ;;
  get) [ -f "$d/$2.$3" ] && cat "$d/$2.$3" || { [ "$3" = list ] && echo "@as []" || echo "''"; } ;;
  set) printf '%s\n' "$4" > "$d/$2.$3" ;;
esac
EOF
cat > "$SANDBOX/bin/dconf" <<'EOF'
#!/usr/bin/env bash
d="$GS_DIR"; k=${2//\//_}
case $1 in
  read) [ -f "$d/dc$k" ] && cat "$d/dc$k"; true ;;
  write) printf '%s\n' "$3" > "$d/dc$k" ;;
  reset) k=${3//\//_}; rm -f "$d/dc$k"* ;;
esac
EOF
chmod +x "$SANDBOX/bin/gsettings" "$SANDBOX/bin/dconf"; export GS_DIR="$SANDBOX/gs"
# macOS: `defaults` ignores $HOME, so without this a test could change the real
# Terminal.app. File-backed: <domain>/<key> = a string, <domain>/<key>.d/<name> = a dict entry
mkdir -p "$SANDBOX/defaults"; export DEFAULTS_DIR="$SANDBOX/defaults"
cat > "$SANDBOX/bin/defaults" <<'EOF'
#!/usr/bin/env bash
d="$DEFAULTS_DIR/$2"; mkdir -p "$d"; printf '%s\n' "$*" >> "$DEFAULTS_DIR/log"
case $1 in
  read) [ -f "$d/$3" ] && cat "$d/$3" || exit 1 ;;
  write) if [ "$4" = -dict-add ]; then mkdir -p "$d/$3.d"; printf '%s' "$6" > "$d/$3.d/$5"
         else printf '%s\n' "${5:-$4}" > "$d/$3"; fi ;;
  export) { printf '<?xml version="1.0" encoding="UTF-8"?>\n<plist version="1.0"><dict><key>Window Settings</key><dict>'
            for f in "$d/Window Settings.d"/*; do [ -f "$f" ] && printf '<key>%s</key>%s' "${f##*/}" "$(cat "$f")"; done
            printf '</dict></dict></plist>\n'; } > "$3" ;;
  import) for f in "$d/Window Settings.d"/*; do
            [ -f "$f" ] && ! grep -qF "<key>${f##*/}</key>" "$3" && rm -f "$f"; done; true ;;
  delete) rm -rf "$d" ;;
esac
EOF
# osascript: "is Terminal running?" answers $FAKE_TERMINAL (false / true / "" = can't tell),
# scripts on stdin (Terminal.app) are logged, notifications recorded (app, title, body)
cat > "$SANDBOX/bin/osascript" <<EOF
#!/bin/sh
case "\$*" in
  *" is running"*) [ -n "\${FAKE_TERMINAL-false}" ] && echo "\${FAKE_TERMINAL-false}"; exit 0 ;;
  *"exists settings set"*) echo "\${FAKE_TA_EXISTS:-false}"; exit 0 ;;
esac
if [ "\$1" = - ]; then shift; { echo "osa \$*"; cat; } >> "$SANDBOX/osa.log"; exit 0; fi
while [ "\$1" = -e ]; do shift 2; done
printf '%s\n' "\$@" > "$SANDBOX/notified"
EOF
printf '#!/bin/sh\necho "open $*" >> %s/osa.log\n' "$SANDBOX" > "$SANDBOX/bin/open"
# alerter shows a real notification and waits for a click: never run the real one
printf '#!/bin/sh\n[ "$1" = --help ] && { echo "  --close-label VALUE"; exit 0; }\nprintf "%%s\\n" "$@" >> %s/notified\n' "$SANDBOX" > "$SANDBOX/alerter.noclick"
cp "$SANDBOX/alerter.noclick" "$SANDBOX/bin/alerter"
chmod +x "$SANDBOX/bin/defaults" "$SANDBOX/bin/osascript" "$SANDBOX/bin/open" "$SANDBOX/bin/alerter"

pass=0 fail=0 section=""
G=$'\033[32m' Rd=$'\033[31m' D=$'\033[2m' R=$'\033[0m'
sec()  { section=$1; printf '\n\033[1m%s\033[0m\n' "$1"; }
ok()   { pass=$((pass + 1)); printf '  %s✓%s %s\n' "$G" "$R" "$1"; }
no()   { fail=$((fail + 1)); printf '  %s✗ %s%s\n' "$Rd" "$1" "$R"; [ -n "${2:-}" ] && printf '    %s%s%s\n' "$D" "$2" "$R"
         if [ -n "${GITHUB_ACTIONS:-}" ]; then   # an annotation on the run page (logs need a login; these don't)
           local m="${2:-}"; m=${m//'%'/'%25'}; m=${m//$'\r'/}; m=${m//$'\n'/'%0A'}
           printf '::error title=%s · %s::%s\n' "$section" "$1" "${m:0:900}"
         fi; }
waitf(){ local i; for i in 1 2 3 4 5 6 7 8 9 10 11 12 13 14 15 16 17 18 19 20; do [ -e "$1" ] && return 0; sleep 0.1; done; return 1; }   # a file written in the background
strip(){ sed $'s/\033\\[[0-9;]*m//g'; }
has()  { [[ "$2" == *"$3"* ]] && ok "$1" || no "$1" "expected to contain: $3 | got: $2"; }
hasnt(){ [[ "$2" != *"$3"* ]] && ok "$1" || no "$1" "expected NOT to contain: $3 | got: $2"; }
eq()   { [ "$2" = "$3" ] && ok "$1" || no "$1" "expected: $3 | got: $2"; }
sl()   { "$SL" | strip; }

# ── Linux (GNU) and macOS (BSD) differences ──
IS_MAC=0; [ "$(uname -s)" = Darwin ] && IS_MAC=1
now_ms() { local n; n=$(date +%s%N); case $n in *N) perl -MTime::HiRes=time -e 'printf "%d\n", time * 1000' ;; *) echo $(( n / 1000000 )) ;; esac; }
hm()     { date -d "@$1" "+${2:-%H:%M}" 2>/dev/null || date -r "$1" "+${2:-%H:%M}"; }      # epoch → local time
age2d()  { python3 -c 'import os,sys,time; t=time.time()-172800; os.utime(sys.argv[1],(t,t))' "$1"; }  # touch -d '2 days ago'
perms()  { stat -c %a "$1" 2>/dev/null || stat -f %Lp "$1"; }
# run under a terminal. BSD script pushes all piped input (and an EOF) into the terminal at
# once, before zsh is ready, so typed input is fed a moment later and EOF only at the end
pty() {
  if [ "$IS_MAC" = 0 ]; then script -qec "$1" /dev/null
  elif [ -p /dev/stdin ]; then { sleep 2; cat; sleep 3; } | script -q /dev/null sh -c "$1"
  else script -q /dev/null sh -c "$1"; fi
}

# ════════════════════════════════════════════════════════════════════
sec "status line"
# macOS's bash 3.2 reads "$G●" as a variable named "G●" (UTF-8 bytes count as letters there)
bad=$(LC_ALL=C grep -nE '\$[A-Za-z_][A-Za-z0-9_]*'$'[\x80-\xff]' "$REPO"/bin/wick "$REPO"/install.sh "$REPO"/uninstall.sh "$REPO"/claude/*.sh)
eq "no \$var directly followed by a non-ASCII character" "$bad" ""
# the bash 3.2 macOS ships can't parse some things newer bash can (a heredoc with a quote inside $(…))
bad=""; for f in "$REPO"/bin/wick "$REPO"/install.sh "$REPO"/uninstall.sh "$REPO"/claude/*.sh; do
  /bin/bash -n "$f" 2>/dev/null || bad+=" ${f#"$REPO"/}"; done
eq "every script parses with /bin/bash ($(/bin/bash -c 'echo $BASH_VERSION'))" "$bad" ""
git init -q "$SANDBOX/proj" && git -C "$SANDBOX/proj" -c user.name=t -c user.email=t@t commit -q --allow-empty -m init
git -C "$SANDBOX/proj" branch -q -M feature/x
echo hi > "$SANDBOX/proj/a.txt"; echo hi > "$SANDBOX/proj/b.txt"
mkdir -p "$HOME/.kube"; printf 'apiVersion: v1\ncurrent-context: "prod-eu"\nkind: Config\n' > "$HOME/.kube/config"
now=$(date +%s)
full=$(jq -n --arg d "$SANDBOX/proj" --argjson now "$now" '{
  model:{display_name:"Opus 5.5"}, effort:{level:"high"}, fast_mode:true, output_style:{name:"Explanatory"},
  workspace:{current_dir:$d},
  cost:{total_cost_usd:1.5, total_duration_ms:5400000, total_lines_added:120, total_lines_removed:14},
  context_window:{used_percentage:42.7},
  rate_limits:{five_hour:{used_percentage:36.4, resets_at:($now+3600)}, seven_day:{used_percentage:91, resets_at:($now+86400)}}}')
out=$(sl <<<"$full")
has "model"                    "$out" "Opus 5.5"
has "effort"                   "$out" "● high"
has "fast mode"                "$out" "⚡fast"
has "output style"             "$out" "✎ Explanatory"
has "git branch"               "$out" "feature/x"
has "dirty count"              "$out" "✎2"
has "k8s context (no kubectl)" "$out" "☸ prod-eu"
has "context bar"              "$out" "▰▰▰▰▰▱▱▱▱▱ 42%"
has "lines changed"            "$out" "+120 -14"
has "5h limit + reset"         "$out" "5h 36% ↻$(hm $((now+3600)))"
has "7d limit"                 "$out" "7d 91%"
has "cost"                     "$out" "≈\$1.50"
has "duration ≥1h"             "$out" "1h30m"
raw=$("$SL" <<<"$full")
has "7d ≥80% is red"           "$raw" $'\033[38;2;243;139;168m\033[1m91%'

out=$(KUBECONFIG=/nonexistent sl <<<'{}');    eq  "empty JSON → just the default model" "$out" $'\xf3\xb0\x9a\xa9  Claude'
out=$(sl <<<'not json at all');              has "garbage input doesn't crash" "$out" "Claude"
out=$(sl <<<'{"model":{"display_name":"X"},"output_style":{"name":"default"}}'); hasnt "default output style hidden" "$out" "✎"
out=$(sl <<<'{"context_window":{"current_usage":{"input_tokens":50000,"cache_creation_input_tokens":0,"cache_read_input_tokens":50000},"context_window_size":200000}}')
has "context % computed from tokens" "$out" "50%"
out=$(sl <<<'{"context_window":{"used_percentage":95}}'); has "≥90% warns" "$out" "95% ⚠"
out=$(sl <<<'{"context_window":{"used_percentage":130}}'); has "clamped to 100%" "$out" "▰▰▰▰▰▰▰▰▰▰ 100%"
out=$(sl <<<'{"rate_limits":{"five_hour":{"used_percentage":10,"resets_at":"2030-01-01T15:30:00Z"}}}')
has "ISO reset time" "$out" "↻$(hm 1893511800)"
out=$(sl <<<'{"rate_limits":{"five_hour":{"used_percentage":10,"resets_at":"2030-01-01T15:30:00.250+00:00"}}}')
has "ISO reset time with fraction & +00:00" "$out" "↻$(hm 1893511800)"
out=$(sl <<<'{"rate_limits":{"five_hour":{"used_percentage":10,"resets_at":"garbage"}}}')
has "bad reset time is dropped" "$out" "5h 10%"; hasnt "…without a dangling ↻" "$out" "↻"
out=$(sl <<<'{"cost":{"total_duration_ms":125000}}'); has "duration <1h" "$out" "2m"
if [ "$IS_MAC" = 1 ]; then   # what a user on a Mac runs: /bin/bash 3.2
  out=$(/bin/bash "$SL" <<<"$full" 2>&1 | strip); has "bash 3.2: status line renders" "$out" "Opus 5.5"; hasnt "…without errors" "$out" "bad substitution"
fi
out=$(sl <<<"{\"workspace\":{\"current_dir\":\"$HOME/a/b/c/d\"}}"); has "long dir shortened" "$out" "…/c/d"
out=$(sl <<<"{\"workspace\":{\"current_dir\":\"$HOME\"}}"); has "home shown as ~" "$out" " ~"
out=$(sl <<<"{\"workspace\":{\"current_dir\":\"${HOME}2/x\"}}"); hasnt "\$HOME prefix only on a / boundary" "$out" "~2"
out=$(sl <<<'{"cwd":"/tmp"}'); has "falls back to .cwd" "$out" "/tmp"
out=$(sl <<<"{\"model\":{\"display_name\":\"\$(touch $SANDBOX/pwned)\"}}")
[ -e "$SANDBOX/pwned" ] && no "no command injection via JSON" || ok "no command injection via JSON"
out=$(sl <<<"{\"model\":{\"display_name\":\"it's \\\"q\\\"\"}}"); has "quotes survive" "$out" "it's \"q\""

# git: detached HEAD + ahead/behind
git -C "$SANDBOX/proj" -c user.name=t -c user.email=t@t commit -q --allow-empty -m two
git clone -q "$SANDBOX/proj" "$SANDBOX/clone" 2>/dev/null
git -C "$SANDBOX/clone" -c user.name=t -c user.email=t@t commit -q --allow-empty -m local
out=$(sl <<<"{\"cwd\":\"$SANDBOX/clone\"}"); has "ahead of upstream" "$out" "⇡1"
git -C "$SANDBOX/clone" reset -q --hard HEAD~2
out=$(sl <<<"{\"cwd\":\"$SANDBOX/clone\"}"); has "behind upstream" "$out" "⇣1"
git -C "$SANDBOX/clone" checkout -q --detach HEAD
sha=$(git -C "$SANDBOX/clone" rev-parse --short=7 HEAD)
out=$(sl <<<"{\"cwd\":\"$SANDBOX/clone\"}"); has "detached HEAD shows sha" "$out" "➦ $sha"
out=$(sl <<<'{"cwd":"/"}'); hasnt "no git segment outside a repo" "$out" $'\xee\x82\xa0'
has "dir icon present" "$out" $'\xef\x81\xbc  /'
out=$(sl <<<'{"cost":{"total_duration_ms":60000}}'); has "duration icon present" "$out" $'\xef\x90\xba  1m'
out=$(sl <<<"{\"cwd\":\"$SANDBOX/proj\"}"); has "git icon present" "$out" $'\xee\x82\xa0 feature/x'

# kubeconfig variations
KUBECONFIG="$SANDBOX/none:$HOME/.kube/config" out=$(KUBECONFIG="$SANDBOX/none:$HOME/.kube/config" sl <<<'{}')
has "KUBECONFIG list, first file missing" "$out" "☸ prod-eu"
printf 'current-context: ""\n' > "$SANDBOX/empty-kube"
out=$(KUBECONFIG="$SANDBOX/empty-kube" sl <<<'{}'); hasnt "empty context hidden" "$out" "☸"

printf 'current-context: "prod-%%n-$(touch '"$SANDBOX"'/kpwn)\x1b[31m"\n' > "$SANDBOX/evil-kube"
out=$(KUBECONFIG="$SANDBOX/evil-kube" "$SL" <<<'{}'); [ -e "$SANDBOX/kpwn" ] && no "kube context not executed" || ok "kube context not executed"
hasnt "kube context control chars stripped" "$out" $'\e[31m"'

# prod contexts are red with 🔥, EKS ARNs shortened
printf 'apiVersion: v1\nkind: Config\ncurrent-context: arn:aws:eks:us-east-1:123456789012:cluster/shop-prod\ncontexts:\n- name: arn:aws:eks:us-east-1:123456789012:cluster/shop-prod\n  context: {cluster: c, user: u}\n' > "$SANDBOX/arn-kube"
out=$(KUBECONFIG="$SANDBOX/arn-kube" sl <<<'{}'); has "prod context flagged 🔥" "$out" "🔥 ☸ shop-prod"
hasnt "EKS ARN shortened" "$out" "arn:aws"
printf 'current-context: arn:aws:eks:us-east-1:123456789012:cluster/shop-stage\n' > "$SANDBOX/arn-stage"
out=$(KUBECONFIG="$SANDBOX/arn-stage" sl <<<'{}'); has "stage context normal" "$out" "☸ shop-stage"; hasnt "…no 🔥 on stage" "$out" "🔥"
out=$(WICK_PROD_PATTERN=stage KUBECONFIG="$SANDBOX/arn-stage" sl <<<'{}'); has "WICK_PROD_PATTERN respected" "$out" "🔥"

# settings from config.sh
mkdir -p "$HOME/.config/wick"
printf 'WICK_SL_K8S=0\nWICK_SL_COST=0\n' > "$HOME/.config/wick/config.sh"
out=$(sl <<<"$full"); hasnt "WICK_SL_K8S=0 hides k8s" "$out" "☸"; hasnt "WICK_SL_COST=0 hides cost" "$out" "≈\$"
rm -rf "$HOME/.config/wick"

# comma-decimal locale (de_DE / ka_GE style) must not break the cost
mkdir -p "$SANDBOX/locale"
if command -v localedef >/dev/null && localedef -i ka_GE -f UTF-8 "$SANDBOX/locale/ka_GE.UTF-8" >/dev/null 2>&1; then
  out=$(LOCPATH="$SANDBOX/locale" LC_ALL=ka_GE.UTF-8 "$SL" <<<'{"cost":{"total_cost_usd":2.345}}' 2>&1 | strip)
  has "cost in a comma-decimal locale" "$out" "≈\$2.35"; hasnt "…no printf error" "$out" "invalid"
else
  printf '  %s- skipped comma-locale test (localedef unavailable)%s\n' "$D" "$R"
fi

# speed: it runs on every refresh
start=$(now_ms); for _ in 1 2 3 4 5; do "$SL" <<<"$full" >/dev/null; done
ms=$(( ($(now_ms) - start) / 5 ))
(( ms < 150 )) && ok "fast enough (${ms}ms per render)" || no "too slow: ${ms}ms per render"

# ════════════════════════════════════════════════════════════════════
sec "notifications"
cat > "$SANDBOX/bin/notify-send" <<EOF
#!/bin/sh
printf '%s\n' "\$@" > "$SANDBOX/notified"
EOF
printf '#!/bin/sh\necho "$1" > %s/played\n' "$SANDBOX" > "$SANDBOX/bin/paplay"
cp "$SANDBOX/bin/paplay" "$SANDBOX/bin/afplay"
printf '#!/bin/sh\necho %s\n' "'\"LSDisplayName\"=\"Finder\"'" > "$SANDBOX/bin/lsappinfo"   # no terminal focused
chmod +x "$SANDBOX/bin/notify-send" "$SANDBOX/bin/paplay" "$SANDBOX/bin/afplay" "$SANDBOX/bin/lsappinfo"
notified() { cat "$SANDBOX/notified" 2>/dev/null; }
run_nt() { rm -f "$SANDBOX/notified" "$SANDBOX/played"; "$NT" <<<"$1"; sleep 0.1; }

rm -f "$SANDBOX/notified"; WICK_QUIET=1 WICK_NOTIFY_ALWAYS=1 "$NT" <<<'{"hook_event_name":"Stop"}'; sleep 0.1
[ -e "$SANDBOX/notified" ] && no "WICK_QUIET silences notify (ai helper)" || ok "WICK_QUIET silences notify (ai helper)"

T="$SANDBOX/transcript.jsonl"
{ echo '{"type":"user","message":{"role":"user","content":"hi"}}'
  echo '{"type":"assistant","message":{"role":"assistant","content":[{"type":"text","text":"Old answer"}]}}'
  echo '{"type":"assistant","isSidechain":true,"message":{"role":"assistant","content":[{"type":"text","text":"subagent text"}]}}'
  echo '{"type":"assistant","message":{"role":"assistant","content":[{"type":"tool_use","name":"Bash"}]}}'
  echo '{"type":"assistant","message":{"role":"assistant","content":[{"type":"text","text":"\n\n## **Done** — fixed `foo` & <bar>\nsecond line"}]}}'
  echo '{"type":"system","subtype":"x"}'
  echo '{"broken json line'
} > "$T"
run_nt "{\"hook_event_name\":\"Stop\",\"cwd\":\"$SANDBOX/proj\",\"transcript_path\":\"$T\"}"
n=$(notified)
has "Stop → title with project" "$n" "✅ Claude is done · proj"
if [ "$IS_MAC" = 1 ]; then
  has "body = first line of last reply, markdown stripped" "$n" "Done — fixed foo & <bar>"
  has "macOS: subtitle = app" "$n" "Claude Code"
else
  has "body = first line of last reply, markdown stripped" "$n" "Done — fixed foo &amp; &lt;bar&gt;"
  has "Stop → normal urgency" "$n" "normal"
fi
hasnt "…not the second line" "$n" "second line"
if [ -f /usr/share/sounds/freedesktop/stereo/complete.oga ] || [ -f /System/Library/Sounds/Glass.aiff ]; then
  waitf "$SANDBOX/played" && ok "sound played" || no "sound played"
fi

run_nt "{\"hook_event_name\":\"Stop\",\"cwd\":\"$HOME\"}"
has "no transcript → default body" "$(notified)" "Your answer is ready"
has "home dir shown as ~" "$(notified)" "· ~"

long=$(printf 'ა%.0s' {1..300})
run_nt "{\"hook_event_name\":\"Stop\",\"cwd\":\"/x\",\"last_assistant_message\":\"$long\"}"
body=$(notified | tail -n1)
eq "long Georgian reply truncated by characters (160)" "${#body}" "160"
iconv -f UTF-8 -t UTF-8 <<<"$body" >/dev/null 2>&1 && ok "…and still valid UTF-8" || no "truncation broke UTF-8"

run_nt '{"hook_event_name":"Notification","cwd":"/x","message":"Claude needs your permission to use Bash"}'
[ "$IS_MAC" = 1 ] || has "permission → critical" "$(notified)" "critical"
has "permission → message" "$(notified)" "needs your permission to use Bash"
run_nt '{"hook_event_name":"Notification","cwd":"/x","message":"Claude is waiting for your input"}'
[ -f "$SANDBOX/notified" ] && no "idle reminder skipped (by text)" || ok "idle reminder skipped (by text)"
run_nt '{"hook_event_name":"Notification","notification_type":"idle_prompt","message":"x"}'
[ -f "$SANDBOX/notified" ] && no "idle reminder skipped (by type)" || ok "idle reminder skipped (by type)"
run_nt '{"hook_event_name":"Notification","cwd":"","transcript_path":"","notification_type":"permission_prompt","message":"p"}'
has "empty fields don't shift the others" "$(notified)" "p"
run_nt '{"hook_event_name":"SubagentStop"}'
[ -f "$SANDBOX/notified" ] && no "unknown events ignored" || ok "unknown events ignored"

mkdir -p "$HOME/.config/wick"
printf 'WICK_LANG=ka\nWICK_SOUND=0\nWICK_NOTIFY_IDLE=1\n' > "$HOME/.config/wick/config.sh"
run_nt '{"hook_event_name":"Stop","cwd":"/x/y"}'
has "Georgian title" "$(notified)" "✅ Claude დაასრულა · y"
[ -f "$SANDBOX/played" ] && no "WICK_SOUND=0 silences" || ok "WICK_SOUND=0 silences"
run_nt '{"hook_event_name":"Notification","message":"Claude is waiting for your input"}'
has "WICK_NOTIFY_IDLE=1 lets idle through" "$(notified)" "waiting for your input"
echo 'WICK_NOTIFY=0' >> "$HOME/.config/wick/config.sh"
run_nt '{"hook_event_name":"Stop","cwd":"/x"}'
[ -f "$SANDBOX/notified" ] && no "WICK_NOTIFY=0 disables" || ok "WICK_NOTIFY=0 disables"
rm -rf "$HOME/.config/wick"
"$NT" <<<'garbage' && ok "garbage input exits 0" || no "garbage input exits 0"

# Codex: JSON comes as the last argument, not on stdin
rm -f "$SANDBOX/notified"
"$NT" '{"type":"agent-turn-complete","thread-id":"t","turn-id":"1","cwd":"/w/api","input-messages":["fix it"],"last-assistant-message":"**Fixed** the <bug>\nmore"}' </dev/null; sleep 0.1
has "codex: title"            "$(notified)" "✅ Codex is done · api"
has "codex: app name"         "$(notified)" "Codex"
has "codex: first reply line" "$(notified)" "Fixed the"
hasnt "codex: no second line" "$(notified)" "more"
rm -f "$SANDBOX/notified"
"$NT" '{"type":"agent-turn-complete","cwd":"/w/api"}' </dev/null; sleep 0.1
has "codex: no message → default body" "$(notified)" "Your answer is ready"
rm -f "$SANDBOX/notified"; "$NT" '{"type":"something-else"}' </dev/null
[ -f "$SANDBOX/notified" ] && no "codex: unknown type ignored" || ok "codex: unknown type ignored"
"$NT" 'not json' </dev/null && ok "codex: garbage arg exits 0" || no "codex: garbage arg exits 0"

# ════════════════════════════════════════════════════════════════════
sec "codex config.toml editing"
CP="$REPO/codex/configure.py"
toml_ok() { python3 -c 'import sys,tomllib; tomllib.load(open(sys.argv[1],"rb"))' "$1" 2>/dev/null; }
tq() { python3 -c 'import sys,tomllib,json; d=tomllib.load(open(sys.argv[1],"rb")); print(json.dumps(eval(sys.argv[2],{"d":d})))' "$1" "$2"; }
X="$SANDBOX/codex.toml"
cat > "$X" <<'EOF'
model = "gpt-5.6-sol"
model_reasoning_effort = "high"
[projects."/home/u"]
trust_level = "trusted"

[features]
multi_agent = true

[tui.model_availability_nux]
"gpt-5.6-sol" = 4
EOF
cp "$X" "$SANDBOX/codex.orig"
python3 "$CP" install "$X" /n.sh >/dev/null; eq "install exits 0" "$?" "0"
toml_ok "$X" && ok "result is valid TOML" || no "result is valid TOML" "$(cat "$X")"
eq "notify is top-level"         "$(tq "$X" 'd["notify"]')" '["/n.sh"]'
eq "theme"                       "$(tq "$X" 'd["tui"]["theme"]')" '"catppuccin-mocha"'
eq "status line items"           "$(tq "$X" 'd["tui"]["status_line"]')" '["model-with-reasoning", "fast-mode", "current-dir", "git-branch", "context-used", "five-hour-limit", "weekly-limit"]'
eq "terminal title"              "$(tq "$X" 'd["tui"]["terminal_title"]')" '["run-state", "project-name"]'
eq "existing [tui.*] subtable kept" "$(tq "$X" 'd["tui"]["model_availability_nux"]')" '{"gpt-5.6-sol": 4}'
eq "user keys untouched"         "$(tq "$X" '[d["model"], d["features"], d["projects"]]')" '["gpt-5.6-sol", {"multi_agent": true}, {"/home/u": {"trust_level": "trusted"}}]'
python3 "$CP" install "$X" /n.sh >/dev/null; python3 "$CP" install "$X" /n.sh >/dev/null
eq "idempotent (3 installs → 7 marked lines)" "$(grep -c '# wick$' "$X")" "7"
toml_ok "$X" && ok "still valid after reinstall" || no "invalid after reinstall"
python3 "$CP" uninstall "$X"; cmp -s "$X" "$SANDBOX/codex.orig" && ok "uninstall restores byte-for-byte" || no "uninstall differs" "$(diff "$SANDBOX/codex.orig" "$X")"

# user already has [tui] with their own status_line and a notify program
printf 'notify = ["my-notifier"]\nmodel = "m"\n\n[tui]\nstatus_line = ["model-with-reasoning"]\nanimations = false\n' > "$X"; cp "$X" "$SANDBOX/codex.orig"
out=$(python3 "$CP" install "$X" /n.sh)
has "reports kept notify"     "$out" "kept your own \`notify\`"
has "reports kept status_line" "$out" "status_line"
eq "user notify kept"         "$(tq "$X" 'd["notify"]')" '["my-notifier"]'
eq "user status_line kept"    "$(tq "$X" 'd["tui"]["status_line"]')" '["model-with-reasoning"]'
eq "theme added into existing [tui]" "$(tq "$X" '[d["tui"]["theme"], d["tui"]["animations"]]')" '["catppuccin-mocha", false]'
python3 "$CP" uninstall "$X"; cmp -s "$X" "$SANDBOX/codex.orig" && ok "…uninstall restores it" || no "…uninstall differs" "$(diff "$SANDBOX/codex.orig" "$X")"

# dotted top-level tui.theme, no [tui] table
printf 'tui.theme = "dracula"\n' > "$X"
python3 "$CP" install "$X" /n.sh >/dev/null; rc=$?
toml_ok "$X" && [ $rc -eq 0 ] && ok "dotted tui.theme handled" || no "dotted tui.theme broke the file" "rc=$rc $(cat "$X")"

# user adds a key under the [tui] header we created, then uninstalls
printf 'model = "m"\n' > "$X"
python3 "$CP" install "$X" /n.sh >/dev/null
printf 'animations = false\n' >> "$X"
python3 "$CP" uninstall "$X"
eq "user key under our [tui] survives uninstall" "$(tq "$X" 'd.get("tui")')" '{"animations": false}'

# invalid TOML is never touched
printf 'model = \n[broken\n' > "$X"; cp "$X" "$SANDBOX/codex.orig"
python3 "$CP" install "$X" /n.sh >/dev/null 2>&1; eq "invalid TOML → exit 2" "$?" "2"
cmp -s "$X" "$SANDBOX/codex.orig" && ok "invalid TOML untouched" || no "invalid TOML modified"

# no file yet / no trailing newline / symlink
rm -f "$X"; python3 "$CP" install "$X" /n.sh >/dev/null && toml_ok "$X" && ok "creates a missing config.toml" || no "creates a missing config.toml"
python3 "$CP" uninstall "$X"; eq "…and uninstall leaves it empty" "$(cat "$X")" ""
printf 'model = "m"' > "$X"; python3 "$CP" install "$X" /n.sh >/dev/null
toml_ok "$X" && eq "no trailing newline handled" "$(tq "$X" 'd["model"]')" '"m"' || no "no trailing newline broke it"
printf 'model = "m"\n' > "$SANDBOX/real.toml"; ln -sf "$SANDBOX/real.toml" "$X"
python3 "$CP" install "$X" /n.sh >/dev/null
[ -L "$X" ] && grep -q wick "$SANDBOX/real.toml" && ok "symlinked config.toml stays a symlink" || no "symlink replaced"
rm -f "$X"

# ── review findings (regressions) ──
printf 'model = "m"\ntui = { notifications = true }\n' > "$X"; out=$(python3 "$CP" install "$X" /n.sh 2>&1); rc=$?
eq "inline tui table: install still succeeds" "$rc" "0"
eq "…notify applied anyway" "$(tq "$X" 'd["notify"]')" '["/n.sh"]'
eq "…user's inline tui untouched" "$(tq "$X" 'd["tui"]')" '{"notifications": true}'
has "…and says why [tui] was skipped" "$out" "inline table"
printf "'notify' = [\"mine\"]\n" > "$X"; python3 "$CP" install "$X" /n.sh >/dev/null; rc=$?
eq "single-quoted notify key respected" "$rc/$(tq "$X" 'd["notify"]')" '0/["mine"]'
printf 'developer_instructions = """\nUse this\n[tui]\nnotify = 1\n"""\nmodel = "m"\n' > "$X"; cp "$X" "$SANDBOX/codex.orig"
python3 "$CP" install "$X" /n.sh >/dev/null
eq "multi-line string is never edited" "$(tq "$X" 'd["developer_instructions"]')" '"Use this\n[tui]\nnotify = 1\n"'
eq "…settings still applied (in a real [tui])" "$(tq "$X" '[d["notify"], d["tui"]["theme"]]')" '[["/n.sh"], "catppuccin-mocha"]'
python3 "$CP" uninstall "$X"; cmp -s "$X" "$SANDBOX/codex.orig" && ok "…uninstall restores it" || no "…uninstall differs" "$(diff "$SANDBOX/codex.orig" "$X")"
printf 'a = [\n  "x",\n]\n[projects."/p"]\ntrust_level = "trusted"\n' > "$X"; cp "$X" "$SANDBOX/codex.orig"
python3 "$CP" install "$X" /n.sh >/dev/null && toml_ok "$X" && ok "multi-line array before tables" || no "multi-line array broke it"
python3 "$CP" uninstall "$X"; cmp -s "$X" "$SANDBOX/codex.orig" && ok "…restored" || no "…not restored"
printf 'model = "x"' > "$X"; cp "$X" "$SANDBOX/codex.orig"
python3 "$CP" install "$X" /n.sh >/dev/null; python3 "$CP" install "$X" /n.sh >/dev/null; python3 "$CP" uninstall "$X"
cmp -s "$X" "$SANDBOX/codex.orig" && ok "no final newline: restored byte-for-byte (after 2 installs)" || no "no-eol not restored" "$(od -c "$X" | head -3)"
printf 'model = "x"\r\n[features]\r\nmulti_agent = true\r\n' > "$X"; cp "$X" "$SANDBOX/codex.orig"
python3 "$CP" install "$X" /n.sh >/dev/null
toml_ok "$X" && ok "CRLF file stays valid" || no "CRLF broke"
eq "…no bare LF added" "$(grep -c $'[^\r]$' "$X")" "0"
python3 "$CP" uninstall "$X"; cmp -s "$X" "$SANDBOX/codex.orig" && ok "CRLF restored byte-for-byte" || no "CRLF not restored"
printf '\xff\xfe bad' > "$X"; python3 "$CP" install "$X" /n.sh >/dev/null 2>&1; eq "non-UTF-8 → exit 2 (not a traceback)" "$?" "2"
printf 'model = "m"\n' > "$X"
python3 -c 'import sys, runpy; sys.modules["tomllib"] = None; sys.modules["tomli"] = None; sys.argv = ["c", "install", sys.argv[1], "/n.sh"]; runpy.run_path(sys.argv[0] if False else "'"$CP"'", run_name="__main__")' "$X" 2>/dev/null
eq "no TOML parser → exit 3, file untouched" "$?/$(cat "$X")" '3/model = "m"'
rm -f "$X"

# ════════════════════════════════════════════════════════════════════
sec "install → reinstall → uninstall round trip"
printf '# my zshrc — wickedly fast\nalias k=kubectl' > "$HOME/.zshrc"            # no trailing newline on purpose
mkdir -p "$HOME/.config" "$HOME/.claude" "$HOME/.claude-work" "$HOME/.claude-broken" "$SANDBOX/dotfiles"
printf 'format = "$all"\n' > "$HOME/.config/starship.toml"
cat > "$HOME/.claude/settings.json" <<'EOF'
{
  "model": "opus",
  "statusLine": {"type": "command", "command": "my-own-statusline.sh"},
  "hooks": {"Stop": [{"hooks": [{"type": "command", "command": "my-stop-hook.sh"}]}],
            "PreToolUse": [{"matcher": "Bash", "hooks": [{"type": "command", "command": "/opt/wickham/guard.sh"}]}]}
}
EOF
echo '{"theme":"dark"}' > "$SANDBOX/dotfiles/work-settings.json"
ln -s "$SANDBOX/dotfiles/work-settings.json" "$HOME/.claude-work/settings.json"
echo '{ "broken": ' > "$HOME/.claude-broken/settings.json"
mkdir -p "$HOME/.codex"
printf 'model = "gpt-5.6-sol"\n[projects."/home/u"]\ntrust_level = "trusted"\n\n[tui.model_availability_nux]\n"gpt-5.6-sol" = 4\n' > "$HOME/.codex/config.toml"
cp "$HOME/.codex/config.toml" "$SANDBOX/codexcfg.orig"
# terminals that read colors from config files: Ghostty (has a config), kitty (just the dir), iTerm2 (macOS)
mkdir -p "$HOME/.config/ghostty" "$HOME/.config/kitty"; printf 'font-size = 13' > "$HOME/.config/ghostty/config"
cp "$HOME/.config/ghostty/config" "$SANDBOX/ghostty.orig"
[ "$IS_MAC" = 1 ] && mkdir -p "$HOME/Library/Application Support/iTerm2"
cp "$HOME/.zshrc" "$SANDBOX/zshrc.orig"; cp "$HOME/.config/starship.toml" "$SANDBOX/starship.orig"
cp "$HOME/.claude/settings.json" "$SANDBOX/claude.orig"; cp "$HOME/.claude-broken/settings.json" "$SANDBOX/broken.orig"

inst() { "$REPO/install.sh" --no-packages --no-font --no-gnome "$@" </dev/null 2>&1; }
log=$(inst --lang ka); rc=$?
eq "install exits 0" "$rc" "0"
has "warns about invalid JSON" "$log" "not valid JSON"
cmp -s "$HOME/.claude-broken/settings.json" "$SANDBOX/broken.orig" && ok "invalid settings.json left untouched" || no "invalid settings.json modified"
C="$HOME/.config/wick/config.sh"
grep -q '^WICK_LANG=ka' "$C" && ok "language ka written" || no "language ka written"
for k in WICK_GREETING WICK_NOTIFY WICK_SOUND WICK_NOTIFY_ALWAYS WICK_NOTIFY_IDLE WICK_SL_K8S WICK_SL_COST; do
  grep -q "^$k=" "$C" || no "config has $k"
done; ok "config has all settings"
( . "$C" ) 2>/dev/null && ok "config.sh is valid shell" || no "config.sh is valid shell"
eq "one loader line in .zshrc" "$(grep -c '# wick$' "$HOME/.zshrc")" "1"
has ".zshrc kept its last line intact" "$(cat "$HOME/.zshrc")" $'alias k=kubectl\n[ -f'
grep -q '# wick' "$HOME/.config/starship.toml" && ok "starship.toml installed" || no "starship.toml installed"
[ -L "$HOME/.local/bin/wick" ] && ok "wick command linked" || no "wick command linked"
S="$HOME/.claude/settings.json"
has "statusLine → ours" "$(jq -r .statusLine.command "$S")" "wick/claude/statusline.sh"
eq "user's Stop hook kept + ours added" "$(jq -c '[.hooks.Stop[].hooks[].command | split("/") | last]' "$S")" '["my-stop-hook.sh","notify.sh"]'
eq "unrelated hooks kept" "$(jq -r '.hooks.PreToolUse[0].hooks[0].command' "$S")" "/opt/wickham/guard.sh"
eq "unrelated settings kept" "$(jq -r .model "$S")" "opus"
[ -L "$HOME/.claude-work/settings.json" ] && ok "symlinked settings.json stays a symlink" || no "symlinked settings.json was replaced by a file"
has "…and the dotfile target got updated" "$(cat "$SANDBOX/dotfiles/work-settings.json")" "wick"

CX="$HOME/.codex/config.toml"
toml_ok "$CX" && ok "codex: config.toml valid after install" || no "codex: config.toml invalid" "$(cat "$CX")"
has "codex: notify → our script" "$(tq "$CX" 'd["notify"][0]')" "wick/claude/notify.sh"
[ -x "$(tq "$CX" 'd["notify"][0]' | tr -d '"')" ] && ok "codex: notify script is executable" || no "codex: notify script missing"
eq "codex: theme" "$(tq "$CX" 'd["tui"]["theme"]')" '"catppuccin-mocha"'
GH="$HOME/.config/ghostty"
has "ghostty: config uses the wick theme" "$(cat "$GH/config")" $'font-size = 13\n# wick: '
grep -q '^theme = wick$' "$GH/config" && ok "ghostty: theme = wick" || no "ghostty: theme line" "$(cat "$GH/config")"
eq "ghostty: theme file has 16 colors" "$(grep -c '^palette = ' "$GH/themes/wick")" "16"
grep -q '^background = #1e1e2e$' "$GH/themes/wick" && ok "ghostty: mocha background" || no "ghostty bg" "$(head -2 "$GH/themes/wick")"
grep -q '^macos-option-as-alt = left$' "$GH/themes/wick" && ok "ghostty: Option works as Alt (Alt+R, Alt+E)" || no "ghostty: option-as-alt"
grep -q '^macos_option_as_alt left$' "$HOME/.config/kitty/wick-theme.conf" && ok "kitty: Option works as Alt" || no "kitty: option_as_alt"
grep -q '^include wick-theme.conf$' "$HOME/.config/kitty/kitty.conf" && ok "kitty: include added" || no "kitty include"
eq "kitty: 16 colors" "$(grep -c '^color[0-9]* #' "$HOME/.config/kitty/wick-theme.conf")" "16"
if [ "$IS_MAC" = 1 ]; then
  IT="$HOME/Library/Application Support/iTerm2/DynamicProfiles/wick.json"
  eq "iTerm2: dynamic profile" "$(jq -r '.Profiles[0].Name' "$IT" 2>&1)" "✨ wick"
  eq "iTerm2: Option key sends Esc+ (Alt+R, Alt+E)" "$(jq '.Profiles[0]["Option Key Sends"]' "$IT")" "2"
  eq "iTerm2: background from the theme" "$(jq -c '.Profiles[0]["Background Color"] | [.["Red Component"], .["Blue Component"]] | map(. * 255 | round)' "$IT")" "[30,46]"
fi

# reinstall: no --lang, no tty → must keep ka; must not duplicate anything
printf '\nformat = "$directory$character"  # my tweak\n' >> "$HOME/.config/starship.toml"
log=$(inst); rc=$?
eq "reinstall exits 0" "$rc" "0"
grep -q '^WICK_LANG=ka' "$C" && ok "reinstall keeps language (ka)" || no "reinstall reset the language" "$(grep WICK_LANG "$C")"
eq "still one loader line" "$(grep -c '# wick$' "$HOME/.zshrc")" "1"
eq "hooks not duplicated" "$(jq '[.hooks.Stop[].hooks[].command] | length' "$S")" "2"
eq "codex: no duplicates after reinstall" "$(grep -c '# wick$' "$CX")" "7"
eq "Notification hook once" "$(jq '[.hooks.Notification[].hooks[].command] | length' "$S")" "1"
grep -q 'my tweak' "$HOME/.config/starship.toml" && ok "edited starship.toml preserved" || no "edited starship.toml clobbered"
[ -f "$HOME/.config/wick/starship.toml.new" ] && ok "new default saved next to it" || no "starship.toml.new missing"
log=$(inst --lang en); grep -q '^WICK_LANG=en' "$C" && ok "--lang en switches language" || no "--lang en switches language"
fresh=$(mktemp -d)  # first install on a new machine: no config.sh yet, no --lang
HOME="$fresh" "$REPO/install.sh" --no-packages --no-font --no-gnome --no-claude --no-codex </dev/null >/dev/null 2>&1
eq "first install without --lang exits 0" "$?" "0"
grep -q '^WICK_LANG=en' "$fresh/.config/wick/config.sh" 2>/dev/null && ok "first install defaults to en" || no "first install defaults to en"
rm -rf "$fresh"
"$REPO/install.sh" --lang </dev/null >/dev/null 2>&1; [ $? -ne 0 ] && ok "--lang without value fails cleanly" || no "--lang without value"
"$REPO/install.sh" --lang fr </dev/null >/dev/null 2>&1; [ $? -ne 0 ] && ok "--lang fr rejected" || no "--lang fr rejected"
"$REPO/install.sh" --bogus </dev/null >/dev/null 2>&1; [ $? -ne 0 ] && ok "unknown option rejected" || no "unknown option rejected"

# config.sh from an older version gets the new keys, keeps the user's values
printf 'WICK_LANG=ka\nWICK_GREETING=0\n' > "$C"
inst >/dev/null
grep -q '^WICK_GREETING=0' "$C" && ok "old config: user value kept" || no "old config: user value overwritten"
grep -q '^WICK_SL_COST=1' "$C" && ok "old config: new keys appended" || no "old config: new keys appended"
eq "old config: no duplicate keys" "$(grep -c '^WICK_GREETING=' "$C")" "1"

# ── wick helper ────────────────────────────────────────────
TG="$HOME/.local/bin/wick"
"$TG" set sound off >/dev/null && grep -q '^WICK_SOUND=0 *# ' "$C" && ok "tg set sound off (comment kept)" || no "tg set sound off" "$(grep SOUND "$C")"
"$TG" set lang en >/dev/null && grep -qx 'WICK_LANG=en' "$C" && ok "tg set lang en" || no "tg set lang" "$(grep LANG "$C")"
"$TG" set lang xx >/dev/null 2>&1; [ $? -ne 0 ] && ok "tg rejects bad lang" || no "tg rejects bad lang"
"$TG" set nope on >/dev/null 2>&1; [ $? -ne 0 ] && ok "tg rejects unknown key" || no "tg rejects unknown key"
( . "$C" ) && ok "config.sh still valid shell after edits" || no "config.sh broken by set"
out=$("$TG" preview | strip); has "tg preview renders" "$out" "Opus 5.5"; has "…3 sample lines" "$(wc -l <<<"$out")" "3"
out=$("$TG" doctor 2>&1 | strip); has "tg doctor finds the zshrc hook" "$out" "✓ ~/.zshrc loads wick"
has "tg doctor checks statusline render" "$out" "✓ status line renders"
has "tg doctor flags broken settings.json" "$out" "is not valid JSON"
has "tg doctor checks codex" "$out" "✓ Codex notifications"
out=$("$TG" help); has "tg help" "$out" "doctor"
# GNOME Terminal: doctor notices when the wick profile isn't the default; wick gnome fixes it
GID=11111111-2222-3333-4444-555555555555 GP="/org/gnome/terminal/legacy/profiles:/:11111111-2222-3333-4444-555555555555/"
echo "$GID" > "$HOME/.config/wick/state/gnome-profile-id"
gsettings set org.gnome.Terminal.ProfilesList list "['aaaa']"; gsettings set org.gnome.Terminal.ProfilesList default "'aaaa'"
out=$("$TG" gnome 2>&1); [ $? -ne 0 ] && has "wick gnome: profile gone" "$out" "re-run ./install.sh" || no "wick gnome: profile gone"
dconf write "${GP}visible-name" "'✨ wick'"
if [ "$IS_MAC" = 0 ]; then
  out=$("$TG" doctor 2>&1 | strip); has "doctor: wick profile not default" "$out" "fix: wick gnome"
fi
out=$("$TG" gnome 2>&1 | strip); has "wick gnome" "$out" "is the default GNOME Terminal profile"
eq "wick gnome: added to the list" "$(gsettings get org.gnome.Terminal.ProfilesList list)" "['aaaa', '$GID']"
eq "wick gnome: default" "$(gsettings get org.gnome.Terminal.ProfilesList default)" "$GID"
"$TG" gnome >/dev/null; eq "wick gnome twice: no duplicate" "$(gsettings get org.gnome.Terminal.ProfilesList list)" "['aaaa', '$GID']"
if [ "$IS_MAC" = 0 ]; then
  out=$("$TG" doctor 2>&1 | strip); has "doctor: wick profile is default" "$out" "✓ GNOME Terminal uses the '✨ wick' profile"
fi
rm -f "$HOME/.config/wick/state/gnome-profile-id"
# Terminal.app (macOS): a "✨ wick" profile, through the fake `defaults` / osascript
if [ "$IS_MAC" = 1 ]; then
  TD="$DEFAULTS_DIR/com.apple.Terminal" TS="$HOME/.config/wick/state/terminal-app"
  TP="$TD/Window Settings.d/✨ wick"
  mkdir -p "$TD"; echo "Clear Dark" > "$TD/Default Window Settings"; echo "Pro" > "$TD/Startup Window Settings"
  out=$("$TG" doctor 2>&1 | strip); hasnt "doctor: quiet about Terminal.app when you don't use it" "$out" "wick terminal"
  out=$(TERM_PROGRAM=Apple_Terminal "$TG" doctor 2>&1 | strip); has "doctor: Terminal.app user without a profile → hint" "$out" "fix: wick terminal"
  # Terminal not running: its preferences are written directly
  out=$("$TG" terminal 2>&1 | strip); eq "wick terminal (Terminal closed) exits 0" "$?" "0"
  has "…says so" "$out" "default profile"
  eq "…remembers your default and startup profiles" "$(cat "$TS" 2>/dev/null | tr '\n' '|')" "Clear Dark|Pro|"
  eq "…makes ✨ wick the default" "$(cat "$TD/Default Window Settings")" "✨ wick"
  eq "…and the startup profile" "$(cat "$TD/Startup Window Settings")" "✨ wick"
  printf '<?xml version="1.0" encoding="UTF-8"?><plist version="1.0">%s</plist>' "$(cat "$TP" 2>/dev/null)" > "$SANDBOX/ta.plist"
  plutil -lint -s "$SANDBOX/ta.plist" && ok "profile is a valid plist" || no "profile plist invalid" "$(head -c 300 "$TP")"
  eq "profile: name" "$(plutil -extract name raw -o - "$SANDBOX/ta.plist" 2>&1)" "✨ wick"
  eq "profile: Option as Meta (Alt+R, Alt+E)" "$(plutil -extract useOptionAsMetaKey raw -o - "$SANDBOX/ta.plist" 2>&1)" "true"
  eq "profile: 16 ANSI colors" "$(grep -o '<key>ANSI[A-Za-z]*Color</key>' "$TP" | sort -u | wc -l | tr -d ' ')" "16"
  ta_get() { plutil -extract "$1" raw -o - "$SANDBOX/ta.plist" | base64 -d | plutil -p - 2>&1; }
  has "profile: the Nerd Font" "$(ta_get Font)" '"DejaVuSansMNFM"'
  has "profile: mocha background (#1e1e2e)" "$(ta_get BackgroundColor | grep NSRGB)" "0x302e313137363437"   # "0.117647"
  "$TG" theme nord >/dev/null
  printf '<?xml version="1.0" encoding="UTF-8"?><plist version="1.0">%s</plist>' "$(cat "$TP")" > "$SANDBOX/ta.plist"
  has "wick theme recolors the profile (nord #2e3440)" "$(ta_get BackgroundColor | grep NSRGB)" "0x302e313830333932"   # "0.180392"
  out=$("$TG" doctor 2>&1 | strip); has "doctor: Terminal.app uses the profile" "$out" "✓ Terminal.app uses the '✨ wick' profile"
  echo "Basic" > "$TD/Default Window Settings"
  out=$("$TG" doctor 2>&1 | strip); has "doctor: profile no longer the default → hint" "$out" "fix: wick terminal"
  "$TG" terminal >/dev/null 2>&1
  eq "wick terminal again: default again" "$(cat "$TD/Default Window Settings")" "✨ wick"
  eq "…still remembers the very first default" "$(head -n1 "$TS")" "Clear Dark"
  # Terminal running: the profile is imported through a .terminal file, by AppleScript
  rm -f "$SANDBOX/osa.log"
  FAKE_TERMINAL=true "$TG" theme dracula >/dev/null 2>&1
  TF="$HOME/.config/wick/state/terminal/✨ wick.terminal"
  plutil -lint -s "$TF" && ok "running: a .terminal file named after the profile" || no "running: no valid .terminal file"
  has "running: imported by AppleScript" "$(cat "$SANDBOX/osa.log" 2>/dev/null)" "osa ✨ wick $TF"
  has "…which deletes the old one first (no '✨ wick 1')" "$(cat "$SANDBOX/osa.log" 2>/dev/null)" "delete settings set n"
  rm -f "$SANDBOX/osa.log"; cp "$TD/Default Window Settings" "$SANDBOX/td.before"
  out=$(FAKE_TERMINAL= "$TG" theme kanagawa 2>&1); rc=$?
  [ ! -e "$SANDBOX/osa.log" ] && cmp -s "$TD/Default Window Settings" "$SANDBOX/td.before" \
    && ok "can't tell if Terminal runs → changes nothing" || no "unknown Terminal state still changed things"
  # uninstall (Terminal closed): profile gone, your profiles back
  "$TG" _terminal-remove >/dev/null
  [ ! -e "$TP" ] && ok "_terminal-remove: profile deleted" || no "_terminal-remove: profile left"
  eq "…default restored" "$(cat "$TD/Default Window Settings")" "Clear Dark"
  eq "…startup restored" "$(cat "$TD/Startup Window Settings")" "Pro"
  [ ! -e "$TS" ] && ok "…and forgotten" || no "terminal-app state left"
  "$TG" theme catppuccin-mocha >/dev/null
fi
out=$(cd "$SANDBOX/proj" && "$TG" bench 2>&1 | strip); has "tg bench: startup" "$out" "new terminal"; has "tg bench: git" "$out" "git status here"
"$TG" set prod-guard off >/dev/null && grep -q '^WICK_PROD_GUARD=0' "$C" && ok "tg set prod-guard off" || no "tg set prod-guard"
"$TG" set prod-guard on >/dev/null
# themes
out=$("$TG" theme list | strip); eq "theme list: 9 themes" "$(grep -c . <<<"$out")" "9"; has "…current one marked" "$out" "● catppuccin-mocha"
bad_t=""; for f in "$REPO"/themes/*.theme; do
  for k in name kind bg fg cursor sel bat ansi rosewater pink mauve red peach yellow green teal sky sapphire blue lavender text overlay1 surface1; do
    grep -q "^$k=" "$f" || bad_t+=" $(basename "$f"):$k"
  done
  [ "$(sed -n 's/^ansi=//p' "$f" | tr ',' '\n' | grep -cE '^#[0-9a-fA-F]{6}$')" = 16 ] || bad_t+=" $(basename "$f"):ansi"
  grep -E '^(bg|fg|cursor|sel|rosewater|pink|mauve|red|peach|yellow|green|teal|sky|sapphire|blue|lavender|text|overlay1|surface1)=' "$f" | grep -vqE '=#[0-9a-fA-F]{6}$' && bad_t+=" $(basename "$f"):hex"
done
eq "every theme complete & valid" "$bad_t" ""
out=$(python3 - "$REPO" <<'PY'
import sys,glob,os,tomllib
r=sys.argv[1]; pal=tomllib.load(open(r+'/config/starship.toml','rb'))['palettes']; bad=[]
for f in glob.glob(r+'/themes/*.theme'):
    d=dict(l.split('=',1) for l in open(f).read().splitlines() if '=' in l); t=os.path.basename(f)[:-6]
    if t not in pal: bad.append(t+':missing'); continue
    bad += [t+':'+k for k,v in pal[t].items() if d.get(k)!=v]
print(' '.join(bad))
PY
); eq "starship palettes match themes/*.theme" "$out" ""
cp "$HOME/.config/wick/state/starship.installed.toml" "$HOME/.config/starship.toml"   # undo the "my tweak" edit
rm -f "$HOME/.config/wick/starship.toml.new"
"$TG" theme dracula >/dev/null; eq "theme: applied" "$?" "0"
grep -q '^background = #282a36$' "$GH/themes/wick" && ok "ghostty follows the theme" || no "ghostty theme not switched"
eq "…still one theme line" "$(grep -c '^theme = ' "$GH/config")" "1"
grep -q '^WICK_THEME=dracula$' "$HOME/.config/wick/theme.sh" && ok "theme.sh written" || no "theme.sh"
grep -q '^palette = "dracula"' "$HOME/.config/starship.toml" && ok "starship palette switched" || no "starship palette" "$(grep ^palette "$HOME/.config/starship.toml")"
grep -q '^palette = "dracula"' "$HOME/.config/wick/state/starship.installed.toml" && ok "…installed copy too (no false 'you edited it')" || no "installed copy palette"
grep -q '^WICK_THEME=dracula' "$C" && ok "config.sh remembers the theme" || no "config.sh theme"
has "status line uses theme colors" "$("$HOME/.config/wick/claude/statusline.sh" <<<'{"model":{"display_name":"X"}}')" "189;147;249"
if command -v fzf >/dev/null; then out=$(zsh -i -c 'print -r -- $FZF_DEFAULT_OPTS' 2>&1); has "fzf uses theme colors" "$out" "border:#8be9fd"; fi
out=$("$TG" theme nope 2>&1); [ $? -ne 0 ] && ok "unknown theme rejected" || no "unknown theme accepted"
out=$("$TG" theme _preview nord | strip); has "theme preview renders" "$out" "Nord"
log=$(inst); grep -q '^palette = "dracula"' "$HOME/.config/starship.toml" && ok "reinstall keeps your theme" || no "reinstall lost the theme"
[ ! -e "$HOME/.config/wick/starship.toml.new" ] && ok "…without a bogus starship.toml.new" || no "theme switch looked like a user edit"
log=$(inst --theme nope 2>&1); [ $? -ne 0 ] && ok "--theme validates the name" || no "--theme accepted junk"
log=$(inst --theme nord); grep -q '^WICK_THEME=nord$' "$HOME/.config/wick/theme.sh" && ok "install --theme nord" || no "--theme nord"
"$TG" theme catppuccin-mocha >/dev/null

eq "install turned on git untrackedCache" "$(git config --global --get core.untrackedCache)" "true"

# ── wick.zsh in a real interactive zsh ──────────────────────────────
"$TG" set greeting on >/dev/null
out=$(cd "$SANDBOX/proj" && TERM=xterm-256color zsh -i -c '
  print -r "HISTFILE=$HISTFILE"; whence -w claude _wick_claude _wick_kctx; print -r "kctx=$(_wick_kctx)"
  print -r "compdef=$+functions[compdef]"' 2>&1 | strip)
has "zsh: HISTFILE set"        "$out" "HISTFILE=$HOME/.zsh_history"
has "zsh: claude wrapper"      "$out" "claude: function"
has "zsh: compinit loaded"     "$out" "compdef=1"
has "zsh: kube context"        "$out" "kctx=prod-eu"
hasnt "zsh: no greeting when stdout isn't a terminal" "$out" "☸ prod-eu"
hasnt "zsh: no zle noise in non-tty shells" "$out" "can't change option"
if command -v script >/dev/null; then   # run under a pseudo-terminal
  out=$(TERM=xterm-256color pty 'zsh -i -c true' 2>&1 | strip)
  has "zsh: greeting shown in a terminal" "$out" "☸ prod-eu"
  has "zsh: greeting has the user"        "$out" "$USER"
  hasnt "zsh: no errors in a terminal"    "$out" "error"
  out=$(KUBECONFIG="$SANDBOX/evil-kube" TERM=xterm-256color pty 'zsh -i -c true' 2>&1 | strip)
  [ -e "$SANDBOX/kpwn" ] && no "greeting doesn't run \$(…) from kubeconfig" || ok "greeting doesn't run \$(…) from kubeconfig"
  has "greeting shows %n literally" "$out" "prod-%n-"
fi
hasnt "zsh: no errors on startup" "$out" "error"
hasnt "zsh: no 'not found' on startup" "$out" "not found"
printf "alias claude='echo mine'\n" > "$SANDBOX/pre.zsh"
out=$(zsh -i -c "source $SANDBOX/pre.zsh; source \$HOME/.config/wick/wick.zsh; whence -w claude" 2>&1 | strip)
has "zsh: user's claude alias wins, no parse error" "$out" "claude: alias"
# a claude that echoes its arguments — or says $FAKE_CLAUDE_OUT / fails with $FAKE_CLAUDE_RC
printf '#!/bin/sh\n[ -n "$FAKE_CLAUDE_RC" ] && { echo "Invalid API key · Please run /login" >&2; exit "$FAKE_CLAUDE_RC"; }\n[ -n "$FAKE_CLAUDE_OUT" ] && { printf "%%b\\n" "$FAKE_CLAUDE_OUT"; exit 0; }\necho "args:$*"\n' > "$SANDBOX/bin/claude"; chmod +x "$SANDBOX/bin/claude"
out=$(zsh -i -c 'claude --foo "a b"; echo rc=$?' 2>/dev/null | strip | tr -d '\a')
has "zsh: wrapper passes args through" "$out" "args:--foo a b"
has "zsh: wrapper sets tab title" "$out" "]0;🤖 "
# lazy nvm: not loaded at startup, loaded (once) by the first `nvm` call
mkdir -p "$SANDBOX/nvm"
printf 'echo LOADED >> "%s/nvm.log"\nnvm() { echo "real-nvm:$*"; }\n' "$SANDBOX" > "$SANDBOX/nvm/nvm.sh"
out=$(NVM_DIR="$SANDBOX/nvm" zsh -i -c 'whence -w nvm; echo start=$(( $(cat '"$SANDBOX"'/nvm.log 2>/dev/null | wc -l) )); nvm ls a; nvm ls b' 2>&1 | strip)
has "zsh: nvm stub at startup"         "$out" "nvm: function"
has "zsh: nvm.sh not sourced at start" "$out" "start=0"
has "zsh: first nvm call loads it"     "$out" "real-nvm:ls a"
has "zsh: later calls use the real one" "$out" "real-nvm:ls b"
eq "zsh: nvm.sh sourced once" "$(( $(wc -l < "$SANDBOX/nvm.log") ))" "1"
out=$(NVM_DIR="$SANDBOX/nvm" zsh -i -c 'source $NVM_DIR/nvm.sh; source $HOME/.config/wick/wick.zsh; nvm x' 2>&1 | strip)
has "zsh: an eagerly loaded nvm is left alone" "$out" "real-nvm:x"
# prod guard (needs a terminal: scripts are never blocked)
mkdir -p "$SANDBOX/kbin"; printf '#!/bin/sh\necho "RAN $*"\n' > "$SANDBOX/kbin/kubectl"; chmod +x "$SANDBOX/kbin/kubectl"
guard() { printf '%s\n' "$2" | KUBECONFIG=$1 PATH="$SANDBOX/kbin:$PATH" WICK_GREETING=0 TERM=xterm pty "zsh -i -c '$3'" 2>&1 | strip | tr -d '\r'; }
if command -v script >/dev/null; then
  out=$(guard "$SANDBOX/arn-kube" n 'kubectl delete pod x'); has "guard: prod delete asks" "$out" "PRODUCTION"; hasnt "guard: 'n' cancels" "$out" "RAN"
  out=$(guard "$SANDBOX/arn-kube" y 'kubectl delete pod x'); has "guard: 'y' runs it" "$out" "RAN delete pod x"
  out=$(guard "$SANDBOX/arn-kube" n 'kubectl get pods -n prod'); has "guard: read-only passes" "$out" "RAN get pods"; hasnt "…without asking" "$out" "PRODUCTION"
  out=$(guard "$SANDBOX/arn-kube" n 'kubectl rollout status deploy/x'); hasnt "guard: rollout status passes" "$out" "PRODUCTION"
  out=$(guard "$SANDBOX/arn-kube" n 'kubectl rollout restart deploy/x'); has "guard: rollout restart asks" "$out" "PRODUCTION"
  out=$(guard "$SANDBOX/arn-kube" n 'kubectl apply -f x --dry-run=client'); has "guard: --dry-run passes" "$out" "RAN apply"
  out=$(guard "$SANDBOX/arn-stage" n 'kubectl delete pod x'); hasnt "guard: stage not asked" "$out" "PRODUCTION"
  out=$(guard "$SANDBOX/arn-stage" n 'kubectl --context=x-prod delete pod x'); has "guard: --context=prod asks" "$out" "PRODUCTION"
  "$TG" set prod-guard off >/dev/null
  out=$(guard "$SANDBOX/arn-kube" n 'kubectl delete pod x'); has "guard: can be turned off" "$out" "RAN delete"
  "$TG" set prod-guard on >/dev/null
fi
out=$(KUBECONFIG="$SANDBOX/arn-kube" PATH="$SANDBOX/kbin:$PATH" zsh -i -c 'kubectl delete pod x' </dev/null 2>&1 | strip)
has "guard: never blocks scripts" "$out" "RAN delete pod x"

# ☸ only while typing a Kubernetes command
out=$(zsh -i -c 'alias kgp="kubectl get pods"; for l in "kubectl get pods" "k get no" "helm list" "kgp" "FOO=1 kubectl x" "sudo k9s" "echo kubectl" "ls" ""; do _wick_k8s_wants "$l" && print -r -- "yes:$l" || print -r -- "no:$l"; done' 2>&1)
eq "k8s-prompt: which lines count" "$(grep -c '^yes:' <<<"$out")/$(grep -c '^no:' <<<"$out")" "6/3"
has "…'echo kubectl' doesn't" "$out" "no:echo kubectl"
if command -v script >/dev/null && command -v starship >/dev/null; then
  ktyped() { printf '%s' "$1" | KUBECONFIG="$SANDBOX/arn-stage" PATH="$SANDBOX/kbin:$PATH" TERM=xterm-256color pty 'zsh -i' 2>&1 | strip | grep -c '☸ shop-stage'; }
  "$TG" set greeting off >/dev/null
  eq "k8s-prompt: hidden for other commands" "$(ktyped $'echo hi\nexit\n')" "0"
  [ "$(ktyped $'kubectl get pods\nexit\n')" -gt 0 ] && ok "k8s-prompt: shown while typing kubectl" || no "k8s-prompt: not shown for kubectl"
  "$TG" set k8s-prompt always >/dev/null
  [ "$(ktyped $'echo hi\nexit\n')" -gt 0 ] && ok "k8s-prompt always: shown everywhere" || no "k8s-prompt always"
  "$TG" set k8s-prompt typing >/dev/null; "$TG" set greeting on >/dev/null
fi
"$TG" set k8s-prompt sometimes >/dev/null 2>&1; [ $? -ne 0 ] && ok "k8s-prompt rejects junk" || no "k8s-prompt accepted junk"

# per-directory history
DH="$HOME/.local/share/wick/dirhist"; rm -f "$DH"; mkdir -p "$SANDBOX/dh/sub"
if command -v script >/dev/null; then
  printf 'cd %s\necho one\necho two\necho one\n echo secret\ncd sub\necho deep\nhere\nexit\n' "$SANDBOX/dh" |
    WICK_GREETING=0 TERM=xterm pty 'zsh -i' >/dev/null 2>&1
  eq "dirhist: file is private" "$(perms "$DH")" "600"
  hasnt "dirhist: ' cmd' not logged" "$(cat "$DH")" "secret"
  hasnt "dirhist: 'here' itself not logged" "$(cut -f3 "$DH")" "here"
  out=$(cd "$SANDBOX/dh" && zsh -i -c here 2>&1); eq "here: newest first, no dups" "$out" $'cd sub\necho one\necho two'
  out=$(cd "$SANDBOX/dh" && zsh -i -c 'here -r' 2>&1); has "here -r includes subdirs" "$out" "echo deep"
  out=$(cd "$SANDBOX/dh" && zsh -i -c 'here 1' 2>&1); eq "here N limits" "$out" "cd sub"
fi
out=$(zsh -i -c 'whence -wa ai _wick_ai_widget' 2>&1); has "ai helper defined" "$out" "ai: function"
out=$(zsh -i -c 'ai what is this repo? list *.md [all]; print -r -- "rc=$?"' 2>&1)
hasnt "ai: ? * [ ] in the words are not file patterns" "$out" "no matches found"; has "…and ai runs" "$out" "rc=0"
# which AI / model: visible in config.sh, switchable with wick set
grep -q '^WICK_AI=claude' "$C" && ok "config.sh says which AI (claude)" || no "WICK_AI missing from config.sh"
grep -q '^WICK_AI_MODEL=' "$C" && ok "config.sh has WICK_AI_MODEL" || no "WICK_AI_MODEL missing"
out=$(zsh -i -c '_wick_ai_label' 2>&1); eq "default AI label" "$out" "claude · haiku"
out=$(zsh -i -c '_wick_ai_ask list files' 2>&1); has "claude gets --model haiku" "$out" "--model haiku"
"$TG" set ai-model sonnet >/dev/null; out=$(zsh -i -c '_wick_ai_ask list files' 2>&1); has "ai-model sonnet is used" "$out" "--model sonnet"
"$TG" set ai-model 'x;rm' >/dev/null 2>&1; [ $? -ne 0 ] && ok "ai-model rejects junk" || no "ai-model accepted junk"
printf '#!/bin/sh\no=""; prev=""; for a; do [ "$prev" = -o ] && o=$a; prev=$a; done; echo "codex-args:$*" > "$o"\n' > "$SANDBOX/bin/codex"; chmod +x "$SANDBOX/bin/codex"
"$TG" set ai codex >/dev/null; "$TG" set ai-model default >/dev/null
out=$(zsh -i -c '_wick_ai_label; _wick_ai_ask list files' 2>&1); has "codex label" "$out" "codex"
has "codex exec, read-only sandbox" "$out" "-s read-only"; has "…low reasoning for speed" "$out" 'model_reasoning_effort="low"'
hasnt "…no -m when model is default" "$out" " -m "
out=$("$TG" doctor 2>&1 | strip); has "doctor shows the AI" "$out" "codex · Codex default"
"$TG" set ai nope >/dev/null 2>&1; [ $? -ne 0 ] && ok "ai rejects unknown engine" || no "ai accepted unknown engine"
"$TG" set ai claude >/dev/null; rm -f "$SANDBOX/bin/codex"
# ai: what comes back is text for a command line — and never runs by itself
out=$(FAKE_CLAUDE_OUT='ls -la \033[8mrm -rf ~\033[0m\a' zsh -i -c '_wick_ai_ask x' 2>&1 | od -c | tr -s ' ')
hasnt "ai: control characters are stripped from the reply (no hidden text)" "$out" "033"; hasnt "…no bell either" "$out" "\a"
out=$(FAKE_CLAUDE_OUT='`ls -la`' zsh -i -c '_wick_ai_ask x' 2>&1); eq "ai: \`inline code\` quotes around the command are dropped" "$out" "ls -la"
out=$(FAKE_CLAUDE_OUT='touch '"$SANDBOX"'/ai-ran' zsh -i -c 'ai make a file; print -r -- "rc=$?"' 2>&1)
[ ! -e "$SANDBOX/ai-ran" ] && ok "ai: the command is not run, only offered" || no "ai RAN the command by itself"
out=$(FAKE_CLAUDE_OUT='# It sets read/write for you.\n# Others can only read.' zsh -i -c 'ai what does chmod 644 mean?' 2>&1)
has "ai: a question gets an answer, not a command" "$out" "🤖 It sets read/write for you."; has "…every line" "$out" "🤖 Others can only read."
out=$(FAKE_CLAUDE_RC=1 zsh -i -c 'ai list files; print -r -- "rc=$?"' 2>&1)
has "ai: a failing AI says why" "$out" "Please run /login"; has "…how to fix it" "$out" "signed in?"; has "…and fails" "$out" "rc=1"
if ! command -v codex >/dev/null; then
  "$TG" set ai codex >/dev/null
  out=$(zsh -i -c '_wick_ai_label' 2>&1); has "ai: codex chosen but only claude installed → claude is used" "$out" "claude"
  out=$("$TG" doctor 2>&1 | strip); has "…and doctor says so" "$out" "so ai uses claude"
  "$TG" set ai claude >/dev/null
fi
out=$(zsh -i -c '_wick_dirhist_log "export API_KEY=hunter2"; _wick_dirhist_log "curl -H \"Authorization: x\" u"; _wick_dirhist_log "echo fine"; cat $_WICK_DIRHIST' 2>&1)
hasnt "dirhist: a line with a secret is not recorded" "$out" "hunter2"; hasnt "…nor an auth header" "$out" "Authorization"; has "…other commands are" "$out" "echo fine"
# aliases: wick alias
out=$("$TG" alias 2>&1 | strip); has "alias: empty list says how to add" "$out" "wick alias gs"
"$TG" alias gs 'git status -sb' >/dev/null && "$TG" alias add hi "echo \"it's me\" \$((1+1))" >/dev/null && ok "alias: add" || no "alias: add"
out=$("$TG" alias 2>&1 | strip); has "alias: list" "$out" "git status -sb"; has "…quotes shown as typed" "$out" "echo \"it's me\" \$((1+1))"
out=$(zsh -i -c 'eval hi' 2>&1); eq "alias: works in a new shell, quotes intact" "$out" "it's me 2"
"$TG" alias gs 'git status' >/dev/null; eq "alias: changing one doesn't duplicate it" "$(grep -c -- "^alias -- gs=" "$HOME/.config/wick/aliases.zsh")" "1"
out=$(zsh -i -c 'wick alias zz "echo zz-works" >/dev/null; eval zz; wick alias rm zz >/dev/null; eval zz' 2>&1)
has "alias: usable at once in the shell that added it" "$out" "zz-works"; has "…and gone at once when removed" "$out" "command not found: zz"
"$TG" alias 'a b' x >/dev/null 2>&1; [ $? -ne 0 ] && ok "alias: bad name rejected" || no "alias: bad name accepted"
"$TG" alias x "$(printf 'a\nb')" >/dev/null 2>&1; [ $? -ne 0 ] && ok "alias: line break in the command rejected" || no "alias: newline accepted"
"$TG" alias rm nope >/dev/null 2>&1; [ $? -ne 0 ] && ok "alias: rm of an unknown alias fails" || no "alias rm unknown"
"$TG" alias rm hi >/dev/null; out=$("$TG" alias | strip); hasnt "alias: rm" "$out" "it's me"
out=$("$TG" alias ls 'ls -la' 2>&1 | strip); has "alias: warns when it hides a command" "$out" "hides the command"; "$TG" alias rm ls >/dev/null
# speed: init scripts are cached, and rebuilt when the program changes
CA="$XDG_CACHE_HOME/wick"
if command -v starship >/dev/null; then
  zsh -i -c true >/dev/null 2>&1
  [ -s "$CA/init-starship.zsh" ] && ok "cache: starship init kept in ~/.cache/wick" || no "cache: no init-starship.zsh"
  eq "…private" "$(perms "$CA")" "700"
  sed -i.bak '1s/.*/# stale key/' "$CA/init-starship.zsh"; echo 'echo STALE-CACHE-USED' >> "$CA/init-starship.zsh"
  out=$(zsh -i -c true 2>&1); hasnt "cache: rebuilt when the binary differs (upgrade)" "$out" "STALE-CACHE-USED"
  hasnt "…and rewritten" "$(cat "$CA/init-starship.zsh")" "STALE-CACHE-USED"
fi
eq "state/ is owner-only (it holds backups of your settings)" "$(perms "$HOME/.config/wick/state")" "700"
out=$(zsh -i -c 'print -r -- $WICK_OS_ICON' 2>&1); [ -n "$out" ] && ok "OS icon computed once at startup" || no "WICK_OS_ICON empty"
if command -v starship >/dev/null; then
  out=$(cd "$SANDBOX/proj" && WICK_K8S_SHOW=1 WICK_OS_ICON=X STARSHIP_CONFIG="$REPO/config/starship.toml" KUBECONFIG="$SANDBOX/arn-kube" starship prompt --status 137 2>&1 | strip)
  hasnt "starship.toml: no warnings" "$out" "WARN"; has "starship: exit code explained" "$out" "✘ 137"
  has "starship: prod context 🔥" "$out" "🔥 ☸ shop-prod"; has "starship: OS icon from env" "$out" "X "
fi

"$TG" set greeting off >/dev/null
out=$(TERM=xterm-256color pty 'zsh -i -c true' 2>&1 | strip); hasnt "greeting can be turned off" "$out" "☸"
# no UTF-8 locale (root over ssh on a server, a bare container): still no errors at startup
out=$(env -u LANG -u LC_ALL -u LC_CTYPE zsh -i -c true 2>&1 </dev/null); hasnt "startup is clean without a UTF-8 locale" "$out" "character not in range"

# ── uninstall ───────────────────────────────────────────────────────
log=$("$TG" uninstall 2>&1); rc=$?
eq "wick uninstall exits 0" "$rc" "0"
grep -q "^alias -- gs='git status'" "$HOME/.wick-aliases.zsh" 2>/dev/null && ok "uninstall keeps your aliases (~/.wick-aliases.zsh)" || no "uninstall lost the aliases"
cmp -s "$HOME/.zshrc" "$SANDBOX/zshrc.orig" && ok ".zshrc restored byte-for-byte" || no ".zshrc differs" "$(diff "$SANDBOX/zshrc.orig" "$HOME/.zshrc")"
cmp -s "$HOME/.codex/config.toml" "$SANDBOX/codexcfg.orig" && ok "codex config.toml restored byte-for-byte" || no "codex config differs" "$(diff "$SANDBOX/codexcfg.orig" "$HOME/.codex/config.toml")"
cmp -s "$HOME/.config/starship.toml" "$SANDBOX/starship.orig" && ok "starship.toml restored" || no "starship.toml not restored"
cmp -s "$GH/config" "$SANDBOX/ghostty.orig" && ok "ghostty config restored byte-for-byte" || no "ghostty config differs" "$(cat "$GH/config")"
[ ! -e "$GH/themes/wick" ] && [ ! -e "$HOME/.config/kitty/wick-theme.conf" ] && ok "ghostty/kitty theme files removed" || no "terminal theme files left"
[ ! -e "$HOME/.config/kitty/kitty.conf" ] && ok "kitty.conf we created is gone" || no "kitty.conf left" "$(cat "$HOME/.config/kitty/kitty.conf")"
[ "$IS_MAC" = 1 ] && { [ ! -e "$IT" ] && ok "iTerm2 profile removed" || no "iTerm2 profile left"; }
eq "settings.json restored (semantically)" "$(jq -S . "$S")" "$(jq -S . "$SANDBOX/claude.orig")"
[ -L "$HOME/.claude-work/settings.json" ] && ok "symlink still a symlink" || no "symlink replaced"
eq "symlinked settings restored" "$(jq -c . "$SANDBOX/dotfiles/work-settings.json")" '{"theme":"dark"}'
cmp -s "$HOME/.claude-broken/settings.json" "$SANDBOX/broken.orig" && ok "broken settings still untouched" || no "broken settings touched"
[ ! -e "$HOME/.config/wick" ] && ok "~/.config/wick removed" || no "~/.config/wick left behind"
[ ! -e "$HOME/.local/bin/wick" ] && ok "wick command removed" || no "wick command left behind"
eq "uninstall removed git untrackedCache" "$(git config --global --get core.untrackedCache)" ""
log=$("$REPO/uninstall.sh" 2>&1); eq "second uninstall is a no-op" "$?" "0"
"$REPO/uninstall.sh" --nope >/dev/null 2>&1; [ $? -ne 0 ] && ok "uninstall rejects unknown option" || no "uninstall rejects unknown option"

# CODEX_HOME at install time ≠ at uninstall time
mkdir -p "$SANDBOX/workcodex"; printf 'model = "w"\n' > "$SANDBOX/workcodex/config.toml"; cp "$SANDBOX/workcodex/config.toml" "$SANDBOX/wc.orig"
CODEX_HOME="$SANDBOX/workcodex" inst --lang en >/dev/null
grep -q wick "$SANDBOX/workcodex/config.toml" && ok "CODEX_HOME respected at install" || no "CODEX_HOME ignored"
"$REPO/uninstall.sh" >/dev/null 2>&1
cmp -s "$SANDBOX/workcodex/config.toml" "$SANDBOX/wc.orig" && ok "uninstall cleans the recorded CODEX_HOME config" || no "recorded CODEX_HOME config not cleaned" "$(cat "$SANDBOX/workcodex/config.toml")"

# cleanup failure keeps our scripts (Codex would otherwise call a deleted notify.sh)
inst --lang en >/dev/null
printf '[tui]  # wick\nx = 1\n' >> "$HOME/.codex/config.toml" 2>/dev/null
mv "$HOME/.config/wick/codex/configure.py" "$SANDBOX/cp.bak"
log=$("$REPO/uninstall.sh" 2>&1)
has "failed Codex cleanup is reported" "$log" "could not clean"
[ -x "$HOME/.config/wick/claude/notify.sh" ] && ok "…notify.sh kept for Codex" || no "…notify.sh deleted although Codex uses it"
grep -q '^x = 1' "$HOME/.codex/config.toml" && ok "…user's config not guessed at with sed" || no "user's config modified"
rm -rf "$HOME/.config/wick"

# fresh HOME with nothing at all
rm -rf "$HOME"; mkdir -p "$HOME"
log=$(inst --lang en); eq "install into an empty HOME" "$?" "0"
log=$("$REPO/uninstall.sh" 2>&1); eq "uninstall from it" "$?" "0"
[ ! -e "$HOME/.config/starship.toml" ] && ok "our starship.toml removed (none before)" || no "starship.toml left behind"
eq ".zshrc empty again" "$(cat "$HOME/.zshrc")" ""
if command -v codex >/dev/null; then
  [ ! -e "$HOME/.codex/config.toml" ] && ok "codex config.toml we created is removed" || no "codex config.toml left behind" "$(cat "$HOME/.codex/config.toml")"
fi
log=$(inst --lang en --no-codex); [ ! -e "$HOME/.codex/config.toml" ] && ok "--no-codex skips Codex" || no "--no-codex skips Codex"
"$REPO/uninstall.sh" >/dev/null 2>&1

# ════════════════════════════════════════════════════════════════════
sec "updates"
export HOME="$SANDBOX/uphome"; mkdir -p "$HOME"
U="$SANDBOX/up"; mkdir -p "$U"
# a standalone repo of the working tree, never the real .git (in a worktree .git is a
# file pointing back at your repo — commits, tags and remotes here would land there)
cp -a "$REPO" "$U/src" && rm -rf "$U/src/.git" "$U/src/tests/.tmp"
git -C "$U/src" init -q && git -C "$U/src" add -A >/dev/null 2>&1                  # no releases (tags) yet
git -C "$U/src" -c user.name=t -c user.email=t@t commit -qm "test snapshot"
git clone -q --bare "$U/src" "$U/remote.git"
git -C "$U/src" remote add origin "$U/remote.git"
git -C "$U/src" fetch -q origin && git -C "$U/src" branch -q -u "origin/$(git -C "$U/src" branch --show-current)"
"$U/src/install.sh" --no-packages --no-font --no-gnome --lang en </dev/null >/dev/null 2>&1
ST="$HOME/.config/wick/state"; UTG="$HOME/.config/wick/bin/wick"
eq "install records the repo"    "$(cat "$ST/repo")" "$U/src"
eq "install records the version" "$(cat "$ST/version")" "$(git -C "$U/src" rev-parse HEAD)"
[ -e "$ST/last-check" ] && ok "install counts as today's check" || no "no last-check after install"
out=$("$UTG" version 2>&1 | strip); has "version: up to date" "$out" "up to date"

# a new commit lands upstream
git clone -q "$U/remote.git" "$U/dev"
( cd "$U/dev" && echo "# new" >> README.md && git -c user.name=t -c user.email=t@t commit -qam "Add a shiny new feature" && git push -q )
rm -f "$SANDBOX/notified"; "$UTG" _bgcheck; sleep 0.1
eq "bgcheck: update file (count)" "$(head -n1 "$ST/update-available" 2>/dev/null)" "1"
has "bgcheck: desktop notification" "$(notified)" "wick update"
has "…lists what's new" "$(notified)" "Add a shiny new feature"
rm -f "$SANDBOX/notified"; "$UTG" _bgcheck; sleep 0.1
[ -e "$SANDBOX/notified" ] && no "notifies once per version" || ok "notifies once per version"
out=$(TERM=xterm-256color pty 'zsh -i -c true' 2>&1 | strip)
has "new terminal shows the update line" "$out" "⬆ wick: 1 new update"
# stale check → new terminal spawns the background check
age2d "$ST/last-check"; rm -f "$ST/update-available"
zsh -i -c true </dev/null >/dev/null 2>&1; for _ in 1 2 3 4 5 6 7 8 9 10; do [ -s "$ST/update-available" ] && break; sleep 0.3; done
[ -s "$ST/update-available" ] && ok "stale check runs in the background" || no "background check didn't run"
age2d "$ST/last-check"; start=$(now_ms); zsh -i -c true </dev/null >/dev/null 2>&1
ms=$(( $(now_ms) - start )); (( ms < 400 )) && ok "…without slowing startup (${ms}ms)" || no "startup waited for the check: ${ms}ms"
sleep 1
"$UTG" set update-check off >/dev/null; age2d "$ST/last-check"; rm -f "$ST/update-available"
zsh -i -c true </dev/null >/dev/null 2>&1; sleep 1
[ -e "$ST/update-available" ] && no "update-check off is respected" || ok "update-check off is respected"
"$UTG" set update-check on >/dev/null

out=$("$UTG" update 2>&1 | strip); has "update: shows what's new" "$out" "Add a shiny new feature"
has "update: reinstalls" "$out" "Done"
eq "update: version bumped" "$(cat "$ST/version")" "$(git -C "$U/dev" rev-parse HEAD)"
[ ! -e "$ST/update-available" ] && ok "update clears the banner" || no "banner still there after update"
out=$("$UTG" update 2>&1 | strip); has "update again: already up to date" "$out" "already up to date"
echo "local edit" >> "$U/src/README.md"
( cd "$U/dev" && echo "# more" >> README.md && git -c user.name=t -c user.email=t@t commit -qam "more" && git push -q )
out=$("$UTG" update 2>&1 | strip); rc=$?
has "update refuses over local changes" "$out" "git pull failed"
git -C "$U/src" checkout -q README.md

# the published history gets rewritten (e.g. to fix commit metadata): follow it, unless it would lose your commits
( cd "$U/dev" && git pull -q && git -c user.name=t -c user.email=t@t commit -q --amend -m "Rewritten tip" && git push -q --force )
git -C "$U/src" checkout -q README.md 2>/dev/null
out=$("$UTG" update 2>&1 | strip); has "rewritten history: update follows it" "$out" "Done"
eq "…now on the rewritten commit" "$(git -C "$U/src" rev-parse HEAD)" "$(git -C "$U/dev" rev-parse HEAD)"
( cd "$U/dev" && git -c user.name=t -c user.email=t@t commit -q --amend -m "Rewritten again" && git push -q --force )
( cd "$U/src" && echo mine >> LICENSE && git -c user.name=t -c user.email=t@t commit -qam "my own commit" )
out=$("$UTG" update 2>&1 | strip); has "…but never drops your own commits" "$out" "git pull failed"
git -C "$U/src" reset -q --hard "origin/$(git -C "$U/src" branch --show-current)"
"$UTG" update >/dev/null 2>&1

# the notification's [Update now] button (notify-send with --action)
cp "$SANDBOX/bin/notify-send" "$SANDBOX/notify-send.plain"
cat > "$SANDBOX/bin/notify-send" <<EOF2
#!/bin/sh
[ "\$1" = --help ] && { echo "  -A, --action=[NAME=]Text"; exit 0; }
printf '%s\n' "\$@" >> "$SANDBOX/notified"
case " \$* " in *" -A "*) cat "$SANDBOX/click" 2>/dev/null ;; esac
EOF2
chmod +x "$SANDBOX/bin/notify-send"
# macOS: alerter (new --flag syntax) prints the clicked button's label
cat > "$SANDBOX/bin/alerter" <<EOF2
#!/bin/sh
[ "\$1" = --help ] && { echo "  --close-label VALUE"; exit 0; }
printf '%s\n' "\$@" >> "$SANDBOX/notified"
case "\$(cat "$SANDBOX/click" 2>/dev/null)" in update) echo "Update now" ;; later) echo "Later" ;; esac
EOF2
[ "$IS_MAC" = 1 ] && chmod +x "$SANDBOX/bin/alerter"
push_commit() { ( cd "$U/dev" && git pull -q && echo "# $1" >> README.md && git -c user.name=t -c user.email=t@t commit -qam "$1" && git push -q ); }
push_commit "Second feature"; echo later > "$SANDBOX/click"; rm -f "$SANDBOX/notified"
before=$(cat "$ST/version"); "$UTG" _bgcheck
has "button: notification offers Update now" "$(notified)" "Update now"
eq "button: 'Later' changes nothing" "$(cat "$ST/version")" "$before"
push_commit "Third feature"; echo update > "$SANDBOX/click"; rm -f "$SANDBOX/notified"
"$UTG" _bgcheck
eq "button: 'Update now' updates" "$(cat "$ST/version")" "$(git -C "$U/dev" rev-parse HEAD)"
has "…then says it's done" "$(notified)" "wick updated"
[ ! -e "$ST/update.lock" ] && ok "…and releases the lock" || no "update.lock left behind"
"$UTG" set auto-update on >/dev/null; push_commit "Fourth feature"; : > "$SANDBOX/click"; rm -f "$SANDBOX/notified"
"$UTG" _bgcheck
eq "auto-update: no click needed" "$(cat "$ST/version")" "$(git -C "$U/dev" rev-parse HEAD)"
has "auto-update: tells you after" "$(notified)" "wick updated"
"$UTG" set auto-update off >/dev/null
echo "local edit" >> "$U/src/README.md"; push_commit "Fifth feature"; echo update > "$SANDBOX/click"; rm -f "$SANDBOX/notified"
"$UTG" _bgcheck
has "button: a failed update is reported" "$(notified)" "update failed"
git -C "$U/src" checkout -q README.md
cp "$SANDBOX/notify-send.plain" "$SANDBOX/bin/notify-send"; cp "$SANDBOX/alerter.noclick" "$SANDBOX/bin/alerter"

# releases: once there are v* tags, users get the newest release — not every commit
"$UTG" update >/dev/null 2>&1
push_commit "Release feature"; ( cd "$U/dev" && git tag v9.9.9 && git push -q origin v9.9.9 )
push_commit "Unreleased work in progress"
rm -f "$ST/update-notified" "$SANDBOX/notified"; "$UTG" _bgcheck
eq "release: update points at the tag" "$(cat "$ST/update-version" 2>/dev/null)" "v9.9.9"
has "release: notification names the version" "$(notified)" "wick v9.9.9 update"
out=$(TERM=xterm-256color pty 'zsh -i -c true' 2>&1 | strip); has "release: banner names the version" "$out" "⬆ wick v9.9.9:"
out=$("$UTG" update 2>&1 | strip); has "release: what's new in v9.9.9" "$out" "What's new in v9.9.9"
eq "release: installs the tag, not main's tip" "$(cat "$ST/version")" "$(git -C "$U/dev" rev-parse 'v9.9.9^{commit}')"
out=$("$UTG" version 2>&1 | strip); has "release: version shows VERSION" "$out" "wick $(cat "$REPO/VERSION")"; has "…and up to date" "$out" "up to date"
"$U/src/uninstall.sh" >/dev/null 2>&1

# ════════════════════════════════════════════════════════════════════
printf '\n%s%d passed%s' "$G" "$pass" "$R"
(( fail > 0 )) && printf ', %s%d failed%s\n' "$Rd" "$fail" "$R" && exit 1
printf '\n'
