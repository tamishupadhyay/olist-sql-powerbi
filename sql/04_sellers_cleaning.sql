-- 04_sellers_cleaning.sql
/*
Loads olist_sellers_dataset.csv, profiles uniqueness, zip codes, cities and states,
then builds the final 'sellers' table (no staging needed; seller_city left uncleaned by design).
*/
-- creating 'sellers_raw' table for importing sellers table data as text

drop table if exists sellers_raw;

create table sellers_raw
(
seller_id text,
seller_zip_prefix text,
seller_city text,
seller_state text
);
select*from sellers_raw;

--inserting values in sellers_raw from csv file

copy sellers_raw
from 'path/to/olist_sellers_dataset.csv'
csv header;
select*from sellers_raw;

-- checking basic completeness

select
        count(*) as total_rows,
        count(*) filter (where seller_id is null) as null_seller_id,
        count(*) filter (where seller_zip_prefix is null) as null_seller_zip_prefix,
        count(*) filter (where seller_city is null) as null_seller_city,
        count(*) filter (where seller_state is null) as null_seller_state
from sellers_raw;

/*
Findings-
1.	There are 3095 rows in our table.
2.	No cell in the table is a null.
*/

-- checking uniqueness of cells

select
        count(*) as total_rows,
        count(distinct(seller_id)) as total_distinct_seller_id,
        count(distinct(seller_zip_prefix)) as total_distinct_seller_zip_prefix,
        count(distinct(seller_city)) as total_distinct_seller_city,
        count(distinct(seller_state)) as total_distinct_seller_states
from sellers_raw;

/*
Findings-
1.	There are total of 3095 rows and there are total of 3095 unique sellers.
2.	The total_distinct_zip is different from total_distinct_seller_id, meaning that 
        multiple sellers might be sharing same zip_prefix. The same is true for seller_city and seller_states.
*/

-- observing zip column for any anomalies

select
        distinct(seller_zip_prefix)
from sellers_raw
where length(seller_zip_prefix)!=5;

/*
Findings-
1. All seller_zip_prefix have 5 characters
*/

-- observing city column for any anomalies

select
        distinct(seller_city)
from sellers_raw
order by seller_city;

/*
Findings-
1.	Total 611 distinct cities present, but multiple irregularities observed in seller_city-numbers in cells,spelling issues,etc.
        Still, we'll leave the seller_city column uncleaned since our analysis will use the states (seller_state).
        Hence, no flagging needed in the final table of sellers.
*/

-- checking seller_state column for discrepancies

select
        distinct(seller_state)
from sellers_raw;

/*
Findings-
1.	 23 distinct values, all valid 2-letter uppercase Brazilian state codes. No cleaning required.
*/

-- further analysing seller_state for trends

select
        seller_state,
        count(*) as number_of_sellers,
        round(100*count(*)/sum(count(*))over(),2) as percent_of_total
from sellers_raw
group by seller_state
order by count(*) desc;

/*
Findings-
1.	Out of the 23 states, 1849 (~60%) sellers are in SP.
2.	SP+PR make around 70% of the sellers.
*/

/*
Conclusions from sellers_raw:
-- no NULLs, all seller_ids unique, zips all 5 characters, states valid
-- seller_city has irregular values but is left uncleaned (analysis uses seller_state)
-- no flagging needed, so no staging table; loading directly into the final 'sellers' table
*/

-- moving to creation of 'sellers' final table directly

drop table if exists sellers;

create table sellers
(
seller_id varchar(32) primary key,
seller_zip_prefix varchar(5) not null,
seller_city text,
seller_state varchar(2) not null
);
select*from sellers;

--inserting data into 'sellers' from 'sellers_raw'

insert into sellers
select
        seller_id,
        seller_zip_prefix,
        trim(seller_city),
        seller_state
from sellers_raw;

select*from sellers;

-- verifying the final sellers table
select
	count(*) as total_rows,
	count(distinct seller_id) as sellers,
	count(distinct seller_state) as states
from sellers;

/*
Findings-
1.	3,095 rows, 3,095 unique sellers and 23 states, matching the profiling of sellers_raw.
	The final 'sellers' table is verified and ready for analysis.
*/