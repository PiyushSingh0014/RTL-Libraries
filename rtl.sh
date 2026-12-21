#!/usr/bin/env bash
# rtl.sh - build, lay out and simulate the cells of this library in Cadence
# Virtuoso (gpdk045) from the terminal, with no window.
#
#   bash rtl.sh list                    show every cell
#   bash rtl.sh run cmos/xor2           build + layout + simulate one cell
#   bash rtl.sh run tgate               every cell of one family
#   bash rtl.sh run all                 the whole library
#
# Run it from the Virtuoso work folder (the one that has cds.lib), or pass
# -w <folder>. Logs and result files go to <work>/runs/<family>_<cell>/.
# See README.md for everything else.

set -u

LIB_DIR=$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)
MANIFEST="$LIB_DIR/cells.tsv"
VIRTUOSO=${VIRTUOSO:-virtuoso}
WORK=${RTL_WORK:-$PWD}
DRY=0

usage() {
  cat <<'EOF'
usage: bash rtl.sh [-w workdir] [-n] <command> [target...]

commands
  list [family]      show the cells (target, library, top cell, transistors)
  info <target>      details of one cell, its files and how to open it
  build <target>     schematics + symbols + testbench   (<cell>_build.il)
  layout <target>    layout, cmos cells only             (<cell>_layout.il)
  sim <target>       transient simulation, spectre tt   (<cell>_sim.ocn)
  run <target>       build, then layout (if the cell has one), then sim
  check              check that every file in cells.tsv exists

targets
  all                every cell
  cmos | tgate | ptl a whole family
  cmos/xor2          one cell  (family/cell, as in "list")
  full_adder         a cell name alone, when only one family has it;
                     otherwise every family's cell of that name

options
  -w <folder>        Virtuoso work folder with cds.lib (default: current
                     folder, or $RTL_WORK)
  -n                 dry run: print the commands, run nothing
  VIRTUOSO=<path>    virtuoso binary to use (default: virtuoso on PATH)
EOF
}

die() { echo "rtl: $*" >&2; exit 2; }

# manifest rows without comments
rows() { grep -v '^#' "$MANIFEST" | grep -v '^[[:space:]]*$'; }

# resolve a target to a list of family/cell names
resolve() {
  local t=${1%/}
  case "$t" in
    all) rows | cut -f1 ;;
    */*) rows | cut -f1 | grep -x -- "$t" || die "unknown cell '$t' (try: bash rtl.sh list)" ;;
    *)
      local hit
      hit=$(rows | cut -f1 | grep -E -- "^$t/") ||
        hit=$(rows | cut -f1 | grep -E -- "/$t\$") ||
        die "unknown target '$t' (try: bash rtl.sh list)"
      echo "$hit" ;;
  esac
}

field() {  # field <target> <column 1..9>
  rows | awk -F'\t' -v t="$1" -v c="$2" '$1 == t { print $c }'
}

cmd_list() {
  local fam=${1:-}
  printf '%-24s %-12s %-9s %-7s %4s  %s\n' TARGET LIBRARY TOP LAYOUT T FUNCTION
  rows | awk -F'\t' -v f="$fam" 'f == "" || index($1, f "/") == 1 {
    printf "%-24s %-12s %-9s %-7s %4s  %s\n", $1, $2, $3, $5, $6, $9 }'
  echo
  rows | awk -F'\t' -v f="$fam" 'f == "" || index($1, f "/") == 1 { n++; t += $6 }
    END { printf "%d cells, %d transistors in total\n", n, t }'
}

cmd_info() {
  local t list
  list=$(resolve "$1") || exit 2
  for t in $list; do
    local d="cells/$t" c=${t#*/}
    echo "== $t"
    echo "function     $(field "$t" 9)"
    echo "library      $(field "$t" 2)   top cell $(field "$t" 3)   testbench $(field "$t" 4)"
    echo "pins         in: $(field "$t" 7)   out: $(field "$t" 8)   supply: vdd vss"
    echo "transistors  $(field "$t" 6)"
    echo "files        $d/${c}_build.il  $d/${c}_sim.ocn"
    if [ "$(field "$t" 5)" = yes ]; then
      echo "             $d/${c}_layout.il  $d/lvs.rul  $d/${c}_layout.png"
    fi
    echo "waveforms    CIW: load(\"$LIB_DIR/$d/${c}_sim.ocn\")"
    echo "views        Library Manager -> $(field "$t" 2) -> $(field "$t" 3) -> schematic / symbol$([ "$(field "$t" 5)" = yes ] && echo ' / layout')"
    echo
  done
}

cmd_check() {
  local t c d bad=0
  for t in $(resolve all); do
    c=${t#*/}; d="$LIB_DIR/cells/$t"
    local files="${c}_build.il ${c}_sim.ocn"
    [ "$(field "$t" 5)" = yes ] && files="$files ${c}_layout.il lvs.rul"
    for f in $files; do
      [ -f "$d/$f" ] || { echo "missing: cells/$t/$f"; bad=1; }
    done
  done
  [ $bad = 0 ] && echo "all $(resolve all | wc -l | tr -d ' ') cells complete"
  return $bad
}

# one virtuoso step: step <target> build|layout|sim
step() {
  local t=$1 s=$2 c=${1#*/}
  local out="$WORK/runs/${t/\//_}"
  local log="$out/$s.log" result marker file
  case $s in
    build)  file="cells/$t/${c}_build.il";  result=build_result.txt;  marker="build done" ;;
    layout) file="cells/$t/${c}_layout.il"; result=layout_result.txt; marker="layout done" ;;
    sim)    file="cells/$t/${c}_sim.ocn";   result="";                marker="simulation done" ;;
  esac
  if [ $DRY = 1 ]; then
    echo "(cd $WORK && $VIRTUOSO -nograph -replay $LIB_DIR/$file > $log 2>&1)"
    return 0
  fi
  mkdir -p "$out"
  [ -n "$result" ] && rm -f "$WORK/$result"
  printf '  %-7s %-24s ' "$s" "$t"
  (cd "$WORK" && "$VIRTUOSO" -nograph -replay "$LIB_DIR/$file" > "$log" 2>&1)
  local check="$log"
  if [ -n "$result" ] && [ -f "$WORK/$result" ]; then
    mv "$WORK/$result" "$out/$result"; check="$out/$result"
  fi
  # done marker present, no ERROR / FAILED line, no "check ... = (n m)" with n > 0
  if grep -q "$marker" "$check" && ! grep -qE 'ERROR|FAILED|= \([1-9][0-9]* [0-9]+\)' "$check"; then
    echo "ok"; return 0
  fi
  echo "FAILED  -> $check"; return 1
}

cmd_steps() {  # cmd_steps <steps> <target...>
  local steps=$1; shift
  local targets="" a r
  for a in "$@"; do r=$(resolve "$a") || exit 2; targets="$targets $r"; done
  [ -n "$targets" ] || die "no target given (try: bash rtl.sh list)"
  if [ $DRY = 0 ]; then
    command -v "$VIRTUOSO" > /dev/null || die "'$VIRTUOSO' not found: load the Cadence setup first (csh; source /home/install/cshrc; bash)"
    [ -f "$WORK/cds.lib" ] || echo "rtl: warning: no cds.lib in $WORK (run from the Virtuoso work folder or use -w)" >&2
  fi
  local ok=0 fail=0 failed="" t s
  for t in $targets; do
    local good=1
    for s in $steps; do
      if [ $s = layout ] && [ "$(field "$t" 5)" != yes ]; then
        [ "$steps" = layout ] && echo "  layout  $t: no layout in this family (cmos only), skipped"
        continue
      fi
      step "$t" $s || { good=0; break; }
    done
    if [ $good = 1 ]; then ok=$((ok + 1)); else fail=$((fail + 1)); failed="$failed $t"; fi
  done
  [ $DRY = 1 ] && return 0
  echo
  echo "$ok ok, $fail failed   (logs in $WORK/runs/)"
  [ $fail = 0 ] || { echo "failed:$failed"; return 1; }
}

while getopts "w:nh" o; do
  case $o in
    w) WORK=$(cd "$OPTARG" && pwd) || die "no folder $OPTARG" ;;
    n) DRY=1 ;;
    h) usage; exit 0 ;;
    *) usage; exit 2 ;;
  esac
done
shift $((OPTIND - 1))
[ -f "$MANIFEST" ] || die "cells.tsv not found next to rtl.sh"

cmd=${1:-help}; shift || true
case $cmd in
  list)   cmd_list "${1:-}" ;;
  info)   [ $# -ge 1 ] || die "info needs a target"; for a in "$@"; do cmd_info "$a"; done ;;
  check)  cmd_check ;;
  build)  cmd_steps "build" "$@" ;;
  layout) cmd_steps "layout" "$@" ;;
  sim)    cmd_steps "sim" "$@" ;;
  run)    cmd_steps "build layout sim" "$@" ;;
  help|-h|--help) usage ;;
  *) usage; exit 2 ;;
esac
