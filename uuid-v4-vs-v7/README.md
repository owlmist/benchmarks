# UUID v4 vs v7 as a PostgreSQL primary key

Measures insert time, index size, WAL volume and lookups for tables of 10 million rows.

## Results

From the full run of December 31, 2026: [results/2026-12-31-2](results/2026-12-31-2).

Inserting 10 million rows in batches of 200,000, two runs per key type:

| | UUID v4 | UUID v7 |
| --- | ---: | ---: |
| Total time | 692.1 s and 681.9 s | 39.1 s and 37.2 s |
| Slowest batch | 41.4 s | 2.3 s |
| WAL written | 3,538 MB and 3,544 MB | 2,406 MB and 2,409 MB |
| Index size at the end | 383 MB and 384 MB | 301 MB |

Seconds per batch as the table grows, both runs of each key type:

<picture>
  <source media="(prefers-color-scheme: dark)" srcset="assets/insert-times-dark.svg">
  <img alt="Line chart of insert times: with v7 keys a batch takes about 0.7 seconds, while with v4 keys the time climbs to about 30 seconds as the table grows to 10 million rows" src="assets/insert-times-light.svg" width="720">
</picture>

The v4 index outgrows `shared_buffers` after 3.2 million rows. Insert times start to climb at 2.8 million rows in one run and jump at 5 million in the other. The v7 index outgrows the cache after 4.4 million rows and keeps its pace.

Primary key index after 4 million rows:

| | bigint | UUID v7 | UUID v4 |
| --- | ---: | ---: | ---: |
| Size | 86 MB | 120 MB | 153 MB |
| Leaf pages filled | 90% | 90% | 71% |

Looking up 1,000 of the newest rows in a table of 10 million, five times. Times are fastest / median / slowest:

| | UUID v4 | UUID v7 |
| --- | ---: | ---: |
| Pages read right after a restart | 1,911 | 893 |
| Time right after a restart | 18.5 / 34.8 / 170.0 ms | 6.2 / 8.7 / 9.3 ms |
| Time once the pages are cached | 3.0 / 3.1 / 4.2 ms | 1.9 / 2.0 / 2.4 ms |

Adding 200,000 rows to an existing v4 table of 10 million rows took 28 to 52 s with v4 keys and 0.9 to 4.4 s with v7 keys.

PostgreSQL 17.11 with default settings (`shared_buffers` 128 MB), Intel Core i5-10300H, NVMe SSD, Btrfs.

### Variation between sessions

Index sizes, WAL volume and page counts repeat from session to session. Times do not. Lookup times are fastest / median / slowest of five, and in every session the first v4 lookup was the slowest.

| Session | Insert, v4 | Insert, v7 | Lookup after a restart, v4 | Lookup after a restart, v7 |
| --- | ---: | ---: | ---: | ---: |
| [2026-12-25](results/2026-12-25) | 514.1 s and 562.5 s | 65.9 s and 59.2 s | | |
| [2026-12-31-1](results/2026-12-31-1) | | | 9.7 / 9.8 / 133.4 ms | 5.0 / 5.2 / 7.9 ms |
| [2026-12-31-2](results/2026-12-31-2) | 692.1 s and 681.9 s | 39.1 s and 37.2 s | 18.5 / 34.8 / 170.0 ms | 6.2 / 8.7 / 9.3 ms |
| [2026-12-31-3](results/2026-12-31-3) | | | 28.2 / 48.0 / 133.5 ms | 8.1 / 8.2 / 9.0 ms |

The December 25 session used an earlier version of these scripts with the same insert statement. Its files are converted from that version's logs.

## Usage

```sh
./run.sh quick          # one million rows, about a minute
./run.sh                # ten million rows, about 35 minutes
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

- All results come from a single laptop with a desktop session running. Other programs were not stopped, so compare the sessions before relying on a single time.
- Slower storage will likely widen the gap.
- PostgreSQL 17 has no built-in `uuidv7()`. The benchmark uses an SQL function, and its cost is included in the v7 times.
- A restart clears the PostgreSQL cache, not the operating system's page cache. Lookup times after a restart depend on how much of the table the operating system still holds in memory, which the benchmark does not control. Every round looks up the same rows, v7 before v4, so later rounds can reuse pages that the first round pulled into the page cache.

## Article

[UUID v4 or v7 as a primary key? 10 million rows, measured](https://www.owlmist.com/en/uuid-v4-or-v7)
