drop table if exists rows_bigint, rows_v7, rows_v4;
create table rows_v7 as select uuid7(1798000000000 + n / 20) as id, repeat('x', 100) as body from generate_series(1, :batch_rows * 50) n;
create table rows_v4 as select gen_random_uuid() as id, repeat('x', 100) as body from generate_series(1, :batch_rows * 50) n;
alter table rows_v7 add primary key (id);
alter table rows_v4 add primary key (id);
vacuum analyze rows_v7, rows_v4;
call pick_new_rows('v7', :batch_rows * 50, :batch_rows);
call pick_new_rows('v4', :batch_rows * 50, :batch_rows);
