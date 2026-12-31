# UUID v4 vs v7 as a PostgreSQL primary key

Measures insert time, index size, WAL volume and lookups for tables of 10 million rows.

## Results

Inserting 10 million rows in batches of 200,000:

| | UUID v4 | UUID v7 |
| --- | ---: | ---: |
| Total time, run 1 | 514.1 s | 65.9 s |
| Total time, run 2 | 562.5 s | 59.2 s |
| Slowest batch | 38.4 s | 2.2 s |
| WAL written | 3.5 GB | 2.4 GB |
| Index size at the end | 382 to 389 MB | 301 MB |

Insert times diverge once the v4 index outgrows `shared_buffers`, after 3.2 to 3.4 million rows.

Primary key index after 4 million rows:

| | bigint | UUID v7 | UUID v4 |
| --- | ---: | ---: | ---: |
| Size | 86 MB | 120 MB | 152 MB |
| Leaf pages filled | 90% | 90% | 71% |

Looking up 1,000 of the newest rows in a table of 10 million, right after a restart:

| | UUID v4 | UUID v7 |
| --- | ---: | ---: |
| Pages read from outside the cache | 1,916 | 893 |
| Time, median of 5 | 9.8 ms | 5.2 ms |

Adding 200,000 rows to an existing v4 table of 10 million rows took 20 to 34 s with v4 keys and 2 to 6 s with v7 keys.

PostgreSQL 17.11 with default settings (`shared_buffers` 128 MB), Intel Core i5-10300H, NVMe SSD, Btrfs. Inserts, index sizes and the existing-table test were measured on December 25, 2026 with an earlier version of these scripts: [results/2026-12-25](results/2026-12-25). Lookups were measured on December 31, 2026: [results/2026-12-31](results/2026-12-31).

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
3. **Lookup:** 1,000 of the newest rows by primary key, right after a server restart and again once the pages are cached. JIT compilation is turned off.
4. **Existing v4 table:** new rows switch from v4 to v7 and back.

Tests 3 and 4 use tables that are bulk-loaded and indexed afterwards.

## Limitations

- All results come from a single laptop. Slower storage will likely widen the gap.
- PostgreSQL 17 has no built-in `uuidv7()`. The benchmark uses an SQL function, and its cost is included in the v7 times.
- A restart clears the PostgreSQL cache, not the operating system's page cache.

## Article

[UUID v4 or v7 as a primary key? 10 million rows, measured](https://www.owlmist.com/en/uuid-v4-or-v7)
