#!/usr/bin/env zsh
# Regression test for the CyberPunk++ zsh theme.
#
# The first prompt line (left chips + filler + right chips) must fit the terminal
# exactly: one column short of the edge. A miscount makes the clock chip wrap onto
# its own line, which is the bug fixed in _cp_width (strftime's %b and %S were being
# stripped as prompt codes before expansion).
#
# Usage: zsh -f tests/zsh-prompt-width.zsh

setopt extendedglob

THEME=${0:A:h:h}/zsh/cyberpunkplusplus.zsh-theme
source $THEME || { print -u2 "cannot source $THEME"; exit 1 }

integer failures=0
local -a widths=(80 100 120 160 220)
local -a formats=('%a %d %b %H:%M:%S' '%H:%M:%S' '%b %S %B')

for fmt in $formats; do
  CP_TIME_FORMAT=$fmt
  for w in $widths; do
    COLUMNS=$w
    _cp_preexec; true; _cp_precmd
    local line=${${(f)${(%)CP_PROMPT}}[1]}
    line=${line//$'\e'\[[0-9;:]#m/}
    integer vis=${#line}
    if (( vis > w - CP_RIGHT_MARGIN )); then
      print -u2 "FAIL  COLUMNS=$w  format='$fmt'  line1=$vis (max $(( w - CP_RIGHT_MARGIN )))"
      (( failures++ ))
    else
      print "ok    COLUMNS=$w  format='$fmt'  line1=$vis"
    fi
  done
done

# Width helper must count expanded strftime output, not strip %b / %S
_cp_width '%D{%a %d %b %H:%M:%S}'
local clockfmt='%D{%a %d %b %H:%M:%S}'
local expect=${(%)clockfmt}
if (( REPLY != ${#expect} )); then
  print -u2 "FAIL  _cp_width clock: got $REPLY, expected ${#expect}"
  (( failures++ ))
else
  print "ok    _cp_width clock = $REPLY"
fi

(( failures == 0 )) || { print -u2 "$failures failure(s)"; exit 1 }
print "all prompt width checks passed"
