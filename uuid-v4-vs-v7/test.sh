#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")"

./run.sh quick >/dev/null
failed=0

check() {
  if awk -F, "$3" "out/quick/$2"; then echo "ok    $1"; else echo "FAIL  $1"; failed=1; fi
}

check "uuid7() makes version 7 keys that sort by time" keys.csv 'NR == 2 { ok = $1 == "t" && $2 == "t" && $3 == "t" } END { exit !ok }'
check "two runs, 50 batches for each key" batches.csv '$1 == "insert" { n[$2 $3]++ } END { exit !(n["1v4"] == 50 && n["1v7"] == 50 && n["2v4"] == 50 && n["2v7"] == 50) }'
check "v4 index is larger and emptier than v7" sizes.csv '{ size[$1] = $2; full[$1] = $3 } END { exit !(size["v4"] > size["v7"] && size["v7"] > size["bigint"] && full["v4"] < 80 && full["v7"] > 85) }'
check "v4 writes more WAL than v7" batches.csv '$1 == "insert" { wal[$3] += $6 } END { exit !(wal["v4"] > wal["v7"]) }'
check "after a restart, looking up new rows reads more pages with v4" lookups.csv '$1 == "after restart" { read[$3] = $4 } END { exit !(read["v4"] > read["v7"]) }'
check "a repeated lookup reads fewer pages from outside the cache" lookups.csv '$1 == "after restart" { cold[$3] = $4 } $1 == "cached" { warm[$3] = $4; n++ } END { exit !(n == 2 && warm["v4"] < cold["v4"] && warm["v7"] < cold["v7"]) }'
check "every lookup is labelled after restart or cached" lookups.csv 'NR > 1 && $1 != "after restart" && $1 != "cached" { bad = 1 } END { exit bad }'
check "lookup times leave out JIT compilation" lookups.csv 'NR > 1 && $7 != 0 { bad = 1 } END { exit NR < 2 || bad }'
check "environment records load averages and cache size" environment.txt '/^load [0-9.]+ [0-9.]+ [0-9.]+$/ { load = 1 } /^shared_buffers 8MB$/ { cache = 1 } END { exit !(load && cache) }'
check "old v4 table: 5 batches with v4, 3 with v7" batches.csv '$1 == "old-table" { n[$3]++ } END { exit !(n["v4"] == 5 && n["v7"] == 3) }'

exit $failed
