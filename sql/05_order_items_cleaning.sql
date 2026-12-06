-- 05_order_items_cleaning.sql
/*
Loads olist_order_items_dataset.csv, profiles keys, prices, freight and shipping dates,
then builds the final 'order_items' table (composite key, flag for shipping dates after 2018).
*/

--creating 'order_items_raw' for order_items table

drop table if exists order_items_raw;

create table order_items_raw
(
order_id text,
order_item_id text,
product_id text,
seller_id text,
shipping_limit_date text,
price text,
freight_value text
);

select*from order_items_raw;

-- importing data into our raw table

copy order_items_raw
from 'path/to/olist_order_items_dataset.csv'
csv header;
select*from order_items_raw;

-- checking row count and NULLs in each column

select
        count(*),
        count(*) filter (where order_id is null) as null_order_id,
        count(*) filter (where order_item_id is null) as null_order_item_id,
        count(*) filter (where product_id is null) as null_product_id,
        count(*) filter (where seller_id is null) as null_seller_id,
        count(*) filter (where shipping_limit_date is null) as null_shipping_limit_date,
        count(*) filter (where price is null) as null_price,
        count(*) filter (where freight_value is null) as null_freight_value
from order_items_raw;

/*
Findings-
1.	There are a total of 112650 rows, meaning there will be 112650 items that were ordered.
2.	No column has null value.
*/

--inspecting total number of distinct orders placed

select
        count(distinct(order_id)) as total_distinct_orders,
        count(*) filter (where order_item_id::numeric >1)
from order_items_raw;

/*
Findings-
1.	There are 98666 unique orders. This means that 112650-98666=13984 item rows (as verified above)
        are within those unique orders which contain multiple items.
2.	Important: The 'orders' table had 99441 unique orders, but the 'order_items' has 98666 unique orders.
        This is a gap of 775 orders (99441-98666). These may be undelivered,canceled,returned, etc. 
        These need to be checked later using the joins.
*/

-- checking if every order_id paired with order_item_id is unique or not

with unique_id as
(
        select
                concat(order_id,'-',order_item_id) as order_and_item_id
        from order_items_raw
)
select 
        order_and_item_id,
        count(*)
from unique_id
group by order_and_item_id
having count(*)>1;

/*
Findings-
1.	 As expected, every order_id paired with order_item_id is unique.
*/
        
-- checking if the price and freight columns have all numeric values

select
        count(*) as total_rows,
        count(price::numeric) as total_numeric_prices,
        count(price::numeric) filter (where price::numeric<0) as total_negative_prices,
        count(price::numeric) filter (where price::numeric=0) as total_zero_prices,
        count(freight_value::numeric) as total_numeric_freight_values,
        count(freight_value::numeric) filter (where freight_value::numeric<0) as total_negative_freight_values,
        count(freight_value::numeric) filter (where freight_value::numeric=0) as total_zero_freight_values
from order_items_raw;

/*
Findings-
1.	Since above query doesn't throw error, it means that all prices and freight_values are numbers
2.	All prices are greater than zero.
3.	Although we don't have any freight value less than zero, but there 
        are 383 items for which freight values are zero-likely free shipping items. No need to be flagged.
*/

-- cheking all the product_id and seller_id lengths

select
        length(product_id) as length_prod_id,
        count(*) as number_of_occurances_length_prod_id,
        length(seller_id) as length_seller_id,
        count(*) as number_of_occurances_length_seller_id
from order_items_raw
group by length_prod_id,length_seller_id;

/*
Findings-
1. All product_id and seller_id cells have 32 characters length as expected.
*/

--checking the pattern of the shipping date

select
        regexp_replace(trim(shipping_limit_date),'\d','9','g') as pattern,
        count(*)
from order_items_raw
group by pattern;

/*
Findings-
1.	All the dates follow the same timestamp pattern.
*/

--checking if all the dates in the table are as expected (within the 2016-2018 years)
select
        min(shipping_limit_date::timestamp) as earliest,
        max(shipping_limit_date::timestamp) as latest
from order_items_raw;

/*
Findings-
1. There are dates beyond 2018. Investigated below...
*/

-- investigating further into dates that are beyond 2018

select
        count(*) as dates_after_2018,
        min(shipping_limit_date::timestamp) as earliest_date_post_2018,
        max(shipping_limit_date::timestamp) as latest_date_post_2018
from order_items_raw
where shipping_limit_date::timestamp>='2019-01-01';

/*
Findings-
1.	There are 4 instances where the dates are beyond 2018. Likely an error. These need to be flagged.
*/

-- checking price and freight ranges (looking for extreme values)
select
        min(price::numeric) as min_price,
        max(price::numeric) as max_price,
        min(freight_value::numeric) as min_freight,
        max(freight_value::numeric) as max_freight
from order_items_raw;

/*
Finding-
1.	Prices range from R$0.85 to R$6,735.00 and freight from R$0.00 to R$409.68. 
        Extremes are plausible, so we won't treat these as errors.
*/

-- checking if all rows of order_item_id columns are whole numbers
select
        count(order_item_id::numeric) as check_num,
        count(*) filter (where order_item_id like '%.%') as total_decimal_numbers
from order_items_raw;

/*
Findings-
1.	 No item numbers are decimals.
*/

-- now creating the final 'order_items' table

drop table if exists order_items;

create table order_items
(
order_id varchar(32),
order_item_id int not null,
product_id varchar(32) not null,
seller_id varchar(32) not null,
shipping_limit_date timestamp not null,
price numeric(10,2) not null,
freight_value numeric(10,2) not null,
flag_shipping_limit_date_after_2018 boolean,
primary key (order_id, order_item_id)	-- order_id and order_item_id together act as one primary key
);

select*from order_items;

-- now inserting the values

with staging_table as
(
        select
        order_id::varchar(32),
        order_item_id::int,
        product_id::varchar(32),
        seller_id::varchar(32),
        shipping_limit_date::timestamp,
        price::numeric(10,2),
        freight_value::numeric(10,2),
        case
                when shipping_limit_date::timestamp>='2019-01-01' then true
                else false
        end::boolean as flag_shipping_limit_date_after_2018
from order_items_raw
)
insert into order_items
select * from staging_table;

--final verification
select
        count(*) as total_rows,
        count(*) filter (where shipping_limit_date>='2019-01-01') as total_dates_beyond_2018,
        count(distinct(order_id)) as total_distinct_orders
from order_items;

/*
Findings-
1.	112,650 rows, 98,666 distinct orders and 4 shipping dates after 2018, matching the profiling of order_items_raw.
	The final 'order_items' table is verified and ready for analysis.
*/