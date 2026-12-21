# ═════════════════════════ ✨ wick ═════════════════════════
# Sourced from ~/.zshrc. Settings live in ~/.config/wick/config.sh
[ -f "$HOME/.config/wick/config.sh" ] && source "$HOME/.config/wick/config.sh"
[ -f "$HOME/.config/wick/theme.sh" ]  && source "$HOME/.config/wick/theme.sh"   # wick theme
# macOS: Homebrew on PATH even if ~/.zprofile doesn't run `brew shellenv` (no fork)
if [[ $OSTYPE == darwin* ]]; then
  for _b in /opt/homebrew /usr/local; do
    [[ -x $_b/bin/brew ]] || continue
    (( ${path[(Ie)$_b/bin]} )) || path=($_b/bin $_b/sbin $path)
    export HOMEBREW_PREFIX=${HOMEBREW_PREFIX:-$_b}; break
  done
  unset _b
  export CLICOLOR=1          # colored BSD ls when eza isn't there
fi
(( ${path[(Ie)$HOME/.local/bin]} )) || path=($HOME/.local/bin $path)

# ── cached init scripts ─────────────────────────────────────────────
# starship, zoxide and fzf each print their zsh setup when asked, and asking
# costs 2–5 ms per program in every new terminal. The output only changes when
# the program does, so it is kept in ~/.cache/wick and read back (no fork). The
# first line records the binary's real path, modification time and size: after
# an upgrade they differ and the cache is rebuilt.
zmodload -F zsh/stat b:zstat 2>/dev/null
function _wick_init {   # $1 = program, the rest = the command that prints its zsh init
  # → REPLY = a file to source (the caller sources it, at top level like the eval it replaces)
  local bin=${commands[$1]:A} f=${XDG_CACHE_HOME:-$HOME/.cache}/wick/init-$1.zsh key first=""
  local -a st; shift
  zstat -A st -- $bin 2>/dev/null || return 1
  key="# $bin $st[10] $st[8]"                                   # real path, mtime, size
  [[ -r $f ]] && { IFS= read -r first < $f } 2>/dev/null
  if [[ $first != $key ]]; then
    local out; out=$("$@" 2>/dev/null) && [[ -n $out ]] || return 1
    ( umask 077; mkdir -p ${f:h} && print -r -- "$key"$'\n'"$out" >| $f.$$ && mv -f $f.$$ $f ) 2>/dev/null || return 1
  fi
  REPLY=$f
}

# ── oh-my-zsh extras (only if oh-my-zsh is present) ─────────────────
if (( $+functions[omz] )) && [[ -d "$ZSH/plugins" ]]; then
  for _p in sudo extract colored-man-pages kubectl; do
    [[ -f "$ZSH/plugins/$_p/$_p.plugin.zsh" ]] && source "$ZSH/plugins/$_p/$_p.plugin.zsh"
  done
  unset _p
fi

# ── modern replacements (each only if installed) ────────────────────
if (( $+commands[eza] )); then
  alias ls='eza --icons=auto --group-directories-first'
  alias ll='eza -lh --icons=auto --group-directories-first --git'
  alias la='eza -lah --icons=auto --group-directories-first --git'
  alias lt='eza --tree --level=2 --icons=auto'
fi
if (( $+commands[bat] )); then
  alias cat='bat --paging=never --style=plain'
  export BAT_THEME="${BAT_THEME:-${WICK_BAT_THEME:-TwoDark}}"
fi
(( $+commands[btop] )) && alias top='btop'
(( $+commands[fastfetch] )) && alias ff='fastfetch'
alias please='sudo $(fc -ln -1)'

# ── fzf: Ctrl+R history · Ctrl+T files · Alt+C cd ───────────────────
if (( $+commands[fzf] )); then
  (( $+commands[fd] )) && export FZF_DEFAULT_COMMAND='fd --type f --hidden --exclude .git' \
                       && export FZF_CTRL_T_COMMAND="$FZF_DEFAULT_COMMAND"
  export FZF_DEFAULT_OPTS="--height 50% --layout=reverse --border=rounded \
 --color=${WICK_FZF_COLORS:-bg+:#313244,spinner:#f5e0dc,hl:#f38ba8,fg:#cdd6f4,header:#f38ba8,info:#cba6f7,pointer:#f5e0dc,marker:#b4befe,fg+:#cdd6f4,prompt:#cba6f7,hl+:#f38ba8,border:#89b4fa}"
  (( $+commands[bat] )) && export FZF_CTRL_T_OPTS="--preview 'bat --color=always --style=numbers --line-range=:200 {}'"
  # key bindings need the line editor; skip them in `zsh -i -c` (e.g. Claude Code's shell snapshot)
  if [[ ! -o zle || ! -t 0 ]]; then
    :
  elif _wick_init fzf fzf --zsh; then
    source $REPLY
  elif _fzf_init=$(fzf --zsh 2>/dev/null) && [[ -n $_fzf_init ]]; then
    eval "$_fzf_init"
  else
    for _f in /usr/share/doc/fzf/examples/key-bindings.zsh /usr/share/doc/fzf/examples/completion.zsh; do
      [[ -f $_f ]] && source $_f
    done
  fi
  unset _f _fzf_init
fi

# ── zoxide: `z name` jumps to a frequently used dir ─────────────────
if (( $+commands[zoxide] )); then
  if _wick_init zoxide zoxide init zsh; then source $REPLY; else eval "$(zoxide init zsh)"; fi
fi

# ── nvm, lazily: loading nvm.sh costs ~300ms per new terminal ───────
# Only kicks in when ~/.zshrc does NOT source nvm.sh itself (remove those
# lines to get the speed-up). `nvm` loads on first use; if there's no other
# node on PATH, node/npm/npx load it too.
if ! (( $+functions[nvm] )) && [[ -s ${NVM_DIR:-$HOME/.nvm}/nvm.sh ]]; then
  export NVM_DIR=${NVM_DIR:-$HOME/.nvm}
  function _wick_nvm_load {
    unfunction nvm _wick_nvm_load 2>/dev/null
    (( _wick_nvm_stubs )) && unfunction node npm npx corepack 2>/dev/null
    unset _wick_nvm_stubs
    source "$NVM_DIR/nvm.sh"
    [[ -s $NVM_DIR/bash_completion ]] && source "$NVM_DIR/bash_completion"
    (( $+functions[nvm] ))
  }
  function nvm { _wick_nvm_load && nvm "$@" }
  if ! (( $+commands[node] )); then
    typeset -g _wick_nvm_stubs=1
    for _c in node npm npx corepack; do
      eval "function $_c { _wick_nvm_load && $_c \"\$@\" }"
    done
    unset _c
  fi
fi

# ── history ─────────────────────────────────────────────────────────
HISTFILE=${HISTFILE:-$HOME/.zsh_history}   # zsh saves nothing without it
HISTSIZE=100000; SAVEHIST=100000
setopt HIST_IGNORE_ALL_DUPS HIST_IGNORE_SPACE HIST_REDUCE_BLANKS SHARE_HISTORY EXTENDED_HISTORY

# ── completion (oh-my-zsh already runs compinit) ────────────────────
if ! (( $+functions[compdef] )); then
  # the full scan of every completion directory costs ~5 ms: do it once a day,
  # trust the dump in between (-C)
  () { local d="${XDG_CACHE_HOME:-$HOME/.cache}/zcompdump-$ZSH_VERSION"; local -a fresh=( $d(Nmh-24) )
       autoload -Uz compinit
       if (( $#fresh )); then compinit -C -d $d; else compinit -i -d $d; fi }
fi
zstyle ':completion:*' menu select
zstyle ':completion:*' matcher-list 'm:{a-zA-Z}={A-Za-z}'          # case-insensitive
zstyle ':completion:*' list-colors "${(s.:.)LS_COLORS}"
zstyle ':completion:*:descriptions' format "%F{${WICK_C_mauve:-#cba6f7}}── %d ──%f"

# ── keys: Ctrl+←/→ word jump, Home/End, Delete ──────────────────────
bindkey '^[[1;5C' forward-word;       bindkey '^[[1;5D' backward-word
bindkey '^[[H'    beginning-of-line;  bindkey '^[[F'    end-of-line
bindkey '^[OH'    beginning-of-line;  bindkey '^[OF'    end-of-line
bindkey '^[[3~'   delete-char

# ── autosuggestions / syntax highlighting (if not loaded already) ───
# (apt puts them in /usr/share, Homebrew in $HOMEBREW_PREFIX/share)
for _d in /usr/share ${HOMEBREW_PREFIX:+$HOMEBREW_PREFIX/share}; do
  if ! (( $+functions[_zsh_autosuggest_start] )) && [[ -f $_d/zsh-autosuggestions/zsh-autosuggestions.zsh ]]; then
    source $_d/zsh-autosuggestions/zsh-autosuggestions.zsh
  fi
  if [[ -z "$ZSH_HIGHLIGHT_VERSION" && -f $_d/zsh-syntax-highlighting/zsh-syntax-highlighting.zsh ]]; then
    source $_d/zsh-syntax-highlighting/zsh-syntax-highlighting.zsh
  fi
done
unset _d

# ── Claude Code: tab title = 🤖 project ─────────────────────────────
# Usage from your own wrappers:  _wick_claude <label> "$@"
function _wick_claude {
  local label=$1; shift
  local name=${PWD:t}; [[ $PWD == $HOME ]] && name="~"
  print -rn -- $'\e]0;'"🤖 ${name}${label:+ · $label}"$'\a'
  CLAUDE_CODE_DISABLE_TERMINAL_TITLE=1 command claude "$@"
  local rc=$?
  print -rn -- $'\e]0;'"${PWD/#$HOME/~}"$'\a'
  return $rc
}
# (an existing `alias claude=…` of yours wins — use _wick_claude in it if you like)
(( $+aliases[claude] )) || function claude { _wick_claude "" "$@" }

# ── current kube context, read straight from kubeconfig (kubectl is slow) ─
function _wick_kctx {
  setopt localoptions extendedglob
  local f; local -a m
  for f in ${(s.:.)${KUBECONFIG:-$HOME/.kube/config}}; do
    [[ -f $f ]] || continue
    m=( ${(M)${(f)"$(<$f)"}:#current-context:*} )                        # no fork
    f=${${m[1]-}#current-context:}
    f=${${f//[[:cntrl:]\"\']/}##[[:space:]]#}; f=${f%%[[:space:]]#}
    [[ -n $f ]] && { print -r -- $f; return }
  done
}

# "arn:aws:eks:us-east-1:123:cluster/shop-prod" → "shop-prod"
function _wick_kname { print -r -- ${1##arn:aws*:cluster/} }
: ${WICK_PROD_PATTERN:='prod|prd|production|live'}
function _wick_is_prod { [[ -n $1 && ${(L)1} =~ ($WICK_PROD_PATTERN) ]] }

# ── 🛡️ prod guard: mutating kubectl / helm on a prod context asks first ─
# (interactive shells only — scripts are never blocked; --dry-run skips it)
function _wick_guard {
  [[ ${WICK_PROD_GUARD:-1} == 1 && -t 0 && -t 2 ]] || return 0
  local tool=$1; shift
  local -a args=("$@") words; local a ctx="" kcfg="" skip=0 i
  for (( i = 1; i <= $#args; i++ )); do
    a=${args[i]}
    if (( skip )); then skip=0; continue; fi
    case $a in
      --dry-run|--dry-run=*) return 0 ;;
      --context=*|--kube-context=*) ctx=${a#*=} ;;
      --context|--kube-context) ctx=${args[i+1]}; skip=1 ;;
      --kubeconfig=*) kcfg=${a#*=} ;;
      --kubeconfig) kcfg=${args[i+1]}; skip=1 ;;
      -n|--namespace|-l|--selector|-o|--output|-f|--filename|-c|--container|-s|--server|--cluster|--user|--token|--as|--values|--set|--version|--timeout|--repo) skip=1 ;;
      -*) ;;
      *) words+=($a) ;;
    esac
  done
  local verb=${words[1]-} risky=0
  if [[ $tool == kubectl ]]; then
    case $verb in
      apply|create|delete|replace|patch|edit|scale|drain|cordon|uncordon|taint|label|annotate|set|expose|autoscale) risky=1 ;;
      rollout) [[ ${words[2]-} == (restart|undo|pause|resume) ]] && risky=1 ;;
    esac
  else
    [[ $verb == (install|upgrade|uninstall|delete|rollback) ]] && risky=1
  fi
  (( risky )) || return 0
  [[ -n $ctx ]] || ctx=$(KUBECONFIG=${kcfg:-$KUBECONFIG} _wick_kctx)
  _wick_is_prod "$ctx" || return 0
  print -nu2 -P "%F{${WICK_C_red:-#f38ba8}}%B🔥 PRODUCTION%b%f  %F{${WICK_C_sapphire:-#74c7ec}}☸ "
  print -nru2 -- "$(_wick_kname $ctx)"
  print -u2 -P "%f"
  print -ru2 -- "   $tool ${(j: :)${(@q-)args}}"
  local ans; read -r "ans?   continue? [y/N] " </dev/tty
  [[ $ans == (y|Y|yes|YES|კი|ki) ]] || { print -u2 -P "   %F{${WICK_C_overlay1:-#6c7086}}cancelled%f"; return 1 }
}
(( $+commands[kubectl] && ! $+functions[kubectl] )) && function kubectl { _wick_guard kubectl "$@" && command kubectl "$@" }
(( $+commands[helm] && ! $+functions[helm] ))       && function helm    { _wick_guard helm "$@" && command helm "$@" }

# ── 📍 here: what did I run in this directory? (Alt+R picks one) ─────
# Every command is logged with its directory (one print, no fork) to:
typeset -g _WICK_DIRHIST=${XDG_DATA_HOME:-$HOME/.local/share}/wick/dirhist
zmodload -F zsh/datetime p:EPOCHSECONDS b:strftime 2>/dev/null
if [[ ${WICK_DIRHIST:-1} == 1 ]]; then
  [[ -e $_WICK_DIRHIST ]] || { mkdir -p ${_WICK_DIRHIST:h} && ( umask 077; : >> $_WICK_DIRHIST ) } 2>/dev/null
  () { local -a big=( $_WICK_DIRHIST(N.Lk+4096) )      # > 4 MB → keep the newest 20k
       (( $#big )) && tail -n 20000 $_WICK_DIRHIST > $_WICK_DIRHIST.tmp && mv -f $_WICK_DIRHIST.tmp $_WICK_DIRHIST }
  function _wick_dirhist_log {
    setopt localoptions extendedglob
    [[ $1 == [[:space:]]* || -z ${1//[[:space:]]/} ]] && return   # " cmd" stays private, like history
    [[ $1 == (here|exit|clear|pwd)(| *) ]] && return                # noise
    # a secret typed on the command line stays out of this file
    [[ $1 == (#i)*(password|passwd|secret|token|api[-_]#key|authorization|bearer)* ]] && return
    print -r -- "${EPOCHSECONDS}"$'\t'"$PWD"$'\t'"${1//$'\n'/ }" >> $_WICK_DIRHIST 2>/dev/null
  }
  autoload -Uz add-zsh-hook && add-zsh-hook preexec _wick_dirhist_log
fi
# here [-r] [N]   newest first, no duplicates; -r includes subdirectories
function here {
  local rec=0 n=20; [[ $1 == -r ]] && { rec=1; shift }; [[ $1 == <-> ]] && n=$1
  [[ -s $_WICK_DIRHIST ]] || { print -u2 "no directory history yet"; return 1 }
  { if (( $+commands[tac] )); then tac $_WICK_DIRHIST; else tail -r $_WICK_DIRHIST; fi } | D=$PWD R=$rec awk -F'\t' '
    BEGIN { d = ENVIRON["D"]; r = ENVIRON["R"] }
    ($2 == d || (r == 1 && index($2, (d == "/" ? d : d "/")) == 1)) && !seen[$3]++ { print $3 }' | head -n $n
}
function _wick_here_widget {
  local pick
  if (( $+commands[fzf] )); then
    pick=$(here 200 2>/dev/null | fzf --height 40% --layout=reverse --border=rounded \
             --prompt "📍 ${PWD/#$HOME/~} ❯ " --query "$LBUFFER" --no-sort)
  else
    zle -M "$(here 10 2>&1)"; return
  fi
  [[ -n $pick ]] && BUFFER=$pick && CURSOR=$#BUFFER
  zle reset-prompt
}

# ── 🤖 ai: describe it in words → get the command on your prompt line ─
# `ai list the 10 biggest files here`  or type the words and press Alt+E.
# Nothing runs by itself: the command is put on the line for you to read first.
# A question no command answers ("ai what does chmod 644 mean?") is answered in
# a few lines instead. Uses the AI CLI you already have and are signed in to:
# WICK_AI=claude (default) | codex · WICK_AI_MODEL= (empty = haiku for Claude;
# your Codex default model for Codex, with low reasoning so it's quick).
# What is sent: your words, the OS and the current directory's path. No files.
function _wick_ai_engine {   # the AI you chose — or the other one when only that is installed
  local e=${WICK_AI:-claude} o=codex
  [[ $e == codex ]] && o=claude
  if (( $+commands[$e] )); then print -r -- $e
  elif (( $+commands[$o] )); then print -r -- $o
  else return 1; fi
}
function _wick_ai_label {
  local engine; engine=$(_wick_ai_engine) || engine=${WICK_AI:-claude}
  if [[ $engine == codex ]]; then print -r -- "codex${WICK_AI_MODEL:+ · $WICK_AI_MODEL}"
  else print -r -- "claude · ${WICK_AI_MODEL:-haiku}"; fi
}
function _wick_ai_setup {    # no AI CLI here: say how to get one
  print -u2 -- "ai needs Claude Code or Codex (either one). Install it, run it once to sign in, done:"
  print -u2 -- "  Claude Code   curl -fsSL https://claude.ai/install.sh | bash     then: claude"
  print -u2 -- "  Codex         npm install -g @openai/codex                       then: codex"
  print -u2 -- "Pick which one ai uses:  wick set ai claude|codex   ·   check: wick doctor"
}
function _wick_ai_ask {
  setopt localoptions extendedglob
  local engine; engine=$(_wick_ai_engine) || { _wick_ai_setup; return 1 }
  local sys="You turn a request into ONE shell command for zsh on ${OSTYPE} (cwd: ${PWD}). \
Reply with ONLY the command — no explanation, no markdown, no code fences. \
The request may be in any language. Prefer safe, read-only forms when it is ambiguous. \
If the request is a question that no command can answer, reply instead with a short answer \
of at most 4 lines, every line starting with '# '."
  local out err rc=0 tmp; local -a el; tmp=$(mktemp) || return 1
  if [[ $engine == codex ]]; then
    codex exec --skip-git-repo-check --ephemeral -s read-only --color never \
      -c model_reasoning_effort='"low"' ${WICK_AI_MODEL:+-m "$WICK_AI_MODEL"} -o "$tmp" \
      "$sys"$'\n\nRequest: '"$*" >/dev/null 2>"$tmp.err" </dev/null || rc=$?
    out=$(<$tmp)
  else
    out=$(WICK_QUIET=1 CLAUDE_CODE_DISABLE_TERMINAL_TITLE=1 command claude -p --model "${WICK_AI_MODEL:-haiku}" \
            --tools "" --no-session-persistence --system-prompt "$sys" "$*" 2>"$tmp.err" </dev/null) || rc=$?
  fi
  el=( ${(f)"$(<$tmp.err)"} ); err=${el[-1]-}; rm -f "$tmp" "$tmp.err"
  out=${(F)${(f)out}:#\`\`\`*}                      # drop ``` fence lines
  # the reply goes onto your command line: no control characters (escape codes
  # could hide part of a command), no blank edges
  out=${(F)${(f)out}//[[:cntrl:]]/}
  out=${${out##[[:space:]]#}%%[[:space:]]#}
  [[ $out == \`*\` && $out != *$'\n'* ]] && out=${${out#\`}%\`}   # `one command` in inline-code quotes
  if [[ -z $out ]]; then
    err=${err//[[:cntrl:]]/}
    print -u2 -- "ai: no answer from $engine${err:+ — $err}"
    print -u2 -- "    is it signed in? run \`$engine\` once · other AI: wick set ai claude|codex"
    return 1
  fi
  print -r -- "$out"
}
function _wick_ai_is_answer {   # every line starts with "#": words for you, not a command
  local l; for l in "${(@f)1}"; do [[ $l == \#* ]] || return 1; done
}
function ai {
  [[ $# -gt 0 ]] || { print -u2 "usage: ai <what you want to do>     e.g.  ai find files bigger than 100 MB"; return 1 }
  print -nu2 -P "%F{${WICK_C_overlay1:-#6c7086}}🤖 ${$(_wick_ai_label)//\%/%%} thinking…%f\r"
  local cmd rc; cmd=$(_wick_ai_ask "$@" 2>&1); rc=$?; print -nu2 $'\e[2K'
  if (( rc )); then print -ru2 -- "$cmd"; return 1; fi
  if _wick_ai_is_answer "$cmd"; then
    local l; for l in "${(@f)cmd}"; do print -r -- "🤖 ${${l#\#}# }"; done
  else
    print -z -- "$cmd"                               # lands on your next prompt line; Enter runs it
  fi
}
# plain words often hold ? * [ ] — don't let zsh treat them as file patterns
# ("ai what is this?" would otherwise fail with "no matches found")
alias ai='noglob ai'
function _wick_ai_widget {
  [[ -n ${BUFFER//[[:space:]]/} ]] || return
  zle -M "🤖 $(_wick_ai_label) thinking…"; zle -R
  local cmd; cmd=$(_wick_ai_ask "$BUFFER" 2>&1)
  if (( $? )); then zle -M "$cmd"
  elif _wick_ai_is_answer "$cmd"; then zle -M "🤖 ${cmd//$'\n'\# /$'\n'   }"
  else BUFFER=$cmd; CURSOR=$#BUFFER; zle -M ""; fi
}
if [[ -o zle ]]; then
  zle -N _wick_here_widget; bindkey '^[r' _wick_here_widget   # Alt+R
  zle -N _wick_ai_widget;   bindkey '^[e' _wick_ai_widget     # Alt+E
fi

# ── ☸ in the prompt only while you type a Kubernetes command ────────
# The kube context is global (kubectl uses it from any directory), so instead of
# showing it everywhere, the prompt redraws with ☸ as soon as the line starts
# with kubectl / helm / k9s … or an alias for one. WICK_K8S_PROMPT=always: always.
typeset -ga WICK_K8S_CMDS=(kubectl k helm k9s kubectx kubens stern kustomize oc flux argocd)
if [[ ${WICK_K8S_PROMPT:-typing} == always ]]; then
  export WICK_K8S_SHOW=1
else
  unset WICK_K8S_SHOW
  function _wick_k8s_wants {   # is the first command word a Kubernetes tool?
    local -a w=(${(z)1}); local c
    while (( $#w )) && [[ $w[1] == (*=*|sudo|command|noglob|time|env) ]]; do shift w; done
    c=${w[1]-}; [[ -n $c ]] || return 1
    (( ${WICK_K8S_CMDS[(Ie)$c]} )) && return 0
    [[ -n ${aliases[$c]-} ]] && (( ${WICK_K8S_CMDS[(Ie)${${(z)aliases[$c]}[1]}]} ))
  }
  function _wick_k8s_watch {
    local want=0; _wick_k8s_wants "$BUFFER" && want=1
    if (( want != ${+WICK_K8S_SHOW} )); then
      if (( want )); then export WICK_K8S_SHOW=1; else unset WICK_K8S_SHOW; fi
      zle reset-prompt
    fi
  }
  function _wick_k8s_reset { unset WICK_K8S_SHOW }   # every new prompt starts without ☸
  if [[ -o zle ]]; then
    autoload -Uz add-zle-hook-widget add-zsh-hook
    add-zle-hook-widget line-pre-redraw _wick_k8s_watch
    add-zsh-hook precmd _wick_k8s_reset
  fi
fi

# ── your aliases: `wick alias gs 'git status'` · wick alias · wick alias rm gs ─
# Kept in ~/.config/wick/aliases.zsh (yours: survives updates, edit it freely).
[[ -r $HOME/.config/wick/aliases.zsh ]] && source $HOME/.config/wick/aliases.zsh
# `wick alias …` rewrites that file; this makes the change count in this shell too
function wick {
  command wick "$@"; local rc=$?
  if [[ ${1-} == alias && $rc == 0 ]]; then
    [[ ${2-} == (rm|remove) ]] && (( $# > 2 )) && unalias -- "${@:3}" 2>/dev/null
    [[ -r $HOME/.config/wick/aliases.zsh ]] && source $HOME/.config/wick/aliases.zsh
  fi
  return $rc
}

# ── prompt ──────────────────────────────────────────────────────────
# OS icon worked out once here, so starship doesn't read /etc/os-release on every prompt
if [[ -z $WICK_OS_ICON ]]; then
  () { local id=""; [[ -r /etc/os-release ]] && id=${${${(M)${(f)"$(</etc/os-release)"}:#ID=*}#ID=}//\"/}
    case $OSTYPE:$id in
      darwin*)        WICK_OS_ICON=$'\xef\x85\xb9' ;;
      *:ubuntu)       WICK_OS_ICON=$'\xef\x8c\x9b' ;;
      *:debian)       WICK_OS_ICON=$'\xef\x8c\x86' ;;
      *:fedora)       WICK_OS_ICON=$'\xef\x8c\x8a' ;;
      *:arch)         WICK_OS_ICON=$'\xef\x8c\x83' ;;
      *:linuxmint)    WICK_OS_ICON=$'\xef\x8c\x8e' ;;
      *:pop)          WICK_OS_ICON=$'\xef\x8c\xaa' ;;
      *)              WICK_OS_ICON=$'\xef\x85\xbc' ;;
    esac }
  export WICK_OS_ICON
fi
export WICK_PROD_PATTERN
if (( $+commands[starship] )); then
  if _wick_init starship starship init zsh --print-full-init; then source $REPLY; else eval "$(starship init zsh)"; fi
fi

# ── one-line greeting (disable: WICK_GREETING=0 in config.sh) ───────
if [[ -o interactive && -t 1 && "${WICK_GREETING:-1}" == 1 && -z "$TMUX" && "$TERM_PROGRAM" != "vscode" ]]; then
  () {
    local h hm g k8s
    strftime -s h %H $EPOCHSECONDS 2>/dev/null || h=$(date +%H)
    strftime -s hm %H:%M $EPOCHSECONDS 2>/dev/null || hm=$(date +%H:%M)
    h=$(( 10#$h ))
    if [[ "$WICK_LANG" == ka ]]; then
      if   (( h < 12 )); then g="☀️  დილა მშვიდობისა"
      elif (( h < 18 )); then g="🌤️  გამარჯობა"
      else                    g="🌙 საღამო მშვიდობისა"; fi
    else
      if   (( h < 12 )); then g="☀️  Good morning"
      elif (( h < 18 )); then g="🌤️  Good afternoon"
      else                    g="🌙 Good evening"; fi
    fi
    local line="%F{${WICK_C_mauve:-#cba6f7}}${g}, %B${${USER:-$USERNAME}//\%/%%}%b%f  %F{${WICK_C_overlay1:-#6c7086}}·%f  %F{${WICK_C_blue:-#89b4fa}}${hm}%f"
    k8s=$(_wick_kctx)
    print -nP "$line"
    # the context name comes from kubeconfig: print it raw (no %-escapes, no $(…) via PROMPT_SUBST)
    if [[ -n $k8s ]]; then
      if _wick_is_prod $k8s; then print -nP "  %F{${WICK_C_overlay1:-#6c7086}}·%f  %F{${WICK_C_red:-#f38ba8}}%B🔥 ☸ "
      else print -nP "  %F{${WICK_C_overlay1:-#6c7086}}·%f  %F{${WICK_C_sapphire:-#74c7ec}}☸ "; fi
      print -rn -- "$(_wick_kname $k8s)"; print -nP "%b%f"
    fi
    print
  }
fi

# ── ⬆ updates: checked once a day in the background (WICK_UPDATE_CHECK=0 to stop) ─
# Startup cost: one file-time lookup. The check itself (git fetch) runs detached.
if [[ -o interactive && ${WICK_UPDATE_CHECK:-1} == 1 && -f $HOME/.config/wick/state/repo ]]; then
  () {
    local st=$HOME/.config/wick/state tg=$HOME/.config/wick/bin/wick
    local -a fresh=( $st/last-check(Nmh-24) )
    (( $#fresh )) || [[ ! -x $tg ]] || { $tg _bgcheck >/dev/null 2>&1 </dev/null &! }
    if [[ -t 1 && -s $st/update-available ]]; then
      local -a l=("${(@f)$(<$st/update-available)}"); local n=$l[1] v=""
      [[ $n == <-> ]] || return
      [[ -s $st/update-version ]] && { l=("${(@f)$(<$st/update-version)}"); v=$l[1] }
      [[ $v =~ '^v[0-9][0-9.]*$' ]] || v=""
      if [[ $WICK_LANG == ka ]]; then
        print -P "%F{${WICK_C_yellow:-#f9e2af}}⬆ wick${v:+ $v}:%f $n ახალი განახლება — %F{${WICK_C_green:-#a6e3a1}}wick update%f"
      else
        print -P "%F{${WICK_C_yellow:-#f9e2af}}⬆ wick${v:+ $v}:%f $n new update(s) — run %F{${WICK_C_green:-#a6e3a1}}wick update%f"
      fi
    fi
  }
fi
