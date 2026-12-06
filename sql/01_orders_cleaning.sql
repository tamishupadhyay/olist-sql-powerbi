-- 01_orders_cleaning.sql
-- Loads olist_orders_dataset.csv into a raw text table, profiles it for nulls, status/date consistency and date sequence, then builds orders_stg (typed) and orders (typed + quality flags).

-- creating a raw table 'orders_raw' for orders

drop table if exists orders_raw;

create table orders_raw
(
order_id text,
customer_id text,
status text,
purchase_datetime text,
approved_datetime text,
delivered_carrier_datetime text,
delivered_customer_datetime text,
estimated_delivery_datetime text
);
select*from orders_raw;

-- inserting values in orders_raw
copy orders_raw (order_id,customer_id,status,purchase_datetime,approved_datetime,delivered_carrier_datetime,delivered_customer_datetime,estimated_delivery_datetime)
from 'path/to/olist_orders_dataset.csv'
delimiter ','
csv header;
select*from orders_raw;

-- verifying datatypes of our staging table orders_raw
SELECT column_name, data_type
FROM information_schema.columns
WHERE table_name = 'orders_raw'
ORDER BY ordinal_position;

-- checking order uniqueness
select
        count(*) as total_rows,
        count(distinct(order_id)) as unique_orders
from orders_raw;

/*
Findings-
1.	All the 99441 orders in the orders_raw are unique.
*/

-- checking for null values in orders_raw
select
        count(*) as total_rows,
        count(*) filter (where order_id is null) as null_order_id,
        count(*) filter (where customer_id is null) as null_customer_id,
        count(*) filter (where status is null) as null_status,
        count(*) filter (where purchase_datetime is null) as null_purchase_date_time,
        count(*) filter (where approved_datetime is null) as null_approved_datetime,
        count(*) filter (where delivered_carrier_datetime is null) as null_delivered_carrier_datetime,
        count(*) filter (where delivered_customer_datetime is null) as null_delivered_customer_datetime,
        count(*) filter (where estimated_delivery_datetime is null) as null_estimated_delivery_datetime
from orders_raw;

-- breaking down rows by 'status' to check cleanliness of data
select
        status,
        count(*) as total_orders,
        count(*) filter (where approved_datetime is null) as null_approved_datetime,
        count(*) filter (where delivered_carrier_datetime is null) as null_delivered_carrier_datetime,
        count(*) filter (where delivered_customer_datetime is null) as null_delivered_customer_datetime,
        count(*) filter (where estimated_delivery_datetime is null) as null_estimated_delivery_datetime
from orders_raw
group by status;

/*
Findings-
1.	8 delivered orders have no customer delivery date.
2.	2 delivered orders have no carrier date.
3.	14 delivered orders have no approval date.
4.	Out of 625 canceled orders, 619 never reached the customer (as can be seen). The remaining (625-619=6) orders 
        are showing as cancelled probably they were cancelled after delivery.
*/

-- checking anomalies in data
select
        *
from orders_raw
where
        (status='delivered') and
        (purchase_datetime is null or 
        approved_datetime is null or 
        delivered_carrier_datetime is null or 
        delivered_customer_datetime is null or 
        estimated_delivery_datetime is null);

/*
Findings-
1.	On 17th, 18th and 19th Feb2017 dates, the system saves the purchase datetime but does not save the approval datetime.
        This is probably a system logging issue. There are 14 instances of this.
2.	There are 2 instances when the order status is delivered but the carrier datetime hasn't been recorded or saved.
3.	8 orders are showing as 'delivered' but the customer datetime is missing. Likely a logging issue. 
*/

-- checking the dates pattern if it needs cleaning
select
        regexp_replace(trim(purchase_datetime),'\d','9','g') as pattern,
        count(*) as rows,
        min(purchase_datetime) as example
from orders_raw
group by pattern
order by rows desc;

/*
Findings-
1.	All the 99441 rows have dates in the same pattern for purchase date. Hence it can be assumed that all the timestamps
        are of the same pattern too since this is a system generated data.
*/

-- checking the dates sequence if there is an anomaly
select
        count(*) as total_rows,
        count(*) filter (where purchase_datetime::timestamp > approved_datetime::timestamp) as approved_evenb4_purchase,
        count(*) filter (where delivered_carrier_datetime::timestamp < approved_datetime::timestamp) as delivered_to_carrier_b4_approval,
        count(*) filter (where delivered_carrier_datetime::timestamp < purchase_datetime::timestamp) as delivered_to_carrier_b4_purchase,
        count(*) filter (where delivered_customer_datetime::timestamp < delivered_carrier_datetime::timestamp) as delivered_to_customer_b4_carrier,
        count(*) filter (where delivered_customer_datetime::timestamp < purchase_datetime::timestamp) as delivered_2_customer_b4_purchase,
        count(*) filter (where estimated_delivery_datetime::timestamp < purchase_datetime::timestamp) as estimated_delivery_b4_purchase
from orders_raw;

/*
Findings-
1.	Out of data for 99441 orders, 1359 (1.4%) are showing as delivered to carrier before the payment was approved. 
        This can likely happen if payment for an order is approved in batches.
2.	166 orders are showing as delivered to the carrier even before purchase. This is impossible (the order cannot ship before being purchased).
        This shows logging/data-entry error in carrier timestamp.
3.	23 orders show as received by the customer even before they were received by the carrier. This is likely an error.
*/

-- before creating the staging table, we'll check for the length of characters needed by columns

select
        max(length(order_id)),
        max(length(customer_id)),
        max(length(status))
from orders_raw;

/*
Findings-
1.	All order and customer IDs are 32 characters long hex-codes provided by Olist to keep the identities as secret.
2.	Status have a max characters of 11.
*/

-- creating a staging table 'orders_stg'

drop table if exists orders_stg;

create table orders_stg
(
        order_id varchar(32) primary key,
        customer_id varchar(32) not null,
        status varchar(15) check (status in ('shipped','unavailable','invoiced','created','approved','processing','delivered','canceled')),
        purchase_datetime timestamp,
        approved_datetime timestamp,
        delivered_carrier_datetime timestamp,
        delivered_customer_datetime timestamp,
        estimated_delivery_datetime timestamp
);
select*from orders_stg;

-- starting to insert clean data into orders_stg

insert into orders_stg
select
        trim(order_id)::varchar(32) as order_id,
        trim(customer_id)::varchar(32) as customer_id,
        lower(trim(status))::varchar(15) as status,
        trim(purchase_datetime)::timestamp as purchase_datetime,
        trim(approved_datetime)::timestamp as approved_datetime,
        trim(delivered_carrier_datetime)::timestamp as delivered_carrier_datetime,
        trim(delivered_customer_datetime)::timestamp as delivered_customer_datetime,
        trim(estimated_delivery_datetime)::timestamp as estimated_delivery_datetime
from orders_raw;

select*from orders_stg;

--now creating the finally cleaned table 'orders' with quality flag columns

drop table if exists orders;

create table orders (like orders_stg including all);
select*from orders;

alter table orders 
        add column flag_delivery_missing_dates boolean,
        add column flag_carrierdt_before_approvaldt boolean,
        add column flag_carrierdt_before_purchase_dt boolean,
        add column flag_delivereddt_before_carrierdt boolean,
        add column flag_canceled_after_delivery boolean;
select*from orders;

with flag_checked as
(
        SELECT
            *,
                
            case
                when status = 'delivered'
                and (
                    approved_datetime is null
                    or delivered_carrier_datetime is null
                    or delivered_customer_datetime is null
                )
                then true
                else false
            end::boolean as flag_delivery_missing_dates,
        
                case
                when delivered_carrier_datetime<approved_datetime then true
                else false
            end::boolean as flag_carrierdt_before_approvaldt,
        
                case
                        when delivered_carrier_datetime<purchase_datetime then true
                        else false
                end::boolean as flag_carrierdt_before_purchase_dt,
        
                case
                        when delivered_customer_datetime<delivered_carrier_datetime then true
                        else false
                end::boolean as flag_delivereddt_before_carrierdt,
        
                case
                        when status='canceled' and delivered_customer_datetime is not null then true
                        else false
                end::boolean as flag_canceled_after_delivery
        from orders_stg
)
insert into orders
select
        order_id,customer_id,status,purchase_datetime,approved_datetime,delivered_carrier_datetime,delivered_customer_datetime,estimated_delivery_datetime,flag_delivery_missing_dates,flag_carrierdt_before_approvaldt,flag_carrierdt_before_purchase_dt,flag_delivereddt_before_carrierdt,flag_canceled_after_delivery
from flag_checked;

select*from orders;

--final verification of flags in 'orders' table if they match the gathered findings

select
        count(*) as total_rows,
        count(*) filter (where flag_delivery_missing_dates)       as missing_dates,
        count(*) filter (where flag_carrierdt_before_approvaldt)  as carrier_b4_approval,
        count(*) filter (where flag_carrierdt_before_purchase_dt) as carrier_b4_purchase,
        count(*) filter (where flag_delivereddt_before_carrierdt) as delivered_b4_carrier,
        count(*) filter (where flag_canceled_after_delivery)      as canceled_after_delivery
from orders;

/*
Findings-
1.	All flag counts match the profiling findings (23 / 1359 / 166 / 23 / 6) across 99,441 rows.
	The final 'orders' table is verified and ready for analysis.
*/
