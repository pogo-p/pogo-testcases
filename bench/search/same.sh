#!/usr/bin/env bash
# Times TLC, tlx and pogo check -x on the same question: five protocols, whose TLA+ spec takes the P program's steps, at the same
# sizes. Each tool has its default settings, 8 workers and its own number of states; one run at a time. Fails if a search doesn't
# end, or if pogo takes more states than the spec has.
# Rows go to same.tsv beside this script, which keeps every version's; the tools' output stays in pogo's pogo-out/tla-same.
# Usage: mise run bench-tla-same [small]: about 30 minutes and 12 GB, less for each run that same.tsv has already; small only counts
#   states, in seconds
# Environment: POGO=../pogo, the checkout of pogo to build; RUNS=3 of each, but one of Poll; LIMIT=1800 seconds a run;
#   ONLY=Ring: one protocol, not all five; AGAIN=yes: also the runs that same.tsv has; RECORD=no: rows only to pogo-out/tla-same
set -uo pipefail
. "$(dirname "$0")/../lib.sh"
here=$bench/search
cd "${POGO:-$bench/../../pogo}" || exit
out=$PWD/pogo-out/tla-same small=${1:-}
LIMIT=${LIMIT:-1800} RUNS=${RUNS:-3} bad=0 workers=8 spare=1000
# one worker counts each state once; of 8, two may count the same one
[[ -z $small ]] || RUNS=1 workers=1 spare=1000000000
command -v java tlx >/dev/null || { echo 'the TLA+ tools are missing: use mise run bench-tla-same' >&2; exit 1; }
tla2tools=$(mise where http:tla2tools)/tla2tools.jar
mkdir -p "$out"
build || exit
versions_tla "$tla2tools"
heap=8g maxmem=8000 memory=12000
settings=(
  [tlc]="java=$java workers=$workers heap=$heap limit=$LIMIT"
  [tlx]="workers=$workers maxmem=$maxmem limit=$LIMIT"
  [pogo]="go=$go workers=$workers search-memory=$memory limit=$LIMIT"
)
rows search/same.tsv ${small:+quick}

timed() { # LOG CMD...: sets started, code and wall
  local t0
  started=$(now) t0=$EPOCHREALTIME
  /usr/bin/time -o "$out/kb" -f %M timeout "$LIMIT" "${@:2}" >"$1" 2>"$1.err"
  code=$?
  wall=$(awk -v a="$t0" -v b="$EPOCHREALTIME" 'BEGIN{printf "%.2f", b-a}')
}
row() { # TOOL RESULT STATES; STATES is empty if it didn't pass
  local mb=$(($(tail -1 "$out/kb") / 1024))
  printf '%s\t%s\t%s\t%s\t%s\t%s\t%s\n' "$1" "$module" "$size" "$2" "$3" "$wall" "$mb"
  record "$3" "${key[@]}" result="$2" states="$3" wall_s="$wall" peak_mb="$mb" started_sgt="$started" || bad=1
}

# same MODULE SPEC RUNS CONSTANTS P-FUNCTIONS TEST: the constants for the spec, and FUNCTION=N for the P program
same() {
  [[ ${ONLY:-$1} == "$1" ]] || return 0
  local module=$1 size=$5 cfg=$out/$1.cfg program=$out/$1.p invariant=Safe started code wall states searched f i tool file key
  local -A counts
  [[ $2 != PollQueue ]] || invariant=TallyOK
  echo "CONSTANTS $4 SPECIFICATION Spec CHECK_DEADLOCK FALSE INVARIANT $invariant" >"$cfg"
  cp "$here/$1.p" "$program"
  for f in $5; do sed -i "s/^fun ${f%=*}(): int { return [0-9]*; }/fun ${f%=*}(): int { return ${f#*=}; }/" "$program"; done
  for ((i = 0; i < $3; i++)); do
    counts=()
    for tool in tlc tlx pogo; do
      key=(protocol="$1" size="$size" tool="$tool" version="${version[$tool]}" settings="${settings[$tool]}" run="$((i + 1))")
      file=$2.tla
      [[ $tool != pogo ]] || file=$1.p
      if stored "$(changed "$here" "$file")" "${key[@]}"; then counts[$tool]=${kept[states]}; continue; fi
      rm -rf "$out/meta"
      mkdir -p "$out/meta"
      case $tool in
      tlc) timed "$out/$tool-$1.log" java -XX:+UseParallelGC "-Xmx$heap" -cp "$tla2tools" tlc2.TLC -noGenerateSpecTE \
        -workers "$workers" -checkpoint 0 -metadir "$out/meta" -config "$cfg" "$here/$2.tla" ;;
      tlx) timed "$out/$tool-$1.log" env "TLX_CACHE=$out/meta" tlx check -maxmem "$maxmem" \
        -workers "$workers" -checkpoint 0 -metadir "$out/meta" -config "$cfg" "$here/$2.tla" ;;
      pogo) timed "$out/$tool-$1.log" "$out/pogo" check -x -f json -t "^$6\$" --set "check.workers=$workers" \
        --set "check.search-memory=$memory" --set "check.timeout=${LIMIT}s" "$program" ;;
      esac
      if [[ $tool == pogo ]]; then
        read -r states searched < <(jq -r '"\(.states) \(.proven == true)"' "$out/$tool-$1.log")
      else
        states=$(grep -oE '[0-9,]+ distinct states' "$out/$tool-$1.log" | tail -1 | tr -cd 0-9) searched=$([[ $code == 0 ]] && echo true)
      fi
      if [[ $searched == true ]]; then counts[$tool]=$states; row "$tool" pass "$states"; else row "$tool" stopped ''; bad=1; fi
    done
    # TLC counts all of the spec's; the P program has up to 20 of its own, in which it makes its machines
    [[ -z ${counts[tlc]:-} || -z ${counts[pogo]:-} ]] || ((counts[pogo] <= counts[tlc] + 20 + counts[tlc] / spare)) ||
      { echo "$module: pogo takes ${counts[pogo]} states, more than the spec's ${counts[tlc]}" >&2; bad=1; }
  done
}

poll='K = 2 Startup = TRUE Pause = TRUE Quiet = TRUE'
if [[ -n $small ]]; then
  same Commit Commit 1 'N = 5 Rounds = 3' 'Participants=5 Rounds=3' tcCommit
  same Lock Lock 1 'N = 4 Rounds = 2' 'Clients=4 Rounds=2' tcLock
  same Ring Ring 1 'N = 8' 'Nodes=8' tcRing
  same Register Register 1 'N = 3 Writes = 1 Reads = 2' 'Replicas=3 Writes=1 Reads=2' tcRegister
  same Poll PollQueue 1 "Node = {1,2,3} $poll" 'Nodes=3' tcCorrectTally
else
  same Commit Commit "$RUNS" 'N = 10 Rounds = 3' 'Participants=10 Rounds=3' tcCommit
  same Lock Lock "$RUNS" 'N = 6 Rounds = 3' 'Clients=6 Rounds=3' tcLock
  same Ring Ring "$RUNS" 'N = 13' 'Nodes=13' tcRing
  same Register Register "$RUNS" 'N = 3 Writes = 5 Reads = 2' 'Replicas=3 Writes=5 Reads=2' tcRegister
  same Poll PollQueue 1 "Node = {1,2,3,4} $poll" 'Nodes=4' tcCorrectTally
fi
rm -rf "$out/meta"
exit "$bad"
