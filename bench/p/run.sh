#!/usr/bin/env bash
# Times P and pogo on P's tutorials for pogo's docs/benchmarks.md: check with 20,000 random schedules of one test, then verify
# with 8 solvers. Both run in the container of the Containerfile here, which has P at a fixed commit, one run at a time. Rows go to
# results.tsv beside this script, which keeps every version's, and to dir; the medians to stdout.
# Usage: mise run bench-p [dir], default pogo-out/bench-p: about 40 minutes, less for each run that results.tsv has already, and 15
#   more to build P's image the first time
# Environment: POGO=../pogo, the checkout of pogo to build; RUNS=3 of each; ENGINE=podman, or docker; AGAIN=yes: also the runs that
#   results.tsv has; RECORD=no: only to dir
set -euo pipefail
. "$(dirname "$0")/../lib.sh"
cd "${POGO:-$bench/../../pogo}"
ENGINE=${ENGINE:-podman} RUNS=${RUNS:-3} out=$(realpath -m "${1:-pogo-out/bench-p}")
here=$bench/p image=pogo-bench-p tutorial=$bench/../p/Tutorial
user=(--userns=keep-id)
[[ $ENGINE == *podman ]] || user=(--user "$(id -u):$(id -g)")

rm -rf "$out/cases"
mkdir -p "$out"/cases/{check/tutorial,verify/{upstream,corrected}}
"$ENGINE" build -q -t "$image" -f "$here/Containerfile" "$here" >/dev/null
# P's projects: the tutorials, and pogo's corrected copies, which take upstream's .pproj
cp -R "$tutorial"/{[1-6]_*,BasicPaxos,Common} "$out/cases/check/tutorial"
for f in "$tutorial"/Advanced/{*,*/*}/*.pproj; do
  dir=${f%/*} name=${f#"$tutorial/Advanced/"}
  name=${name%/*}
  cp -R "$dir" "$out/cases/verify/upstream/${name//\//_}"
done
for dir in testdata/pogo/verify/*; do
  cp -R "$dir" "$out/cases/verify/corrected"
  cp "$tutorial/Advanced/${dir##*/}"/*.pproj "$out/cases/verify/corrected/${dir##*/}"
done
CGO_ENABLED=0 build
version[P]=$(sed -n 's/^ARG P_COMMIT=\(.\{12\}\).*/\1/p' "$here/Containerfile")
rows p/results.tsv
# the cases are P's tutorials, and pogo's corrected copies
since=$(printf '%s\n' "$(changed "$bench/../p" Tutorial)" "$(changed testdata/pogo/verify .)" | sort | tail -1)

# time.sh LIMIT CMD...: seconds, the most anonymous memory of the container in MB, exit code, verdict
cat >"$out/time.sh" <<'E'
limit=$1 max=0 v=0; shift
t0=$EPOCHREALTIME
timeout "$limit" "$@" >/tmp/o 2>&1 &
pid=$!
while kill -0 $pid 2>/dev/null; do
  while read -r k v; do [ "$k" = anon ] && break; done </sys/fs/cgroup/memory.stat
  [ "$v" -gt $max ] && max=$v
  sleep 0.02
done
wait $pid; code=$?
t1=$EPOCHREALTIME
says=$(tr '\r\t' '\n ' </tmp/o | grep -aE '^(ok|BUG|verified|not verified|pogo)|Verified [0-9]+|Found [0-9]+ bug|rror|Failed to verify' | tail -1 | cut -c1-140)
printf '%s\t%s\t%s\t%s\n' "$(awk -v us=$((${t1/./} - ${t0/./})) 'BEGIN{printf "%.2f", us/1e6}')" $((max / 1048576)) "$code" "$says"
E

# run TOOL SETTINGS COMMAND CASES DIR SHELL-COMMAND: in the container, which starts in DIR of CASES; $i, $dir and $test say which
run() {
  local started seconds mb code says ok=yes key
  key=(command="$3" program="$dir" test="$test" tool="$1" version="${version[$1]}" settings="$2" run="$((i + 1))")
  if stored "$since" "${key[@]}"; then return; fi
  started=$(now)
  IFS=$'\t' read -r seconds mb code says < <("$ENGINE" run --rm --memory 6g "${user[@]}" -v "$out/cases/$4:/work:z" \
    -v "$out/pogo:/bench/pogo:ro,z" -v "$out/time.sh:/bench/time.sh:ro,z" -w "/work/$5" "$image" bash -c "$6" </dev/null | tail -1)
  printf '%s\t%s\t%s %s\t%s s\t%s MB\texit %s\t%s\n' "$3" "$dir" "$1" "$2" "$seconds" "$mb" "$code" "$says"
  ((code <= 124)) || ok='' # 124: stopped at the limit; higher ones are signals
  record "$ok" "${key[@]}" seconds="$seconds" mb="$mb" exit="$code" says="$says" started_sgt="$started"
}

common='../Common/FailureInjector ../Common/Timer' basic=BasicPaxos/BasicPaxos_2026_02_23
while IFS='|' read -r dir test deps; do
  for ((i = 0; i < RUNS; i++)); do
    run P 'schedules=20000 limit=900' check check "tutorial/$dir" "p compile --mode bugfinding >/tmp/c 2>&1 || tail -3 /tmp/c >&2
      bash /bench/time.sh 900 p check -tc $test -s 20000"
    for w in 1 8; do
      run pogo "go=$go workers=$w schedules=20000 limit=900" check check "tutorial/$dir" "cd /tmp && bash /bench/time.sh 900 \
        /bench/pogo check --set check.workers=$w --set check.schedules=20000 --tests '^$test\$' /work/tutorial/$dir ${deps//..\//\/work\/tutorial\/}"
    done
  done
done <<E
1_ClientServer|tcMultipleClients|
2_TwoPhaseCommit|tcSingleClientNoFailure|$common
3_EspressoMachine|tcSaneUserUsingCoffeeMachine|
4_FailureDetector|tcTest_FailureDetector|$common
5_Paxos|testBasicPaxos3on5|
6_Raft|oneClientOneServerReliable|
${basic}_19_03_15|testBasicConsensus|
${basic}_20_05_17|tcBasicConsensus|
Common/SharedMemory|testLB_1|
E

test=''
for dir in upstream/{1_ChainReplicationVerification,2_TwoPhaseCommitVerification_{Rounds,Single},8_LockServer} \
  corrected/{3_RingLeaderVerification,4_Paxos,5_Consensus,6_DistributedLock,7_ShardedKV}; do
  for ((i = 0; i < RUNS; i++)); do
    rm -rf "$out/cases/verify/$dir/PGenerated"
    run P 'solvers=8 limit=120' verify verify "$dir" 'bash /bench/time.sh 120 p compile -j 8'
    run pogo "go=$go workers=8 limit=120" verify verify "$dir" 'bash /bench/time.sh 120 /bench/pogo verify --set verify.workers=8 .'
  done
done

echo
echo 'the median time, the most memory'
tail -n +2 "$tsv" | sort -t$'\t' -k1,1 -k2,2 -k4,4 -k6,6 -k9,9n |
  awk -F'\t' -v runs="$RUNS" '{k=$1"\t"$2"\t"$4" "$6; if(k!=last){n=0; mb=0; last=k} n++; if($10>mb)mb=$10
    if(n==int((runs+1)/2))mid=$9; if(n==runs)printf "%s\t%s s\t%s MB\texit %s\n", k, mid, mb, $11}'
