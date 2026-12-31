create extension pgstattuple;

create table batches (test text, run int, key text, step int, ms numeric, wal_bytes bigint, index_bytes bigint);
create table sizes (key text, index_bytes bigint, fill_percent numeric, leaf_pages bigint);
create table lookups (cache text, run int, key text, pages_read bigint, pages_cached bigint, ms numeric, jit_ms numeric);

create function uuid7(ms bigint) returns uuid language sql volatile parallel safe as $$
  select encode(set_bit(set_bit(overlay(uuid_send(gen_random_uuid()) placing substring(int8send(ms) from 3) from 1 for 6), 52, 1), 53, 1), 'hex')::uuid
$$;

create table keys as
select substring(a::text from 15 for 1) = '7' as version_7,
       substring(a::text from 20 for 1) in ('8', '9', 'a', 'b') as variant_rfc_9562,
       a < b as sorts_by_time
from (select uuid7(1798000000000) as a, uuid7(1798000000001) as b) pair;

create function new_key(key text, step int, batch_rows int) returns text language sql immutable as $$
  select case key
    when 'v4' then 'gen_random_uuid()'
    when 'v7' then format('uuid7(%s + n / 20)', 1798000000000 + step::bigint * (batch_rows / 20))
    when 'bigint' then format('%s::bigint + n', step::bigint * batch_rows)
  end
$$;

create procedure insert_batch(test text, run int, step int, target text, key text, batch_rows int) language plpgsql as $$
declare
  started timestamptz := clock_timestamp();
  wal_start pg_lsn := pg_current_wal_insert_lsn();
begin
  execute format('insert into %I select %s, repeat(''x'', 100) from generate_series(1, %s) n', target, new_key(key, step, batch_rows), batch_rows);
  commit;
  insert into batches values (test, run, key, step, extract(epoch from clock_timestamp() - started) * 1000,
    pg_current_wal_insert_lsn() - wal_start, pg_relation_size((target || '_pkey')::regclass));
  commit;
end $$;

create procedure fill(test text, run int, key text, batch_rows int, batches int) language plpgsql as $$
declare
  target text := 'rows_' || key;
begin
  execute format('drop table if exists %I', target);
  execute format('create table %I (id %s primary key, body text not null)', target, case key when 'bigint' then 'bigint' else 'uuid' end);
  commit;
  checkpoint;
  for step in 1..batches loop
    call insert_batch(test, run, step, target, key, batch_rows);
  end loop;
end $$;

create procedure pick_new_rows(key text, total int, batch_rows int) language plpgsql as $$
begin
  execute format('drop table if exists %I', 'sample_' || key);
  execute format('create table %I as select id from (select id, row_number() over () n from (select id from %I offset %s) newest) numbered where n %% %s = 0',
    'sample_' || key, 'rows_' || key, total - batch_rows / 5, batch_rows / 5000);
  execute format('analyze %I', 'sample_' || key);
end $$;

create function lookup(key text) returns table (pages_read bigint, pages_cached bigint, ms numeric, jit_ms numeric) language plpgsql
  set jit = off set enable_hashjoin = off set enable_mergejoin = off set enable_seqscan = off set max_parallel_workers_per_gather = 0 as $$
declare
  plan json;
begin
  execute format('explain (analyze, buffers, format json) select count(r.body) from %I join %I r using (id)', 'sample_' || key, 'rows_' || key) into plan;
  return query select (plan->0->'Plan'->>'Shared Read Blocks')::bigint, (plan->0->'Plan'->>'Shared Hit Blocks')::bigint, (plan->0->>'Execution Time')::numeric,
    coalesce((plan->0->'JIT'->'Timing'->>'Total')::numeric, 0);
end $$;
