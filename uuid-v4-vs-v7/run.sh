#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")"

mode=${1:-full}
case $mode in
  full) batch_rows=200000 cache=128MB rounds=5 ;;
  quick) batch_rows=20000 cache=8MB rounds=1 ;;
  *) echo "usage: $0 [full|quick] [insert] [size] [lookup] [old-table]" >&2; exit 2 ;;
esac
tests=("${@:2}")
[[ ${#tests[@]} -gt 0 ]] || tests=(insert size lookup old-table)

engine=${ENGINE:-$(command -v docker || command -v podman || true)}
[[ -n $engine ]] || { echo "docker or podman is required" >&2; exit 1; }
image=${IMAGE:-docker.io/library/postgres:17-alpine}
box=uuid-benchmark-$$
out=out/$mode

in_box() { "$engine" exec -i "$box" "$@"; }
server() { in_box pg_ctl -D /tmp/data -l /tmp/log -m fast -w -o "-c shared_buffers=$cache" "$1" >/dev/null; }
sql() { in_box env PGOPTIONS="-c client_min_messages=warning" psql -X -q -v ON_ERROR_STOP=1 -v batch_rows="$batch_rows" "$@"; }
wants() { [[ " ${tests[*]} " == *" $1 "* ]]; }
step() { echo "[$(date +%T)] $1" >&2; }

mkdir -p "$out"
"$engine" run -d --rm --name "$box" --user postgres --entrypoint sleep "$image" infinity >/dev/null
trap '"$engine" stop -t 0 "$box" >/dev/null' EXIT
in_box initdb -D /tmp/data >/dev/null 2>&1
server start

{
  in_box sh -c 'date -u +%FT%TZ; uname -srm; grep -m1 "model name" /proc/cpuinfo; echo "load $(cut -d " " -f 1-3 /proc/loadavg)"; postgres --version'
  echo "shared_buffers $cache"
} > "$out/environment.txt"
sql < sql/setup.sql

if wants insert; then
  step "inserting $((batch_rows * 50)) rows per key, twice"
  sql < sql/insert.sql
fi

if wants size; then
  step "comparing index sizes after $((batch_rows * 20)) rows"
  sql < sql/size.sql
fi

if wants lookup || wants old-table; then
  step "filling two tables with $((batch_rows * 50)) rows"
  sql < sql/fill-large.sql
fi

if wants lookup; then
  step "looking up new rows after a restart, then again from the cache"
  for ((round = 1; round <= rounds; round++)); do
    for kind in v7 v4; do
      server restart
      for state in "after restart" cached; do
        sql -c "insert into lookups select '$state', $round, '$kind', * from lookup('$kind')"
      done
    done
  done
fi

if wants old-table; then
  step "switching an old v4 table to v7"
  sql < sql/old-table.sql
fi

for table in keys batches sizes lookups; do
  sql -c "copy $table to stdout with (format csv, header)" > "$out/$table.csv"
done
sql < sql/report.sql | tee "$out/report.txt"
