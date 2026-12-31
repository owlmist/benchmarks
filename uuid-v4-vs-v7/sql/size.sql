call fill('size', 1, 'bigint', :batch_rows, 20);
call fill('size', 1, 'v7', :batch_rows, 20);
call fill('size', 1, 'v4', :batch_rows, 20);

insert into sizes
select key, index_size, avg_leaf_density, leaf_pages
from unnest(array['bigint', 'v7', 'v4']) key, pgstatindex('rows_' || key || '_pkey');

call pick_new_rows('v4', :batch_rows * 20, :batch_rows);
call pick_new_rows('v7', :batch_rows * 20, :batch_rows);
insert into lookups select 'warm', 1, 'v7', * from lookup('v7');
insert into lookups select 'warm', 1, 'v4', * from lookup('v4');
