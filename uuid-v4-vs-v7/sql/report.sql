\echo Insert, 50 batches per run
select run, key, round(sum(ms) / 1000, 1) as seconds, round(max(ms)) as slowest_batch_ms, pg_size_pretty(sum(wal_bytes)) as wal, pg_size_pretty(max(index_bytes)) as index
from batches where test = 'insert' group by run, key order by run, key;
\echo Primary key index, 20 batches
select key, pg_size_pretty(index_bytes) as size, fill_percent, leaf_pages from sizes order by index_bytes;
\echo Looking up 1,000 of the newest rows
select cache, key, count(*) as runs, max(pages_read) as pages_read, round(min(ms), 1) as fastest_ms,
       round(percentile_cont(0.5) within group (order by ms)::numeric, 1) as median_ms, round(max(ms), 1) as slowest_ms
from lookups group by cache, key order by cache, key desc;
\echo Old v4 table, new rows switch to v7 and back
select step, key, round(ms) as ms from batches where test = 'old-table' order by step;
