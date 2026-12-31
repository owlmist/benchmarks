call fill('size', 1, 'bigint', :batch_rows, 20);
call fill('size', 1, 'v7', :batch_rows, 20);
call fill('size', 1, 'v4', :batch_rows, 20);

insert into sizes
select key, index_size, avg_leaf_density, leaf_pages
from unnest(array['bigint', 'v7', 'v4']) key, pgstatindex('rows_' || key || '_pkey');
