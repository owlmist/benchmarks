# UUID v4 vs v7 as a PostgreSQL primary key

Measures insert time, index size, WAL volume and lookups for tables of 10 million rows.

## Results

| 10 million rows | UUID v4 | UUID v7 |
| --- | ---: | ---: |
| Insert time, run 1 | 514.1 s | 65.9 s |
| Insert time, run 2 | 562.5 s | 59.2 s |
| Slowest batch of 200,000 rows | 38.4 s | 2.2 s |
| WAL written, run 1 | 3,540 MB | 2,407 MB |
| Index size, run 2 | 382 MB | 301 MB |
| Index pages filled, run 2 | 71% | 90% |
| 1,000 lookups of new rows after a restart, median of 5 | 9.8 ms | 5.2 ms |
| Pages read from outside the cache for these lookups | 1,916 | 893 |

Insert times diverge once the v4 index outgrows `shared_buffers`, after 3.2 to 3.4 million rows.

PostgreSQL 17.11 with default settings (`shared_buffers` 128 MB), Intel Core i5-10300H, NVMe SSD, Btrfs. Data: [inserts and index sizes](results/2026-12-25), [lookups](results/2026-12-31).

## Usage

```sh
./run.sh quick          # one million rows, under a minute
./run.sh                # ten million rows, about half an hour
./run.sh full lookup    # a single test: insert, size, lookup or old-table
```

Results are written to `out/`. Use `quick` to verify the setup, not to compare times: it also shrinks the cache to 8 MB.

Set `IMAGE` to test another PostgreSQL version:

```sh
IMAGE=docker.io/library/postgres:16-alpine ./run.sh
```

## Method

1. **Insert:** 50 batches of 200,000 rows per key type, twice, in alternating order.
2. **Index size:** `bigint`, v7 and v4 compared after 4 million rows with `pgstatindex`.
3. **Lookup:** 1,000 of the newest rows by primary key, after a server restart, with JIT compilation turned off.
4. **Existing v4 table:** new rows switch from v4 to v7 and back.

## Limitations

- All results come from a single laptop. Slower storage will likely widen the gap.
- PostgreSQL 17 has no built-in `uuidv7()`. The benchmark uses an SQL function, and its cost is included in the v7 times.
- A restart clears the PostgreSQL cache, not the operating system's page cache.

## Article

[UUID v4 or v7 as a primary key? 10 million rows, measured](https://www.owlmist.com/en/uuid-v4-or-v7)
