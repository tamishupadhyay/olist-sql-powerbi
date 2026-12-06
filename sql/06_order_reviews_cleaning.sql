-- 06_order_reviews_cleaning.sql

/*
Loads olist_order_reviews_dataset.csv, profiles scores and duplicates, then builds the final
'order_reviews' table: one row per order, with scores averaged where an order has several reviews.
*/

--creating table 'order_reviews_raw'

drop table if exists order_reviews_raw;

create table order_reviews_raw
(
review_id text,
order_id text,
review_score text,
review_comment_title text,
review_comment_message text,
review_creation_date text,
review_answer_timestamp text
);
select*from order_reviews_raw;

--inserting values in 'order_reviews_raw' table

copy order_reviews_raw
from 'path/to/olist_order_reviews_dataset.csv'
csv header;
select*from order_reviews_raw;

/*
Only order_id and review_score are needed for the analysis; review_id is used only to check duplicates.
The comment and date columns are loaded but not cleaned or used.
*/

-- checking completeness

select
        count(*),
        count(*) filter (where review_id is null) as null_review_id,
        count(*) filter (where order_id is null) as null_order_id,
        count(*) filter (where review_score is null) as null_review_score
from order_reviews_raw;

/*
Findings-
1.	there are 99224 rows in this table.
2.	no review_id, order_id and review_score cell is NULL.
*/

-- checking if both review_id and order_id have 32 characters each (expected)

select
        length(review_id),
        count(*)
from order_reviews_raw
group by length(review_id);

select
        length(order_id),
        count(*)
from order_reviews_raw
group by length(order_id);

/*
Findings-
1.	All the values in review_id and order_id columns are 32 characters long.
*/

-- checking if all the review scores are numeric, positive and under 5

select
        count(*) as total_rows,
        count(*) filter (where review_score::numeric>5) as review_score_exceeds_5,
        count(*) filter (where review_score::numeric<0) as review_score_below_0
from order_reviews_raw;

/*
Findings-
1.	Only the values 1, 2, 3, 4 and 5 appear; no zeros, decimals or out-of-range scores.
*/

-- checking how frequently certain review_scores occur
select
        review_score,
        count(*),
        round(count(*)*100.0/sum(count(*))over(),0) as percentage_share
from order_reviews_raw
group by review_score
order by percentage_share desc;

/*
Findings-
1.	Review score of 5 has been given by around 58% reviews. Review of 5 and 4 together make around 77% of the total reviews.
*/

-- checking for duplicates in the table

select
        count(*) as total_rows,
        count(distinct(review_id)) as total_distinct_review_ids,
        count(distinct(order_id)) as total_distinct_order_ids
from order_reviews_raw;

/*
Findings-
1.	There are 98410 distinct review ids. There are 99224-98410=814 extra rows. But we are not 
        concerned about that for our purpose.
2.	There are 98673 distinct order ids. This means there are 99224-98673=551 extra rows. This means
        that some customers have again given scores for the same order likely at a later date.
*/

-- we'll group the order_ids and calculate the average of review scores We'll just use that in our final table.

select
        order_id,
        round(avg(review_score::numeric),2) as avg_review_score
from order_reviews_raw
group by order_id;

-- creating the order_reviews table

drop table if exists order_reviews;

create table order_reviews
(
        order_id varchar(32) primary key,
        avg_review_score numeric(3,2) not null
);

insert into order_reviews (order_id, avg_review_score)
select
        order_id,
        round(avg(review_score::numeric), 2)
from order_reviews_raw
group by order_id;

select*from order_reviews;

-- verifying the final order_reviews table
select
	count(*) as total_rows,
	min(avg_review_score) as min_score,
	max(avg_review_score) as max_score
from order_reviews;

-- every reviewed order should exist in orders
select count(*) as reviews_without_order
from order_reviews r
left join orders o on r.order_id = o.order_id
where o.order_id is null;

/*
Findings-
1.	98,673 rows (one per reviewed order), with scores from 1.00 to 5.00, and every review links to an existing order.
	The final 'order_reviews' table is verified and ready for analysis.
*/