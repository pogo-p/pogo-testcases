#!/usr/bin/env bash
# Checks Poll.tla and PollQueue.tla with TLC and tlx, and Poll.p with pogo check -x: 8 workers each, one run at a time.
# Rows go to poll.tsv beside this script, which keeps every version's; the tools' output stays in pogo's pogo-out/tla.
# Usage: mise run bench-tla-poll [nodes...], default 3 4: about 20 minutes and 12 GB, less for each run that poll.tsv has already.
#   The bugs are looked for with 3 nodes.
# Environment: POGO=../pogo, the checkout of pogo to build; LIMIT=300 seconds a run; AGAIN=yes: also the runs that poll.tsv has;
#   RECORD=no: rows only to pogo-out/tla
set -uo pipefail
. "$(dirname "$0")/../lib.sh"
here=$bench/search
cd "${POGO:-$bench/../../pogo}" || exit
out=$PWD/pogo-out/tla
LIMIT=${LIMIT:-300}
command -v java tlx >/dev/null || { echo 'the TLA+ tools are missing: use mise run bench-tla-poll' >&2; exit 1; }
tla2tools=$(mise where http:tla2tools)/tla2tools.jar
mkdir -p "$out"
build || exit
versions_tla "$tla2tools"
workers=8 heap=4g maxmem=4000 memory=12000
every=(-noautosymmetry -noproject) # tlx's reductions off, to count every state
settings=(
  [tlc]="java=$java workers=$workers heap=$heap limit=$LIMIT"
  [tlx]="workers=$workers maxmem=$maxmem limit=$LIMIT ${every[*]}"
  [pogo]="go=$go workers=$workers search-memory=$memory limit=$LIMIT"
)
rows search/poll.tsv

measured() { # TOOL MODEL NODES PROPERTIES FILE: sets key; true if the table has the run
  key=(model="$2" nodes="$3" properties="$4" tool="$1" version="${version[$1]}" settings="${settings[$1]}" run=1)
  stored "$(changed "$here" "$5")" "${key[@]}"
}
row() { # TOOL MODEL NODES PROPERTIES RESULT STATES T0; started and key are set too
  local end=$EPOCHREALTIME wall speed mb ok=yes
  mb=$(($(tail -1 "$out/kb") / 1024))
  # a run under a second is mostly start-up: no speed for it
  read -r wall speed < <(awk -v s="$6" -v a="$7" -v b="$end" 'BEGIN{w=b-a; printf "%.2f %s\n", w, s=="" || w<1 ? "" : int(s/w)}')
  printf '%s\t%s\t%s\t%s\t%s\t%s\t%s\t%s\t%s\n' "${@:1:6}" "$wall" "$speed" "$mb"
  [[ $5 != error* ]] || ok=''
  record "$ok" "${key[@]}" result="$5" states="$6" wall_s="$wall" states_per_s="$speed" peak_mb="$mb" started_sgt="$started"
}

tla() { # MODEL MODULE NODES CONSTANTS PROPERTIES
  local name=$1-$3-${5//[ ,]/} tool log started t0 code result states cfg p cmd key
  cfg=$out/$name.cfg
  {
    echo "CONSTANTS Node = {$(seq -s, -f 'n%g' "$3")} K = 2 $4 SPECIFICATION Spec CHECK_DEADLOCK FALSE"
    for p in ${5//,/ }; do [[ $p == AllFinish ]] && echo "PROPERTY $p" || echo "INVARIANT $p"; done
  } >"$cfg"
  for tool in tlc tlx; do
    if measured "$tool" "$1" "$3" "$5" "$2.tla"; then continue; fi
    rm -rf "$out/meta"
    mkdir -p "$out/meta"
    log=$out/$tool-$name.log
    if [[ $tool == tlc ]]; then
      cmd=(java -XX:+UseParallelGC "-Xmx$heap" -cp "$tla2tools" tlc2.TLC -lncheck final -noGenerateSpecTE)
    else
      cmd=(env "TLX_CACHE=$out/meta" tlx check "${every[@]}" -progress -maxmem "$maxmem")
    fi
    started=$(now) t0=$EPOCHREALTIME
    /usr/bin/time -o "$out/kb" -f %M timeout "$LIMIT" "${cmd[@]}" -workers "$workers" -checkpoint 0 -metadir "$out/meta" -config "$cfg" "$here/$2.tla" >"$log" 2>&1
    code=$?
    case $code in 0) result=pass ;; 12) result='TallyOK broken' ;; 13) result='AllFinish broken' ;; 124) result=stopped ;; *) result="error $code" ;; esac
    states=$(grep -oE '[0-9,]+ distinct states' "$log" | tail -1 | tr -cd 0-9)
    [[ $result != stopped ]] || states='' # its last count is up to a minute old
    row "$tool" "$1" "$3" "$5" "$result" "$states" "$t0"
  done
}

p() { # MODEL NODES TEST PROPERTIES
  local log=$out/pogo-$1-$2-$3.log file=$out/$1-$2.p started t0 result states key
  if measured pogo "$1" "$2" "$4" Poll.p; then return; fi
  {
    [[ $1 != *unordered* ]] || echo '//pogo:unordered'
    sed "s/fun Nodes(): int { return 3; }/fun Nodes(): int { return $2; }/" "$here/Poll.p"
  } >"$file"
  started=$(now) t0=$EPOCHREALTIME
  (cd "$out" && /usr/bin/time -o "$out/kb" -f %M ./pogo check -x -f json -t "^$3\$" --set "check.workers=$workers" \
    --set "check.search-memory=$memory" --set "check.timeout=${LIMIT}s" "$file") >"$log" 2>"$log.err"
  read -r states result < <(jq -r '"\(.states) " + if .bug then (.bug.msg | if test("AllFinish") then "AllFinish" else "TallyOK" end) + " broken"
    elif .proven then "pass" else "stopped" end' "$log") || result=error
  row pogo "$1" "$2" "$4" "$result" "$states" "$t0"
}

[[ $# -gt 0 ]] || set -- 3 4
type=TypeInvariant all=TypeInvariant,TallyOK,AllFinish
for bug in 'early-tally TRUE FALSE' 'silent-done FALSE TRUE'; do
  read -r name early silent <<<"$bug"
  bugs="EarlyTally = $early SilentDone = $silent"
  for properties in $type $all; do
    tla "$name,together" Poll 3 "$bugs Atomic = TRUE" "$properties"
    tla "$name,one-by-one" Poll 3 "$bugs Atomic = FALSE" "$properties"
  done
done
p early-tally,together 3 tcEarlyTallyTogether TallyOK,AllFinish
p early-tally,one-by-one 3 tcEarlyTally TallyOK,AllFinish
p silent-done,one-by-one 3 tcSilentDone TallyOK,AllFinish

correct='EarlyTally = FALSE SilentDone = FALSE'
for n; do
  tla together Poll "$n" "$correct Atomic = TRUE" TallyOK
  tla one-by-one Poll "$n" "$correct Atomic = FALSE" TallyOK
  tla one-by-one,inboxes PollQueue "$n" 'Startup = FALSE Pause = FALSE Quiet = FALSE' TallyOK
  tla one-by-one,inboxes,start-up PollQueue "$n" 'Startup = TRUE Pause = FALSE Quiet = FALSE' TallyOK
  tla one-by-one,inboxes,start-up,pauses PollQueue "$n" 'Startup = TRUE Pause = TRUE Quiet = FALSE' TallyOK
  p together "$n" tcTogetherTally TallyOK
  p one-by-one "$n" tcCorrectTally TallyOK
  p one-by-one,unordered "$n" tcCorrectTally TallyOK
done
p one-by-one 3 tcCorrect TallyOK,AllFinish
rm -rf "$out/meta"
