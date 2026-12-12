# ==============================================================================
#  CyberPunk++ :: native oh-my-zsh port of the CyberPunk++ (Neon Grid) Oh My Posh theme
# ------------------------------------------------------------------------------
#  Requirements : zsh 5.7+ (24-bit %F{#rrggbb} colors), a Nerd Font, a truecolor
#                 terminal (iTerm2, WezTerm, Kitty, Alacritty, Windows Terminal...)
#  Platforms    : macOS and Linux (CPU, RAM and battery probes for both)
#  Install      : copy to $ZSH_CUSTOM/themes/cyberpunkplusplus.zsh-theme
#                 then set ZSH_THEME="cyberpunkplusplus" in ~/.zshrc
# ==============================================================================

zmodload zsh/datetime 2>/dev/null        # $EPOCHREALTIME / $EPOCHSECONDS
autoload -Uz add-zsh-hook
setopt prompt_subst

# ------------------------------------------------------------------ tunables
# Override any of these in ~/.zshrc BEFORE the "source $ZSH/oh-my-zsh.sh" line.
: ${CP_PATH_MAX_DEPTH:=4}                      # folders shown before collapsing to ..
: ${CP_TIME_FORMAT:='%a %d %b %H:%M:%S'}       # strftime format for the clock chip
: ${CP_RAM_ALERT:=85}                          # RAM % that turns the sysinfo chip pink
: ${CP_BATTERY_CACHE:=60}                      # seconds between battery probes
: ${CP_SET_TITLE:=true}                        # window title: user@host :: folder
: ${CP_RIGHT_MARGIN:=1}                        # spare columns at the right edge (raise if chips wrap)

# ------------------------------------------------------------------ palette
typeset -gA CP_C
CP_C=(
  void   '#0d0221'   grid   '#3a1c5c'   chrome '#d1f7ff'
  pink   '#ff2a6d'   cyan   '#05d9e8'   yellow '#f9f002'
  purple '#b026ff'   green  '#00ff9f'   orange '#ff6c11'
)

# ------------------------------------------------------------------ glyphs
typeset -g CP_SEP=$'\xee\x82\xbc'       # slanted powerline separator (left side, chip ends)
typeset -g CP_LEAD=$'\xee\x82\xba'      # slanted leading diamond (chip starts)
typeset -g CP_PATHSEP=$'\xee\x82\xbb'   # thin slanted path separator
typeset -g CP_TOP=$'\xe2\x95\xad\xe2\x94\x80' CP_BOT=$'\xe2\x95\xb0\xe2\x94\x80' CP_ARROW=$'\xe2\x9d\xaf\xe2\x9d\xaf'
typeset -g CP_FILL=$'\xe2\x94\x80'

# ------------------------------------------------------------------ state
typeset -g  CP_CMD_START='' CP_EXEC='0ms' CP_PROMPT=''
typeset -gi CP_EXIT=0 CP_CPU_PREV_TOTAL=0 CP_CPU_PREV_IDLE=0 CP_BAT_TS=0 CP_BAT_PCT=-1
typeset -g  CP_CPU='' CP_RAM='' CP_BAT_STATE='' CP_OS_ICON='' CP_GIT='' CP_GIT_BG=''
typeset -g  CP_NCPU='' CP_MEMSIZE=''

# ==============================================================================
#  Helpers
# ==============================================================================

# Escape % so dynamic text (paths, branch names) can't inject prompt sequences
_cp_esc() { REPLY=${1//\%/%%} }

# Visible width of a prompt string: expand it exactly as zsh will (so %D{..}, %n,
# %m and friends become real text), then strip the resulting SGR color sequences.
# Stripping %-codes BEFORE expansion is wrong: the %b and %S inside the clock's
# strftime format look like bold/standout codes and would be deleted from the count.
_cp_width() {
  setopt localoptions extendedglob
  local s=${(%)1}
  s=${s//$'\e'\[[0-9;:]#m/}
  REPLY=${#s}
}

# austin-style durations: 734ms | 1.834s | 3m 2.1s | 4h 3m 2.1s
_cp_fmt_ms() {
  local -i ms=$1
  if (( ms < 1000 )); then REPLY="${ms}ms"; return; fi
  local -i h=$(( ms / 3600000 )) m=$(( (ms % 3600000) / 60000 ))
  local sf
  printf -v sf '%.3f' $(( (ms % 60000) / 1000.0 ))
  while [[ $sf == *.*0 ]]; do sf=${sf%0}; done
  sf=${sf%.}
  REPLY=''
  (( h ))      && REPLY+="${h}h "
  (( h || m )) && REPLY+="${m}m "
  REPLY+="${sf}s"
}

# ==============================================================================
#  Probes
# ==============================================================================

_cp_os_icon() {
  if [[ $OSTYPE == darwin* ]]; then CP_OS_ICON=$'\xef\x85\xb9'; return; fi
  local id=''
  [[ -r /etc/os-release ]] && id=${${(M)${(f)"$(</etc/os-release)"}:#ID=*}#ID=}
  id=${id//\"/}
  case $id in
    ubuntu)              CP_OS_ICON=$'\xef\x8c\x9b' ;;
    debian)              CP_OS_ICON=$'\xef\x8c\x86' ;;
    fedora)              CP_OS_ICON=$'\xef\x8c\x8a' ;;
    arch)                CP_OS_ICON=$'\xef\x8c\x83' ;;
    rhel|centos|rocky)   CP_OS_ICON=$'\xef\x8c\x96' ;;
    *)                   CP_OS_ICON=$'\xef\x85\xbc' ;;
  esac
}

# CPU %. Linux: delta of /proc/stat since the previous prompt (true "average since
# last prompt", same semantics as the Windows PerformanceCounter version).
# macOS: summed per-process %CPU from ps, normalized by core count.
_cp_cpu() {
  if [[ -r /proc/stat ]]; then
    local line; read -r line < /proc/stat
    local -a v=(${=line}); v=(${v[2,9]})
    local -i total=0 idle=$(( v[4] + v[5] )) x
    for x in $v; do (( total += x )); done
    local -i dt=$(( total - CP_CPU_PREV_TOTAL )) di=$(( idle - CP_CPU_PREV_IDLE ))
    if (( CP_CPU_PREV_TOTAL > 0 && dt > 0 )); then
      CP_CPU=$(( (100 * (dt - di)) / dt ))
    else
      CP_CPU=0
    fi
    CP_CPU_PREV_TOTAL=$total CP_CPU_PREV_IDLE=$idle
  elif [[ $OSTYPE == darwin* ]]; then
    [[ -z $CP_NCPU ]] && CP_NCPU=$(sysctl -n hw.ncpu 2>/dev/null)
    CP_CPU=$(ps -A -o %cpu= 2>/dev/null | awk -v n=${CP_NCPU:-1} '{s+=$1} END {v=s/n; if (v>100) v=100; printf "%d", v}')
  fi
}

# RAM %. Linux: (MemTotal - MemAvailable) / MemTotal.
# macOS: (active + wired + compressed) / physical, close to Activity Monitor's "Memory Used".
_cp_ram() {
  if [[ -r /proc/meminfo ]]; then
    CP_RAM=$(awk '/^MemTotal:/{t=$2} /^MemAvailable:/{a=$2} END {if (t) printf "%d", (t-a)*100/t}' /proc/meminfo)
  elif [[ $OSTYPE == darwin* ]]; then
    [[ -z $CP_MEMSIZE ]] && CP_MEMSIZE=$(sysctl -n hw.memsize 2>/dev/null)
    CP_RAM=$(vm_stat 2>/dev/null | awk -v total=${CP_MEMSIZE:-1} '
      /page size of/                 { ps=$8 }
      /^Pages active:/               { a=$3 }
      /^Pages wired down:/           { w=$4 }
      /^Pages occupied by compressor:/ { c=$5 }
      END { printf "%d", (a+w+c)*ps*100/total }')
  fi
}

# Battery (cached). Sets CP_BAT_PCT (-1 = no battery) and CP_BAT_STATE.
_cp_battery() {
  (( EPOCHSECONDS - CP_BAT_TS < CP_BATTERY_CACHE )) && return
  CP_BAT_TS=$EPOCHSECONDS CP_BAT_PCT=-1 CP_BAT_STATE=''
  if [[ $OSTYPE == darwin* ]]; then
    local out=$(pmset -g batt 2>/dev/null)
    if [[ $out == *InternalBattery* && $out =~ '([0-9]+)%; ([^;]+);' ]]; then
      CP_BAT_PCT=$match[1]
      case $match[2] in
        charging|'finishing charge') CP_BAT_STATE=charging ;;
        discharging)                 CP_BAT_STATE=discharging ;;
        charged)                     CP_BAT_STATE=full ;;
        *)                           CP_BAT_STATE=ac ;;
      esac
    fi
  else
    local b
    for b in /sys/class/power_supply/BAT*(N); do
      [[ -r $b/capacity ]] || continue
      CP_BAT_PCT=$(<$b/capacity)
      case $(<$b/status) in
        Charging)       CP_BAT_STATE=charging ;;
        Discharging)    CP_BAT_STATE=discharging ;;
        Full)           CP_BAT_STATE=full ;;
        *)              CP_BAT_STATE=ac ;;
      esac
      break
    done
  fi
}

# Git: one status call (porcelain v2) plus cheap lookups for stash and remote.
_cp_git() {
  CP_GIT='' CP_GIT_BG=''
  local gd
  gd=$(git rev-parse --git-dir 2>/dev/null) || return

  local out
  out=$(git --no-optional-locks status --porcelain=v2 --branch 2>/dev/null) || return

  local line head='' oid='' upstream='' ab='' X Y
  local -i ahead=0 behind=0 sa=0 sm=0 sd=0 wa=0 wm=0 wd=0 wu=0 un=0
  for line in ${(f)out}; do
    case $line in
      '# branch.oid '*)      oid=${line#'# branch.oid '} ;;
      '# branch.head '*)     head=${line#'# branch.head '} ;;
      '# branch.upstream '*) upstream=${line#'# branch.upstream '} ;;
      '# branch.ab '*)       ab=${line#'# branch.ab '}
                             ahead=${${ab%% *}#+}
                             behind=${${ab##* }#-} ;;
      '1 '*|'2 '*)
        X=${line[3]} Y=${line[4]}
        case $X in A) (( sa++ )) ;; M|T|R|C) (( sm++ )) ;; D) (( sd++ )) ;; esac
        case $Y in A) (( wa++ )) ;; M|T)     (( wm++ )) ;; D) (( wd++ )) ;; esac ;;
      'u '*) (( un++ )) ;;
      '? '*) (( wu++ )) ;;
    esac
  done

  # HEAD context: rebase / merge / cherry-pick / revert / detached / branch
  local headtxt
  _cp_esc "$head"; local safe_head=$REPLY
  if   [[ -d $gd/rebase-merge || -d $gd/rebase-apply ]]; then headtxt=$'\xee\x9c\xa8 '"$safe_head"
  elif [[ -f $gd/MERGE_HEAD ]];       then headtxt=$'\xee\x9c\xa7 '"$safe_head"
  elif [[ -f $gd/CHERRY_PICK_HEAD ]]; then headtxt=$'\xee\x8a\x9b '"$safe_head"
  elif [[ -f $gd/REVERT_HEAD ]];      then headtxt=$'\xef\x83\xa2 '"$safe_head"
  elif [[ $head == '(detached)' ]];   then headtxt=$'\xef\x90\x97 '"${oid[1,7]}"
  else                                     headtxt=$'\xee\x9c\xa5 '"$safe_head"
  fi

  # Branch status: identical / ahead / behind / gone
  local bstat=''
  if [[ -n $upstream && -z $ab ]]; then
    bstat=$'\xe2\x89\xa2'
  elif [[ -n $ab ]]; then
    if (( ahead == 0 && behind == 0 )); then
      bstat=$'\xe2\x89\xa1'
    else
      (( ahead ))  && bstat+=$'\xe2\x86\x91'"$ahead"
      (( ahead && behind )) && bstat+=' '
      (( behind )) && bstat+=$'\xe2\x86\x93'"$behind"
    fi
  fi

  # Upstream host icon (from the tracking remote, falling back to origin)
  local remote=${upstream%%/*}; [[ -z $remote ]] && remote=origin
  local url=$(git config --get "remote.$remote.url" 2>/dev/null) icon
  case $url in
    *github.com*)                       icon=$'\xef\x90\x88' ;;
    *gitlab*)                           icon=$'\xef\x8a\x96' ;;
    *bitbucket*)                        icon=$'\xef\x85\xb1' ;;
    *dev.azure.com*|*visualstudio.com*) icon=$'\xee\xaf\xa8' ;;
    *codecommit*)                       icon=$'\xef\x89\xb0' ;;
    *codeberg*)                         icon=$'\xef\x8c\xb0' ;;
    *)                                  icon=$'\xee\x97\xbb' ;;
  esac

  local -i stash=$(git rev-list --walk-reflogs --count refs/stash 2>/dev/null || print 0)

  # Working / staging strings in Oh My Posh notation: ?untracked +added ~modified -deleted xunmerged
  local work='' stage=''
  (( wu )) && work+=" ?$wu";  (( wa )) && work+=" +$wa"; (( wm )) && work+=" ~$wm"
  (( wd )) && work+=" -$wd";  (( un )) && work+=" x$un"
  (( sa )) && stage+=" +$sa"; (( sm )) && stage+=" ~$sm"; (( sd )) && stage+=" -$sd"

  local txt=" $icon $headtxt"
  [[ -n $bstat ]] && txt+=" $bstat"
  [[ -n $work ]]  && txt+=$' \xef\x81\x84'"$work"
  [[ -n $work && -n $stage ]] && txt+=' |'
  [[ -n $stage ]] && txt+=$' \xef\x81\x86'"$stage"
  (( stash ))     && txt+=$' \xef\x80\x9c '"$stash"
  CP_GIT="$txt "

  # Background: diverged > dirty > ahead/behind > clean (same order as the omp.json)
  if   (( ahead && behind ));             then CP_GIT_BG=$CP_C[orange]
  elif [[ -n $work || -n $stage ]];       then CP_GIT_BG=$CP_C[yellow]
  elif (( ahead || behind ));             then CP_GIT_BG=$CP_C[pink]
  else                                         CP_GIT_BG=$CP_C[cyan]
  fi
}

# agnoster_short path: anchor (~ or first folder) + .. + last N folders
_cp_path() {
  local -i depth=${1:-$CP_PATH_MAX_DEPTH}
  local p=$PWD anchor rel
  if   [[ $p == $HOME ]]; then REPLY='~'; return
  elif [[ $p == / ]];     then REPLY='/'; return
  elif [[ $p == $HOME/* ]]; then anchor='~' rel=${p#$HOME/}
  else
    anchor=${${p#/}%%/*}
    rel=${${p#/}#*/}
    [[ $rel == ${p#/} ]] && rel=''
  fi
  local -a parts=(${(s:/:)rel}) show
  if (( depth <= 0 )); then
    # Last resort on very narrow terminals: just the current folder
    show=(${${parts[-1]}:-$anchor})
  elif (( ${#parts} > depth )); then
    show=($anchor '..' ${parts[-depth,-1]})
  else
    show=($anchor $parts)
  fi
  show=(${show//\%/%%})
  local sep=" $CP_PATHSEP "
  REPLY=${(pj:$sep:)show}
}

# ==============================================================================
#  Rendering
# ==============================================================================

# Left side: one powerline chain. Args are triplets: bg fg text
_cp_render_left() {
  local out="%F{$CP_C[void]}$CP_LEAD" prev='' bg fg txt
  while (( $# >= 3 )); do
    bg=$1 fg=$2 txt=$3; shift 3
    [[ -n $prev ]] && out+="%F{$prev}%K{$bg}$CP_SEP"
    out+="%K{$bg}%F{$fg}$txt"
    prev=$bg
  done
  out+="%k%F{$prev}$CP_SEP%f"
  REPLY=$out
}

# Right side chip: " ◢ text ◤"
_cp_chip() { REPLY=" %F{$1}$CP_LEAD%K{$1}%F{$2}$3%k%F{$1}$CP_SEP%f" }

_cp_compose() {
  local -a seg

  # ---------------- left: os, root, session, path, git
  seg+=($CP_C[void] $CP_C[cyan] " $CP_OS_ICON ")
  (( EUID == 0 )) && seg+=($CP_C[yellow] $CP_C[void] $' \xef\x83\xa7 ROOT ')
  if [[ -n $SSH_CONNECTION ]]; then
    seg+=($CP_C[orange] $CP_C[void] $' \xef\x80\x87 %B%n%b@\xef\x84\x89 %m \xef\x92\x89 SSH ')
  else
    seg+=($CP_C[pink]   $CP_C[void] $' \xef\x80\x87 %B%n%b@\xef\x84\x89 %m ')
  fi
  # Collapse the path one folder at a time until the left chain fits the terminal
  local -a base=($seg) full
  local left
  local -i depth=CP_PATH_MAX_DEPTH
  while true; do
    _cp_path $depth
    full=($base $CP_C[purple] $CP_C[chrome] $' \xef\x81\xbc '"$REPLY ")
    [[ -n $CP_GIT ]] && full+=($CP_GIT_BG $CP_C[void] "$CP_GIT")
    _cp_render_left $full
    left="%F{$CP_C[cyan]}$CP_TOP%f$REPLY"
    (( depth <= 0 )) && break
    _cp_width "$left"
    (( REPLY <= COLUMNS - CP_RIGHT_MARGIN )) && break
    (( depth-- ))
  done

  # ---------------- right: exec time, status, sysinfo, battery, clock
  local -A chips
  local k
  _cp_chip $CP_C[yellow] $CP_C[void] $' \xef\x89\x92 '"$CP_EXEC "; chips[exec]=$REPLY

  if (( CP_EXIT > 0 )); then
    _cp_chip $CP_C[pink]  $CP_C[void] $' \xef\x80\x8d ERR '"$CP_EXIT "
  else
    _cp_chip $CP_C[green] $CP_C[void] $' \xef\x80\x8c OK '
  fi
  chips[status]=$REPLY

  if [[ -n $CP_CPU || -n $CP_RAM ]]; then
    local sbg=$CP_C[purple]
    (( ${CP_RAM:-0} > CP_RAM_ALERT )) && sbg=$CP_C[pink]
    _cp_chip $sbg $CP_C[chrome] $' \xef\x92\xbc '"${CP_CPU:-0}%% "$'\xee\xbf\x85 '"${CP_RAM:-0}%% "
    chips[sysinfo]=$REPLY
  fi

  if (( CP_BAT_PCT >= 0 )); then
    local bbg=$CP_C[cyan] bicon
    case $CP_BAT_STATE in
      charging)    bicon=$'\xef\x83\xa7' ;;
      discharging) bicon=$'\xef\x89\x81' ;;
      full)        bicon=$'\xef\x89\x80' ;;
      *)           bicon=$'\xef\x87\xa6' ;;
    esac
    if   [[ $CP_BAT_STATE == charging ]]; then bbg=$CP_C[green]
    elif (( CP_BAT_PCT < 20 ));           then bbg=$CP_C[pink]
    elif (( CP_BAT_PCT < 50 ));           then bbg=$CP_C[yellow]
    fi
    _cp_chip $bbg $CP_C[void] " $bicon ${CP_BAT_PCT}%% "
    chips[battery]=$REPLY
  fi

  _cp_chip $CP_C[pink] $CP_C[void] $' \xef\x81\xb3 %D{'"$CP_TIME_FORMAT"'} '
  chips[clock]=$REPLY

  # ---------------- fit to terminal width
  # Too narrow? Drop chips by priority: battery, sysinfo, clock, exec time, status.
  _cp_width "$left"; local -i lw=$REPLY
  local right='' victim; local -i rw fill
  local -a drop_order=(battery sysinfo clock exec status)
  while true; do
    right=''
    for k in exec status sysinfo battery clock; do right+=${chips[$k]}; done
    _cp_width "$right"; rw=$REPLY
    fill=$(( COLUMNS - CP_RIGHT_MARGIN - lw - rw ))
    (( fill >= 1 )) && break
    (( ${#drop_order} )) || { right=''; break }
    victim=${drop_order[1]}; drop_order=(${drop_order[2,-1]})
    chips[$victim]=''
  done

  local line1=$left
  if [[ -n $right ]]; then
    line1+="%F{$CP_C[grid]}${(pl:$fill::$CP_FILL:)}%f$right"
  fi

  local acolor=$CP_C[green]; (( CP_EXIT > 0 )) && acolor=$CP_C[pink]
  local line2="%F{$CP_C[cyan]}$CP_BOT%f%F{$acolor}$CP_ARROW%f "

  CP_PROMPT="$line1"$'\n'"$line2"
}

# ==============================================================================
#  Hooks
# ==============================================================================

_cp_preexec() { CP_CMD_START=$EPOCHREALTIME }

_cp_precmd() {
  local -i ec=$?                      # must be the very first statement
  if [[ -n $CP_CMD_START ]]; then     # a command actually ran
    CP_EXIT=$ec
    local -i ms=$(( (EPOCHREALTIME - CP_CMD_START) * 1000 ))
    _cp_fmt_ms $ms
    CP_EXEC=$REPLY
    CP_CMD_START=''
  fi
  _cp_cpu
  _cp_ram
  _cp_battery
  _cp_git
  _cp_compose
}

_cp_title() {
  [[ $CP_SET_TITLE == true ]] && print -Pn -- '\e]0;%n@%m :: %1~\a'
}

# Re-flow the filler line when the terminal is resized
TRAPWINCH() {
  _cp_compose
  zle && zle reset-prompt
}

[[ -z $CP_OS_ICON ]] && _cp_os_icon

add-zsh-hook preexec _cp_preexec
# Our precmd goes FIRST so it sees the real exit code; the title hook goes LAST
# so it wins over oh-my-zsh's own auto-title.
precmd_functions=(_cp_precmd ${precmd_functions:#_cp_precmd})
add-zsh-hook precmd _cp_title

# Single-quoted on purpose: the prompt is expanded at display time, and dynamic
# content lives in CP_PROMPT, so branch names or paths containing $(...) can never
# execute under prompt_subst.
PROMPT='${CP_PROMPT}'
RPROMPT=''
PROMPT2="%F{$CP_C[purple]}${CP_BOT}"$'\xe2\x9d\xaf'"%f "
