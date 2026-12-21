#!/usr/bin/env bash
# wick — Claude Code status line (Catppuccin Mocha)
# Claude Code pipes a JSON blob on stdin; we print one colored line.
# Runs on every refresh, so it is kept cheap: one jq call, one git call, no kubectl.
# Plain bash 3.2 (macOS) compatible: no \u escapes, no negative indexes, no assoc arrays.
[ -f "$HOME/.config/wick/config.sh" ] && . "$HOME/.config/wick/config.sh"

input=$(cat)

# ── data (single jq pass → shell variables) ─────────────────────────
eval "$(jq -r '
  def s: if . == null then "" else tostring end;
  def num: if type == "number" then floor | tostring else "" end;
  def epoch: if type == "number" then floor | tostring
             elif type == "string" then (try (sub("\\.[0-9]+"; "") | sub("(\\+00:?00)$"; "Z") | fromdateiso8601 | tostring) catch .)
             else "" end;
  @sh "model=\(.model.display_name | s)",
  @sh "effort=\(.effort | if type == "object" then .level else . end | s)",
  @sh "fast=\(.fast_mode | if type == "object" then .enabled else . end | s)",
  @sh "dir=\((.workspace.current_dir // .cwd) | s)",
  @sh "style=\(.output_style.name | s)",
  @sh "cost=\(.cost.total_cost_usd | s)",
  @sh "dur_ms=\(.cost.total_duration_ms | num)",
  @sh "added=\(.cost.total_lines_added | num)",
  @sh "removed=\(.cost.total_lines_removed | num)",
  @sh "ctx_pct=\(.context_window.used_percentage
        // (.context_window as $c
            | ($c.current_usage | if type == "object"
                 then (.input_tokens // 0) + (.cache_creation_input_tokens // 0) + (.cache_read_input_tokens // 0)
                 else null end) as $u
            | if $u != null and ($c.context_window_size // 0) > 0 then $u * 100 / $c.context_window_size else null end)
        | num)",
  @sh "h5=\(.rate_limits.five_hour.used_percentage | num)",
  @sh "h5_reset=\(.rate_limits.five_hour.resets_at | epoch)",
  @sh "d7=\(.rate_limits.seven_day.used_percentage | num)",
  @sh "d7_reset=\(.rate_limits.seven_day.resets_at | epoch)"
' <<<"$input" 2>/dev/null)"

# ── colors (from the active theme; no subshells — this runs on every refresh) ─
[ -f "$HOME/.config/wick/theme.sh" ] && . "$HOME/.config/wick/theme.sh"
rgb() { local x=${2#\#}; printf -v "$1" '\033[38;2;%d;%d;%dm' "0x${x:0:2}" "0x${x:2:2}" "0x${x:4:2}"; }
rgb MAUVE  "${WICK_C_mauve:-#cba6f7}";  rgb BLUE   "${WICK_C_blue:-#89b4fa}";     rgb PINK "${WICK_C_pink:-#f5c2e7}"
rgb GREEN  "${WICK_C_green:-#a6e3a1}";  rgb YELLOW "${WICK_C_yellow:-#f9e2af}";   rgb RED  "${WICK_C_red:-#f38ba8}"
rgb PEACH  "${WICK_C_peach:-#fab387}";  rgb SAPP   "${WICK_C_sapphire:-#74c7ec}"; rgb LAV  "${WICK_C_lavender:-#b4befe}"
rgb TEAL   "${WICK_C_teal:-#94e2d5}";   rgb DIM    "${WICK_C_overlay1:-#6c7086}"
R=$'\033[0m'; B=$'\033[1m'
SEP=" ${DIM}│${R} "
level() {  # $1=percent used → $LV = color (green <50, yellow <80, red)
  if   (( $1 < 50 )); then LV=$GREEN
  elif (( $1 < 80 )); then LV=$YELLOW
  else                     LV=$RED; fi
}

# Icons are followed by two spaces: in a font with full-size icons (wick's GNOME Terminal
# profile) an icon is wider than one cell and would touch the text after it.
# ── model · effort · fast · output style ────────────────────────────
out="${MAUVE}${B}"$'\xf3\xb0\x9a\xa9'"  ${model:-Claude}${R}"
if [ -n "$effort" ]; then
  case "$effort" in
    low)        e="○" ;;
    medium)     e="◐" ;;
    high)       e="●" ;;
    xhigh|max)  e="◉" ;;
    *)          e="◆" ;;
  esac
  out+=" ${LAV}${e} ${effort}${R}"
fi
[ "$fast" = "true" ] && out+=" ${YELLOW}${B}⚡fast${R}"
[ -n "$style" ] && [ "$style" != "default" ] && out+=" ${TEAL}✎ ${style}${R}"

# ── directory ───────────────────────────────────────────────────────
if [ -n "$dir" ]; then
  short=$dir
  [[ "$short" == "$HOME" || "$short" == "$HOME"/* ]] && short="~${short#"$HOME"}"
  IFS='/' read -ra parts <<<"$short"
  n=${#parts[@]}; (( n > 3 )) && short="…/${parts[n-2]}/${parts[n-1]}"
  out+="${SEP}${BLUE}"$'\xef\x81\xbc'"  ${short}${R}"
fi

# ── git: branch (or short sha) · ⇡ahead ⇣behind · ✎changed ──────────
if [ -n "$dir" ] && gs=$(git -C "$dir" --no-optional-locks status --porcelain=v2 --branch 2>/dev/null); then
  branch="" oid="" ahead=0 behind=0 dirty=0
  while IFS= read -r l; do
    case "$l" in
      "# branch.head "*) branch=${l#"# branch.head "} ;;
      "# branch.oid "*)  oid=${l#"# branch.oid "} ;;
      "# branch.ab "*)   read -r _ _ a b <<<"$l"; ahead=${a#+}; behind=${b#-} ;;
      "#"*) ;;
      *) dirty=$((dirty + 1)) ;;
    esac
  done <<<"$gs"
  if [ "$branch" = "(detached)" ]; then
    branch="➦ ${oid:0:7}"
  fi
  if [ -n "$branch" ]; then
    g="${PINK}"$'\xee\x82\xa0'" ${branch}"
    (( ahead > 0 ))  && g+=" ${SAPP}⇡${ahead}"
    (( behind > 0 )) && g+=" ${SAPP}⇣${behind}"
    (( dirty > 0 ))  && g+=" ${YELLOW}✎${dirty}"
    out+="${SEP}${g}${R}"
  fi
fi

# ── kubernetes context (read from kubeconfig — kubectl is too slow) ─
if [ "${WICK_SL_K8S:-1}" = 1 ]; then
  kctx=""
  IFS=':' read -ra kcfgs <<<"${KUBECONFIG:-$HOME/.kube/config}"
  for f in "${kcfgs[@]}"; do
    [ -f "$f" ] || continue
    kctx=$(sed -n 's/^current-context:[[:space:]]*//p' "$f" 2>/dev/null | head -n1 | tr -d "\"'[:cntrl:]")
    [ -n "$kctx" ] && break
  done
  if [ -n "$kctx" ]; then
    kname=${kctx##arn:aws*:cluster/}                # EKS ARN → cluster name
    shopt -s nocasematch
    if [[ "$kctx" =~ ${WICK_PROD_PATTERN:-prod|prd|production|live} ]]; then
      out+="${SEP}${RED}${B}🔥 ☸ ${kname}${R}"
    else
      out+="${SEP}${SAPP}☸ ${kname}${R}"
    fi
    shopt -u nocasematch
  fi
fi

# ── context window bar ──────────────────────────────────────────────
if [ -n "$ctx_pct" ]; then
  p=$ctx_pct; (( p > 100 )) && p=100; (( p < 0 )) && p=0
  filled=$(( (p + 9) / 10 )); bar=""
  for ((i=0; i<10; i++)); do if (( i < filled )); then bar+="▰"; else bar+="▱"; fi; done
  warn=""; (( p >= 90 )) && warn=" ⚠"
  level "$p"; out+="${SEP}${LV}${bar} ${p}%${warn}${R}"
fi

# ── lines changed ───────────────────────────────────────────────────
if (( ${added:-0} + ${removed:-0} > 0 )); then
  out+="${SEP}${GREEN}+${added:-0}${R} ${RED}-${removed:-0}${R}"
fi

# ── subscription limits: % used (5h session, 7 day) ─────────────────
lim() {  # $1=label $2=used% $3=reset (epoch seconds or ISO date) $4=date format
  [ -z "$2" ] && return
  local r="" when=""
  if [ -n "$3" ]; then
    if [[ "$3" =~ ^[0-9]+(\.[0-9]+)?$ ]]; then
      when=$(date -d "@${3%.*}" "+$4" 2>/dev/null || date -r "${3%.*}" "+$4" 2>/dev/null)
    else when=$(date -d "$3" "+$4" 2>/dev/null); fi     # other ISO forms: GNU date only
    [ -n "$when" ] && r=" ${DIM}↻${when}"
  fi
  level "$2"; out+="${SEP}${DIM}$1 ${LV}${B}${2}%${R}${r}${R}"
}
lim "5h" "$h5" "$h5_reset" "%H:%M"
lim "7d" "$d7" "$d7_reset" "%a %H:%M"

# ── estimated cost (API-equivalent, not a bill) & duration ──────────
if [ -n "$cost" ] && [ "${WICK_SL_COST:-1}" = 1 ] && c2=$(LC_ALL=C printf '%.2f' "$cost" 2>/dev/null); then
  out+="${SEP}${PEACH}≈\$${c2}${R}"
fi
if [ -n "$dur_ms" ]; then
  m=$(( dur_ms / 60000 ))
  if (( m >= 60 )); then t="$((m/60))h$((m%60))m"; else t="${m}m"; fi
  out+="${SEP}${DIM}"$'\xef\x90\xba'"  ${t}${R}"
fi

printf '%s' "$out"
