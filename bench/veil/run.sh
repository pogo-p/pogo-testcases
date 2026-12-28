#!/usr/bin/env bash
# Times Veil against pogo, 8 workers or solvers each, one run at a time: five proofs of the same rule, each tool on its own
# model, then searches of three protocols, whose Veil spec takes the P program's steps, at the same sizes. Fails if a proof or a
# search doesn't pass, or if pogo takes more states than the spec has.
# Rows go to results.tsv beside this script, which keeps every version's; the tools' output stays in pogo's pogo-out/veil.
# Usage: mise run bench-veil [small]: about 13 minutes, less for each run that results.tsv has already; small has one run of each and
#   smaller searches, about a minute
# Environment: POGO=../pogo, the checkout of pogo to build; VEIL=../veil, a built checkout of Veil (pogo's docs/run-benchmarks.md
#   says how); RUNS=3 of each; LIMIT=600 seconds a run; AGAIN=yes: also the runs that results.tsv has; RECORD=no: rows only to
#   pogo-out/veil
set -uo pipefail
. "$(dirname "$0")/../lib.sh"
here=$bench/veil
cd "${POGO:-$bench/../../pogo}" || exit
pogo=$PWD cases=$(realpath "$bench/..") out=$PWD/pogo-out/veil small=${1:-}
VEIL=$(realpath -m "${VEIL:-../veil}")
RUNS=${RUNS:-3} LIMIT=${LIMIT:-600} bad=0 workers=8 memory=12000 spare=1000
[[ -d $VEIL/.lake/build ]] || { echo "no built checkout of Veil (VEIL): $VEIL" >&2; exit 2; }
command -v lake >/dev/null || { echo "lake isn't on the PATH: install Lean's elan" >&2; exit 2; }
mkdir -p "$out"
# one worker counts each state once; of 8, two may count the same one
[[ -z $small ]] || RUNS=1 workers=1 spare=1000000000
build || exit
version[veil]=$(git -C "$VEIL" rev-parse --short=12 HEAD)
lean=$(sed 's/.*:v//' "$VEIL/lean-toolchain")
rows veil/results.tsv ${small:+quick}

# the command in a cgroup of its own: seconds, and the most anonymous memory that all its processes hold together, in MB
cat >"$out/inner.sh" <<'E'
stats=$1 log=$2 limit=$3 peak=0 now=0; shift 3
cg=/sys/fs/cgroup$(cut -d: -f3- /proc/self/cgroup)
exec {never}<> <(:) # Veil's checker ends when its input does
t0=$EPOCHREALTIME
timeout "$limit" "$@" <&"$never" >"$log" 2>"$log.err" &
while kill -0 $! 2>/dev/null; do
  read -r _ now <"$cg/memory.stat"
  ((now > peak)) && peak=$now
  read -rt 0.02 -u "$never"
done
wait $!; code=$?
t1=$EPOCHREALTIME
echo "$code $(awk -v us=$((${t1/./} - ${t0/./})) 'BEGIN{printf "%.2f", us/1e6}') $((peak / 1048576))" >"$stats"
E
timed() { # LOG CMD...: sets started, code, wall and mb
  started=$(now)
  systemd-run --user --scope -q bash "$out/inner.sh" "$out/stats" "$1" "$LIMIT" "${@:2}"
  read -r code wall mb <"$out/stats"
}
measured() { # TOOL WHAT PROTOCOL SIZE SETTINGS DIR FILE: sets key; true if the table has run i of it, since FILE in DIR changed
  local built="go=$go"
  [[ $1 == pogo ]] || built="lean=$lean"
  key=(what="$2" protocol="$3" size="$4" tool="$1" version="${version[$1]}" settings="$built${5:+ $5} limit=$LIMIT" run="$((i + 1))")
  stored "$(changed "$6" "$7")" "${key[@]}"
}
row() { # TOOL WHAT PROTOCOL COUNT; COUNT is empty if it didn't pass; key is set too
  local result=pass
  [[ -n $4 ]] || result=failed bad=1
  printf '%s\t%s\t%s\t%s\t%s\t%s\t%s\n' "$1" "$2" "$3" "$result" "$4" "$wall" "$mb"
  record "$4" "${key[@]}" result="$result" count="$4" wall_s="$wall" peak_mb="$mb" started_sgt="$started" || bad=1
}

# prove PROTOCOL VEIL-EXAMPLE P-PROGRAM POGO-FLAGS...: Veil's example without its searches and traces, its solver trusted
prove() {
  local spec=$out/${2##*/} log=$out/$1 count i started code wall mb key
  sed -E '/^(un)?sat trace/,/^\}/d; /^#model_check/d; /^set_option veil.smt.trust/d; s/^-- (#check_invariants)/\1/' "$cases/veil/$2" >"$spec"
  for ((i = 0; i < RUNS; i++)); do
    if ! measured veil prove "$1" '' '' "$cases/veil" "$2"; then
      # lake lean loads Veil's solver; without it, Lean stops part way
      cd "$VEIL" && timed "$log-veil.log" lake lean "$spec"
      cd "$pogo" || exit
      count=$(grep -c '✅' "$log-veil.log")
      [[ $code == 0 && $count != 0 ]] && ! grep -qE '❌|❓|💥|⏱|error:' "$log-veil.log" || count=''
      row veil prove "$1" "$count"
    fi
    if ! measured pogo prove "$1" '' 'workers=8' "$(dirname "$3")" "$(basename "$3")"; then
      timed "$log-pogo.log" "$out/pogo" verify --set verify.workers=8 "${@:4}" "$3"
      count=$(sed -n 's/^verified: \([0-9]*\) obligations.*/\1/p' "$log-pogo.log")
      [[ $code == 0 ]] || count=''
      row pogo prove "$1" "$count"
    fi
  done
}

# search MODULE N ROUNDS P-FUNCTIONS TEST: ../search's P program and the spec here with its steps
search() {
  local spec=$out/$1_$2.lean program=$out/$1.p checker='' f i started code wall mb states veil_states key build=''
  sed "s/Fin 3/Fin $2/; s/finRange 3/finRange $2/; s/rounds := 1/rounds := $3/" "$here/$1.lean" >"$spec"
  grep -qE "Fin $2 .*finRange $2(, rounds := $3 |, after)" "$spec" || { echo "$1: its sizes aren't set" >&2; bad=1; return; }
  cp "$here/../search/$1.p" "$program"
  for f in $4; do sed -i "s/^fun ${f%=*}(): int { return [0-9]*; }/fun ${f%=*}(): int { return ${f#*=}; }/" "$program"; done
  # the checker is built if one of its runs is still to be measured
  for ((i = 0; i < RUNS; i++)); do measured veil search "$1" "$4" "workers=$workers" "$here" "$1.lean" || build=1; done
  i=0
  if ! measured veil build "$1" "$4" '' "$here" "$1.lean" || [[ -n $build ]]; then
    cd "$VEIL" && timed "$out/$1-build.log" lake lean "$spec"
    cd "$pogo" || exit
    checker=$(sed -n 's/^VEIL_BUILD_ONLY //p' "$out/$1-build.log" | jq -r .binary)
    row veil build "$1" "${checker:+1}"
    [[ -n $checker ]] || return
  fi
  for ((i = 0; i < RUNS; i++)); do
    if measured veil search "$1" "$4" "workers=$workers" "$here" "$1.lean"; then
      veil_states=${kept[count]}
    else
      timed "$out/$1-veil.log" "$checker" "$workers" 20 1 # the last two are Veil's own defaults
      veil_states=$(jq -r 'select(.result == "no_violation_found") | .explored_states' "$out/$1-veil.log")
      row veil search "$1" "$veil_states"
    fi
    if measured pogo search "$1" "$4" "workers=$workers search-memory=$memory" "$here/../search" "$1.p"; then
      states=${kept[count]}
    else
      timed "$out/$1-pogo.log" "$out/pogo" check -x -f json -t "^$5\$" --set "check.workers=$workers" \
        --set "check.search-memory=$memory" --set "check.timeout=${LIMIT}s" "$program"
      states=$(jq -r 'select(.proven == true) | .states' "$out/$1-pogo.log")
      row pogo search "$1" "$states"
    fi
    # the P program has up to 20 states of its own, in which it makes its machines
    [[ -z $states || -z $veil_states ]] || ((states <= veil_states + 20 + veil_states / spare)) ||
      { echo "$1: pogo takes $states states, more than the spec's $veil_states" >&2; bad=1; }
  done
}

corrected=$pogo/testdata/pogo/verify
prove Ring Examples/Ivy/Ring.lean "$corrected/3_RingLeaderVerification/PSrc"
prove Commit Examples/Ivy/TwoPhaseCommit.lean "$cases/p/Tutorial/Advanced/2_TwoPhaseCommitVerification/Single/PSrc"
prove Lock corrected/DecentralizedLock.lean "$corrected/6_DistributedLock/PSrc"
prove Paxos Examples/Ivy/PaxosEPR.lean "$corrected/4_Paxos/PSrc"
prove Peterson Examples/TLA/Peterson.lean "$cases/tlaplus/specifications/locks_auxiliary_vars/Peterson.p" -p Peterson_proof
if [[ -n $small ]]; then
  search Commit 5 3 'Participants=5 Rounds=3' tcCommit
  search Lock 4 2 'Clients=4 Rounds=2' tcLock
  search Ring 8 1 'Nodes=8' tcRing
else
  search Commit 10 3 'Participants=10 Rounds=3' tcCommit
  search Lock 6 3 'Clients=6 Rounds=3' tcLock
  search Ring 13 1 'Nodes=13' tcRing
fi

echo
echo 'the median time in seconds, the most memory in MB'
tail -n +2 "$tsv" | sort -t$'\t' -k1,1 -k2,2 -k4,4 -k11,11n | awk -F'\t' '
  function flush() { if (n) printf "%-7s %-9s %-5s %8s %6s\n", what, protocol, tool, s[int((n + 1) / 2)], mb }
  { k = $1 $2 $4; if (k != last) { flush(); n = mb = 0; last = k }; n++; s[n] = $11; if ($12 > mb) mb = $12; what = $1; protocol = $2; tool = $4 }
  END { flush() }'
exit "$bad"
