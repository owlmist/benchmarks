\echo Insert, 50 batches per run
select run, key, round(sum(ms) / 1000, 1) as seconds, round(max(ms)) as slowest_batch_ms, pg_size_pretty(sum(wal_bytes)) as wal, pg_size_pretty(max(index_bytes)) as index
from batches where test = 'insert' group by run, key order by run, key;
\echo Primary key index, 20 batches
select key, pg_size_pretty(index_bytes) as size, fill_percent, leaf_pages from sizes order by index_bytes;
\echo Looking up 1,000 of the newest rows
select cache, run, key, pages_read, pages_cached, round(ms, 1) as ms from lookups order by cache desc, run, key desc;
\echo Old v4 table, new rows switch to v7 and back
select step, key, round(ms) as ms from batches where test = 'old-table' order by step;
