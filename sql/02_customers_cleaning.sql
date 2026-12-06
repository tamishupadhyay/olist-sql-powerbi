-- 02_customers_cleaning.sql
-- Loads olist_customers_dataset.csv into a raw text table, profiles uniqueness, repeat customers, zip codes, states and cities, then builds the final 'customers' table (no staging needed).

-- creating a raw table 'customers_raw' for customers
drop table if exists customers_raw;

create table customers_raw
(
customer_id text,
customer_unique_id text,
customer_zip_code_prefix text,
customer_city text,
customer_state text
);

select*from customers_raw;

-- inserting values into customers_raw from csv file

copy customers_raw from 'path/to/olist_customers_dataset.csv'
csv header;
select*from customers_raw;

-- checking completeness of the data
select
        count(*),
        count(*) filter (where customer_id is null) as null_customer_id,
        count(*) filter (where customer_unique_id is null) as null_customer_unique_id,
        count(*) filter (where customer_zip_code_prefix is null) as null_customer_zip_code_prefix,
        count(*) filter (where customer_city is null) as null_customer_city,
        count(*) filter (where customer_state is null) as null_customer_state
from customers_raw;

/*
Findings-
1.	There are 99441 rows and no cell is null value.
*/


-- checking unique values
select
        count(*),
        count(distinct(customer_id)) as count_of_distinct_customer_id,
        count(distinct(customer_unique_id)) as count_of_distinct_unique_customer_id
from customers_raw;

/*
Findings-
1.	There are 99441 distinct customer_ids associated with 99441 orders.
2.	There are 96096 distinct customer_ids, ie- total unique customers. 
        The remaining (99441-96096=3345) are those orders from customers which placed more than one order.
*/

--finding repeat customers
select 
        customer_unique_id,
        count(*) as total_count
from customers_raw
group by customer_unique_id
having count(*) > 1
order by total_count desc;
/*
Findings-
1.	There are 2997 repeat customers. This means that 3.1% placed more than one order. 96.9% ordered only once.
2.	This also means, 2997+3345=6342 orders are from repeat customers
*/

-- checking issues in the zip code lengths
select
        length(customer_zip_code_prefix) as length_of_zip,
        count(*)
from customers_raw
group by length_of_zip;

/*
Findings-
1.	All the customer_zip lengths are of 5 digits
*/

-- checking issues in customer_state
select
        customer_state,
        count(*) as total_orders,
        round(100.0*count(*)/99441,2) as percentage_share
from customers_raw
group by customer_state
order by count(*) desc;

/*
Findings-
1.	SP state alone has around 41746 orders, meaning 42% of everything ordered on Olist in the given period has gone to SP.
2.	SP+RJ+MG together contribute 66233 orders, meaning nearly 67% of orders have been from these 3 states
*/

-- checking issues in customer_city
select
        count(*)
from customers_raw
where customer_city != lower(customer_city);

/*
Finding-
1. All cities are in lower case
*/


--checking which cities order most
select
        customer_city,
        count(*) as total_orders,
        round(100.0*count(*)/99441,2) as percentage_share
from customers_raw
group by customer_city
order by count(*) desc;

/*
Findings-
1. Nearly 16% orders are from Sao Paulo alone
*/

-- checking character lengths for making the final table
select
        max(length(customer_city)),
        max(length(customer_state))
from customers_raw;

-- checking if every order has a matching customer
select
        count(*)
from orders o
left join customers_raw c on c.customer_id=o.customer_id
where c.customer_id is null;

/*
Finding-
1.	All 99,441 orders have a matching customer_id in customers. 
*/

/*
Conclusions from customers_raw:
--no anomalies found in profiling stage, hence no flagging needed
-- hence, skipping the staging table. Making the final table directly
*/

-- creating the customers table

drop table if exists customers;

create table customers
(
customer_id varchar(32) primary key,
customer_unique_id varchar(32) not null,
customer_zip_code_prefix varchar(5) not null,
customer_city varchar(32) not null,
customer_state varchar(2) not null
);
select*from customers;

--inserting data customers table
insert into customers (customer_id,customer_unique_id,customer_zip_code_prefix,customer_city,customer_state)
select
        trim(customer_id),
        trim(customer_unique_id),
        trim(customer_zip_code_prefix),
        trim(customer_city),
        trim(customer_state)
from customers_raw;

select*from customers;

-- verifying the final customers table
select
	count(*) as total_rows,
	count(distinct customer_unique_id) as unique_customers,
	count(distinct customer_state) as states
from customers;

/*
Findings-
1.	99,441 rows, 96,096 unique customers and 27 states, matching the profiling of customers_raw.
	The final 'customers' table is verified and ready for analysis.
*/