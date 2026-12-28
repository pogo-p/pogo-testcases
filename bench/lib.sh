# shellcheck shell=bash disable=SC2034,SC2154
# What the benchmark scripts share. Each sets out, the folder for its output, and runs in pogo's checkout.
# RECORD=no keeps a run out of the tables here; its own rows are in $out/results.tsv either way.
bench=$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)
declare -A version settings

now() { TZ=Asia/Singapore date '+%F %T'; }

# build [keep]: $out/pogo, unless there is one to keep, and its version; and the recorder
build() {
  local old='' of source=(go.mod go.sum cmd internal ':!*_test.go' ':!*/testdata/*' ':!*.md')
  if [[ ${1:-} == keep && -x $out/pogo ]]; then old=1; else go build -o "$out/pogo" ./cmd/pogo || return; fi
  (cd "$bench/record" && go build -o "$out/record" .) || return
  # the version that go gives a commit begins with its time, so the newest is the last; +dirty has changes that no commit has
  read -r go "version[pogo]" < <(go version -m "$out/pogo" | awk 'NR == 1 {go = $NF} $1 == "mod" {v = $3} END {print substr(go, 3), v}')
  # but of the last commit that changed the program: one that only changed the docs asks for no new runs
  [[ ${version[pogo]} =~ ^(v.*[-.])[0-9]{14}-([0-9a-f]{12})(\+dirty)?$ ]] || return 0
  [[ -z $old || -z ${BASH_REMATCH[3]} ]] || return 0 # what it was built from is gone
  of=$(TZ=UTC git log -1 --abbrev=12 --format=%cd-%h --date=format-local:%Y%m%d%H%M%S "${BASH_REMATCH[2]}" -- "${source[@]}") || return
  version[pogo]=${BASH_REMATCH[1]}$of
  [[ -n $old || -z $(git status --porcelain -- "${source[@]}") ]] || version[pogo]+=+dirty
}

# versions_tla JAR: of java, TLC and tlx
versions_tla() {
  java=$(java -version 2>&1 | sed -n '1s/.*"\(.*\)".*/\1/p')
  version[tlc]=$({ java -cp "$1" tlc2.TLC -h 2>/dev/null || true; } | sed -n 's/.*Version \([0-9.]*\).*/\1/p' | head -1)
  version[tlx]=$(basename "$(dirname "$(realpath "$(command -v tlx)")")")
}

# rows TABLE [quick]: this run's rows go to $tsv, and to bench's TABLE, which keeps every run; a quick run's only to $tsv
rows() {
  unrecorded='' # or why no row goes to the table
  table=$bench/$1 tsv=$out/results.tsv
  [[ -s $tsv && ${2:-} == resume ]] || { rm -f "$out/machines.tsv" && head -1 "$table" >"$tsv"; }
  if [[ ${2:-} == quick ]]; then unrecorded='a quick run'
  elif [[ ${RECORD:-} == no ]]; then unrecorded='RECORD=no'
  elif [[ ${version[pogo]:-} != v*[0-9a-f] ]]; then unrecorded='pogo has uncommitted changes, or no git'; fi
  echo "pogo ${version[pogo]:-without a version}; rows go to $tsv${unrecorded:+ only: $unrecorded}" >&2
  [[ -n $unrecorded ]] || echo "and to $table" >&2
}

# changed DIR FILE...: when the last commit that changed one of them was; 9999 if one has changes that no commit has, or no git;
# 0 if that is the first commit: it came with its results
changed() {
  local at=''
  [[ -n $(git -C "$1" status --porcelain -- "${@:2}" 2>&1) ]] ||
    at=$(TZ=Asia/Singapore git -C "$1" log -1 --format='%cd|%P' --date=format-local:'%F %T' -- "${@:2}")
  if [[ $at == *'|' ]]; then at=0; fi
  at=${at%%|*}
  echo "${at:-9999}"
}

# stored SINCE COLUMN=VALUE...: the table has this run, started after SINCE, when what it measures last changed, so it isn't
# measured again: its row goes to $tsv, and its columns to kept. Never with AGAIN=yes
declare -A kept
stored() {
  local row line
  [[ ${AGAIN:-} != yes ]] && row=$("$out/record" stored "$table" "$tsv" "$@") || return
  kept=()
  while IFS= read -r line; do kept[${line%%=*}]=${line#*=}; done <<<"$row"
  echo "stored: ${*:2}" >&2
}

# record OK COLUMN=VALUE...: one run's row. OK is empty if the run crashed or was killed: then it never replaces one in the table
record() {
  "$out/record" "$out/machines.tsv" "$tsv" "${@:2}" || return
  [[ -z $1 || -n $unrecorded ]] || "$out/record" "$bench/machines.tsv" "$table" "${@:2}"
}
