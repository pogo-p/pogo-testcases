#!/usr/bin/env bash
# Times pogo verify on the P translations in tlaplus/ against what they translate: TLAPS on the proof modules,
# TLC and tlx on the models. Then how fast pogo check -x searches the same translations. Wall time, CPU time and peak
# memory, one run at a time, each once the machine has room for it (Linux).
#
# Usage: mise run bench-tla [-e engines] [-o dir] [folder...]    all folders by default; mise installs the TLA+ tools. A run that
#   results.tsv has already isn't repeated, unless its spec has changed since
#   -e  of "pogo check tlaps tlc tlx" (default: all); pogo is pogo verify, check is pogo check -x
#   -o  where this run's rows and logs go (default pogo-out/bench-tla/<time>); an earlier run's dir is resumed
#
# Rows also go to results.tsv beside this script, which keeps every version's. Its columns: engine is one of -e's; check is the
# TLA+ model or proof module, empty for pogo's rows, which are of the whole file; outcomes are those of pogo's proofs, or the
# names of its tests; other_cores is what the rest of the machine used meanwhile.
#
# Environment:
#   JOBS=8        TLC and tlx workers, provers pogo and TLAPS run at once
#   TIMEOUT=900   seconds per run; CHECK_TIMEOUT=5 per test of pogo check
#   MEM=10000     MB a run may take; HEAP=6000 of it is TLC's Java heap
#   SPARE=3000    MB that must stay available beside MEM before a run starts
#   POGO=../pogo  the checkout of pogo to build
#   AGAIN=yes     also the runs that results.tsv has
#   RECORD=no     rows only to -o's folder
set -euo pipefail
export LC_ALL=C
. "$(dirname "$0")/../lib.sh"
specs=$(realpath "$bench/../tlaplus/specifications")
cd "${POGO:-$bench/../../pogo}"

engines='pogo check tlaps tlc tlx' out=''
while getopts e:o: o; do case $o in e) engines=$OPTARG ;; o) out=$OPTARG ;; *) exit 2 ;; esac; done
shift $((OPTIND - 1))
JOBS=${JOBS:-8} TIMEOUT=${TIMEOUT:-900} MEM=${MEM:-10000} HEAP=${HEAP:-6000} SPARE=${SPARE:-3000}
CHECK_TIMEOUT=${CHECK_TIMEOUT:-5} classpath=''
if [[ $engines == *tl* ]]; then
  command -v java tlx tlapm >/dev/null || { echo 'the TLA+ tools are missing: use mise run bench-tla' >&2; exit 1; }
  classpath=$(mise where http:tla2tools)/tla2tools.jar:$(echo "$(mise where http:tla-community-modules)"/*.jar)
fi

out=$(realpath -m "${out:-pogo-out/bench-tla/$(TZ=Asia/Singapore date +%Y%m%d-%H%M)}")
mkdir -p "$out/logs" "$out/tmp"
export TMPDIR=$out/tmp # not /tmp, which can be memory
build keep
limits="workers=$JOBS limit=$TIMEOUT mem=$MEM"
version[check]=${version[pogo]}
settings=([pogo]="go=$go $limits" [check]="go=$go $limits check-limit=$CHECK_TIMEOUT")
if [[ -n $classpath ]]; then
  versions_tla "$classpath"
  version[tlaps]=$(basename "$(realpath "$(dirname "$(command -v tlapm)")/..")")-$(tlapm --version)
  modules=${classpath##*-}
  settings+=([tlaps]=$limits [tlc]="java=$java modules=${modules%.jar} $limits heap=$HEAP" [tlx]=$limits)
fi
rows tla/results.tsv resume
[[ $(head -1 "$tsv") == "$(head -1 "$table")" ]] || { echo "$tsv has other columns: start a new folder" >&2; exit 2; }
awk -F'\t' '$11 !~ /^(error: no module|stopped:)/' "$tsv" >"$tsv.new" && mv "$tsv.new" "$tsv" # these get another try
# the TLAPS modules models use, apart from tlapm's own copies of the standard ones; and CommunityModules for tlapm, which
# doesn't find them in the jar
lib=$out/tmp/lib
mkdir -p "$lib" "$out/tmp/community"
if [[ -n $classpath ]]; then
  cp "$(dirname "$(command -v tlapm)")"/../lib/tlapm/stdlib/{TLAPS,{FiniteSet,Sequence,Bags}Theorems,{Naturals,WellFounded}Induction}.tla "$lib"
  (cd "$out/tmp/community" && jar xf "${classpath#*:}")
fi
rm -rf "$out/specs"
cp -R "$specs" "$out/specs" # TLC writes beside the spec

stat_cpu() { awk '/^cpu /{print $2+$3+$4+$7+$8+$9, $5+$6}' /proc/stat; } # busy and idle ticks
available() { awk '/^MemAvailable/{print int($2/1024)}' /proc/meminfo; }

# wait_room: until MEM+SPARE MB are available and JOBS cores idle over 3 s
wait_room() {
  local said='' b0 i0 b1 i1 idle mb
  while :; do
    read -r b0 i0 < <(stat_cpu)
    sleep 3
    read -r b1 i1 < <(stat_cpu)
    idle=$(((i1 - i0) * $(nproc) / (b1 - b0 + i1 - i0))) mb=$(available)
    ((mb >= MEM + SPARE && idle >= JOBS)) && return
    [[ -n $said ]] || echo "  waiting for room: $mb MB available, $idle cores idle" >&2
    said=1
    sleep 10
  done
}

# inner runs in the run's own cgroup: the command, and a sampler of the cgroup's anonymous memory
cat >"$out/inner.sh" <<'E'
stats=$1 log=$2 limit=$3; shift 3
cg=/sys/fs/cgroup$(cut -d: -f3- /proc/self/cgroup)
echo 0 >"$stats.peak"
t0=$EPOCHREALTIME
timeout -k 10 "$limit" "$@" >"$log.out" 2>"$log.err" &
cmd=$!
(
  exec {never}<> <(:)
  peak=0 n=0 # appends: killed amid a rewrite, it would leave an empty file
  while read -r _ now <"$cg/memory.stat"; do
    ((now > peak)) && peak=$now && echo "$peak" >>"$stats.peak"
    if ((++n % 25 == 0)); then # the machine is nearly out of memory: stop this run, not someone else's
      while read -r k v _; do [[ $k == MemAvailable: ]] && break; done </proc/meminfo
      ((v < 1500000)) && touch "$stats.low" && kill "$cmd"
    fi
    read -rt 0.02 -u "$never"
  done
) 2>/dev/null &
sampler=$!
wait "$cmd"; code=$?
t1=$EPOCHREALTIME
read -r -a s <"/proc/$sampler/stat"
kill "$sampler"
usec=$(sed -n 's/^usage_usec //p' "$cg/cpu.stat")
oom=$(sed -n 's/^oom_kill //p' "$cg/memory.events")
echo "$code $((${t1/./} - ${t0/./})) $((usec - (s[13] + s[14]) * 10000)) $oom" >"$stats"
E

# measure LOG DIR CMD...: runs CMD in DIR; sets code wall cpu mb oom low others
measure() {
  local log=$1 dir=$2 stats=$out/tmp/stats b0 b1 us cus
  shift 2
  rm -f "$stats"*
  wait_room
  read -r b0 _ < <(stat_cpu)
  (cd "$dir" && systemd-run --user --scope -q -p "MemoryMax=${MEM}M" -p MemorySwapMax=0 -p OOMPolicy=continue \
    choom -n 500 -- bash "$out/inner.sh" "$stats" "$log" "$TIMEOUT" "$@") || true
  read -r b1 _ < <(stat_cpu)
  read -r code us cus oom <"$stats"
  low=''
  [[ -e $stats.low ]] && low=1
  mb=$(($(tail -n 1 "$stats.peak") / 1048576))
  # others: cores the rest of the machine used meanwhile; high means the wall time is off
  read -r wall cpu others < <(awk -v us="$us" -v cus="$cus" -v busy=$((b1 - b0)) \
    'BEGIN{o=busy/100-cus/1e6; printf "%.2f %.2f %.1f\n", us/1e6, cus/1e6, (o>0?o:0)/(us/1e6+0.05)}')
}

stopped() { # why a run ended without a verdict, if it did
  if [[ -n $low ]]; then echo 'stopped: machine low on memory'
  elif [[ $code == 124 || $code == 137 && $oom == 0 ]]; then echo timeout
  elif ((oom > 0)); then echo 'out of memory'; fi
}

row() { # ENGINE FOLDER SPEC CHECK OUTCOMES EXPECTED RESULT AS_EXPECTED STATES STARTED [WALL]
  local ok=yes
  case $7 in error* | stopped:*) ok='' ;; esac
  record "$ok" folder="$2" spec="$3" check="$4" engine="$1" version="${version[$1]}" settings="${settings[$1]}" run=1 outcomes="$5" \
    expected="$6" result="$7" as_expected="$8" wall_s="${11:-$wall}" cpu_s="$cpu" peak_mb="$mb" distinct_states="$9" \
    other_cores="$others" started_sgt="${10}"
}
# due ENGINE FOLDER SPEC CHECK: it's one of -e's and has no row, here or in the table; CHECK is empty for pogo's
due() {
  local files=('*.tla' '*.cfg')
  [[ " $engines " == *" $1 "* ]] || return
  awk -F'\t' -v e="$1" -v f="$2" -v s="$3" -v c="$4" '$4==e && $1==f && $2==s && $3==c{x=1} END{exit x}' "$tsv" || return
  [[ $1 == tl* ]] || files=('*.p')
  ! stored "$(changed "$specs/$2" "${files[@]}")" folder="$2" spec="$3" check="$4" engine="$1" version="${version[$1]}" \
    settings="${settings[$1]}" run=1
}

# models FOLDER: check name, module, cfg, mode and upstream result of each TLC model, named as the runner here does;
# then the TLAPS modules, mode "proof". Of X.tla and X_proof.tla only the second; of a module's copies, the first
models() {
  jq -r '
    def named($p; $d): ($p | split("/")) as $s | $s[([0, ($s | length) - 1 - $d] | max):]
      | map(sub("\\.toolbox$"; "") | gsub("-"; "_")) | join("_");
    [.modules[] as $m | $m.models[]? | {module: $m.path, path, result, mode: (.mode | if type == "string" then . else "simulate" end)}] as $all
    | ($all[] as $x
        | first(range(20) as $d | select(all($all[]; .path == $x.path or named(.path; $d) != named($x.path; $d))) | $d) as $d
        | [named($x.path; $d), $x.module, $x.path, $x.mode, $x.result]),
      ([.modules[] | select(.proof) | {name: (.path | split("/")[-1]), path}] | unique_by(.name) as $proofs
        | $proofs[] | select((.name | sub("\\.tla$"; "_proof.tla")) as $n | all($proofs[]; .name != $n))
        | [.name, .path, "", "proof", "success"])
    | map(sub("^specifications/"; "")) | join("|")' "$specs/$1/manifest.json"
}

run_pogo() { # FOLDER FILE MODELS
  local name opts=() kv k v log started res checks exp ok=yes c r why
  name=$(basename "$2" .p) started=$(now)
  log=$out/logs/pogo-$1-$name
  # the settings of the runner here and the file's own, without deterministic: it's for runs side by side,
  # and slower
  local -A set=([workers]=$JOBS [machines]=1 [depth]=7 [explore]=100000 [explore-timeout]=0s
    [search-memory]=2048 [solver-memory]=6000)
  for kv in $(sed -n 's#^// verify: ##p' "$2" | head -1); do
    k=${kv%%=*} v=${kv#*=}
    [[ $k == *timeout ]] && v+=s
    set[$k]=$v
  done
  for k in "${!set[@]}"; do opts+=(--set "verify.$k=${set[$k]}"); done
  measure "$log" "$out/tmp" "$out/pogo" verify -f json "${opts[@]}" "$2"
  why=$(stopped)
  # each proof block's outcome, as outcomes() in the runner here
  checks=$(jq -r '[.counterexamples[]? | select((.Induction // "") == "") | .What] as $traced
    | [.proofs[]? | {n: (.name | split(": ")[0]), f: [.failures[]?.what]}]
    | group_by(.n)[] | (map(.f) | add) as $f
    | .[0].n + "=" + (if any($f[]; IN($traced[])) then "safety failure" elif ($f | length) > 0 then "not proved" else "success" end)' \
    "$log.out" 2>/dev/null) || checks=''
  [[ -n $checks || -n $why ]] || why=error
  exp=''
  while IFS='=' read -r c r; do
    [[ -n $c ]] || continue
    v=${c#_}
    v=$(awk -F'|' -v n="${v%_cfg}.cfg" '$1==n{print $5}' <<<"$3")
    [[ $c == *_cfg && -n $v ]] || v=success
    exp+="${exp:+,}$c=$v"
    [[ $v == unknown || $r == "${v/liveness/safety}" ]] && [[ $r != 'not proved' ]] || ok=no
  done <<<"$checks"
  if [[ -n $why ]]; then res=$why ok=-
  elif [[ $ok == yes ]]; then res='as upstream'
  else res=differs; fi
  row pogo "$1" "$name" '' "$(paste -sd, <<<"$checks")" "$exp" "$res" "$ok" '' "$started"
  echo "pogo $1/$name: $res, ${wall}s, cpu ${cpu}s, $mb MB" >&2
}

# run_check: a translation's tests, searched for CHECK_TIMEOUT each. It measures speed: the worlds aren't the models' sizes
run_check() { # FOLDER FILE
  local name world log started tests states secs res why kv opts=()
  name=$(basename "$2" .p) started=$(now)
  world=$(dirname "$2")/PTst/$name.p log=$out/logs/check-$1-$name
  [[ -e $world ]] || return 0
  for kv in $(sed -n 's#^// check: ##p' "$world" | head -1); do
    case $kv in
      ints=*) opts+=(--set "check.pure-$kv") ;;
      max-steps=* | worlds=*) opts+=(--set "check.$kv") ;;
    esac
  done
  measure "$log" "$out/tmp" "$out/pogo" check -x -f json --set "check.workers=$JOBS" --set "check.timeout=${CHECK_TIMEOUT}s" \
    --set "check.search-memory=$((MEM * 6 / 10))" "${opts[@]}" "$2" "$world"
  # the search's own seconds, without parsing and start-up
  read -r tests states secs res < <(jq -rs '"\(map(.test) | join(",")) \(map(.states) | add) \(map(.seconds) | add * 100 | round / 100) "
    + if any(.bug) then "bug" elif any(.timedOut or .outOfMemory) then "stopped early" else "searched" end' "$log.out") || res=error
  why=$(stopped)
  res=${why:-$res}
  row check "$1" "$name" '' "$tests" '' "$res" - "$states" "$started" "$secs"
  echo "check $1/$name: $res, $states states, ${secs}s, $mb MB" >&2
}

run_tla() { # ENGINE FOLDER SPEC CHECK MODULE CFG MODE EXPECTED; SPEC is the P file with the check's proof
  local log cmd=() started res ok states dir l
  log=$out/logs/$1-$2-$4 started=$(now)
  dir=$out/specs/$(dirname "$5")
  # tlx's compiled models and tlapm's proved steps are cached there: each run starts with none
  rm -rf "$out/tmp/meta"
  mkdir -p "$out/tmp/meta/cache" "$out/tmp/meta/states"
  case $1 in
    # as upstream's CI
    tlaps) cmd=(tlapm --strict --stretch 5 --threads "$JOBS" --cache-dir "$out/tmp/meta/cache" -I "$out/tmp/community") ;;
    # FiniteMonotonic's models use \cdot, which TLC evaluates only with the last -D
    tlc) cmd=(java -XX:+UseParallelGC "-Xmx${HEAP}m" -XX:MaxDirectMemorySize=3g "-Djava.io.tmpdir=$out/tmp" "-DTLA-Library=$lib"
      -Dtlc2.tool.impl.Tool.cdot=true -cp "$classpath" tlc2.TLC -workers "$JOBS" -lncheck final -noGenerateSpecTE) ;;
    tlx) cmd=(env "TLX_CACHE=$out/tmp/meta/cache" tlx check -workers "$JOBS" -maxmem "$((MEM * 6 / 10))" -I "$lib") ;;
  esac
  [[ $1 == tlaps ]] || cmd+=(-checkpoint 0 -metadir "$out/tmp/meta/states" -config "$out/specs/$6")
  [[ $7 != simulate ]] || cmd+=(-simulate num=100)
  cmd+=("$(basename "$5")")
  measure "$log" "$dir" "${cmd[@]}"
  res=$(stopped)
  # tlx ends by itself when it can't stay within its memory
  if [[ -z $res && $code != 0 ]] && grep -q '^Error: The search stopped: out of memory' "$log.out"; then res='out of memory'; fi
  [[ -n $res ]] || case $1:$code in
    *:0) res=success ;;
    tlaps:10) res='not proved' ;;
    tlaps:11) res='steps left open' ;; # upstream's proof has steps without one
    *:10) res='assumption failure' ;;
    *:11) res='deadlock' ;;
    *:12) res='safety failure' ;;
    *:13) res='liveness failure' ;;
    *) l=$(grep -ohiE '(cannot find (source file for )?|unknown )module "?[A-Za-z_]+' "$log.out" "$log.err" | awk '{print $NF; exit}' | tr -d '"') || true
      res="error${l:+: no module $l}" ;;
  esac
  case $res in
    "$8") ok=yes ;;
    timeout | stopped* | out*) ok=- ;;
    error*) ok=no ;;
    *) if [[ $8 == unknown ]]; then ok=yes; else ok=no; fi ;;
  esac
  states=$(grep -ohE '[0-9,]+ distinct states found' "$log.out" | tail -1 | tr -d ', a-z') || true
  row "$1" "$2" "$3" "$4" '' "$8" "$res" "$ok" "$states" "$started"
  echo "$1 $2/$4: $res, ${wall}s, cpu ${cpu}s, $mb MB" >&2
}

folders=("$@")
[[ $# -gt 0 ]] || mapfile -t folders < <(cd "$specs" && printf '%s\n' */ | tr -d /)
for folder in "${folders[@]}"; do
  all=$(models "$folder")
  for file in "$specs/$folder"/*.p; do
    [[ -e $file ]] || continue
    proofs=$(sed -nE 's/^Proof (\w+) \{.*/\1/p' "$file")
    [[ -n $proofs ]] || continue
    spec=$(basename "$file" .p)
    if due pogo "$folder" "$spec" ''; then run_pogo "$folder" "$file" "$all"; fi
    if due check "$folder" "$spec" ''; then run_check "$folder" "$file"; fi
    while IFS='|' read -r check module cfg mode want; do
      # Apalache's models ("symbolic") aren't TLC's
      name=${check%.cfg}_cfg checkers='tlc tlx'
      if [[ $mode == proof ]]; then name=${check%.tla} name=${name%_proof}_proof checkers=tlaps; fi
      if [[ -z $check || $mode == symbolic ]] || ! grep -qxE "_?$name" <<<"$proofs"; then continue; fi
      for e in $checkers; do
        if due "$e" "$folder" "$spec" "$check"; then
          run_tla "$e" "$folder" "$spec" "$check" "$module" "$cfg" "$mode" "$want" </dev/null
        fi
      done
    done <<<"$all"
  done
done
rm -rf "$out/specs" "$out/tmp" "$out/inner.sh"

echo "$tsv"
awk -F'\t' 'NR>1{n[$4]++; ok[$4]+=($12=="yes"); w[$4]+=$13; c[$4]+=$14; if($15>m[$4])m[$4]=$15}
  END{printf "%-6s %5s %11s %9s %9s %8s\n","engine","runs","as expected","wall s","cpu s","peak MB"
    for(e in n)printf "%-6s %5d %11d %9.0f %9.0f %8d\n",e,n[e],ok[e],w[e],c[e],m[e]}' "$tsv"
