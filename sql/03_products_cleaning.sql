-- 03_products_cleaning.sql
/*
Loads olist_products_dataset.csv, profiles missing listing info, dimensions and zero weights, 
builds products_stg and products (with quality flags), then loads the category translation file, 
fills 2 missing translations, and builds the final 'products_eng' table with English category names.
*/
-- creating a raw table 'products_raw' for products

drop table if exists products_raw;

create table products_raw
(
product_id text,
product_category_name text,
product_name_length text,	-- renamed correctly
product_description_length text,	--renamed correctly
product_photos_qtty text,	--renamed to qtty for convenience
product_weight_grams text,
product_length_cm text,
product_height_cm text,
product_width_cm text
);
select*from products_raw;

--inserting values into products_raw

copy products_raw (product_id,product_category_name,product_name_length,product_description_length,product_photos_qtty,product_weight_grams,product_length_cm,product_height_cm,product_width_cm)
from 'path/to/olist_products_dataset.csv'
csv header;
select*from products_raw;

-- checking for uniqueness
select
        count(*) as total_rows,
        count(product_id) as total_products_available,
        count(distinct(product_id)) as total_number_of_distinct_products
from products_raw;

/*
Findings-
1.	There are a total of 32951 rows. All rows have distinct products, totalling 32951.
*/

-- checking NULLs in each column
select
        count(*) filter (where product_category_name is null) as no_product_category_names_available,
        count(*) filter (where product_name_length is null) as null_name_lengths,
        count(*) filter (where product_description_length is null) as null_description_lengths,
        count(*) filter (where product_photos_qtty is null) as no_photos_available,
        count(*) filter (where product_weight_grams is null) as no_weight_mentioned,
        count(*) filter (where product_length_cm is null) as no_lengths_mentioned,
        count(*) filter (where product_height_cm is null) as no_heights_mentioned,
        count(*) filter (where product_width_cm is null) as no_widths_mentioned
from products_raw;

/*
Finding A-
1.	product category names for 610 items is not available. These are likely the same products 
        whose name lengths, descriptions and photos are also not available. Needs to be verified.
2.	there are 2 products (likely to be the same) whose dimensions are not mentioned. Needs to be verified.
*/


--verification of point 1 of Finding A
with no_category_names as
(
        select
                *
        from products_raw
        where product_category_name is null
)
select
        *
from no_category_names
where 
        (product_category_name is null) and
        (product_name_length is null) and
        (product_description_length is null) and
        (product_photos_qtty is null);

-- verification of point 2 of Finding A
with no_weights as
(
        select
                *
        from products_raw
        where product_weight_grams is null
)
select
        *
from no_weights
where 
        (product_weight_grams is null) and
        (product_length_cm is null) and
        (product_height_cm is null) and
        (product_width_cm is null);

/*
Findings-
1.	Point 1 of Finding A verified. There are 610 products whose name_lengths, descriptions and photos are not available.
2.	Point 2 of Finding A verified. There are 2 products whose dimensions are not available on the website.
3.	1 product has no information other than its product_id. It's one of the 2 products missing dimensions, 
        and it's also among the 610 missing listing information.
*/

-- inspecting the product_photos_qtty columns. Does it have 'null' and '0' cells? That should mean the same things
select
        count(*) as total_rows,
        count(*) filter (where product_photos_qtty is null) as null_photo_qtty,
        count(*) filter (where product_photos_qtty::numeric=0) as zero_photos_mentioned
from products_raw;

/*
Findings-
1. There are 610 products which have photos missing. The table has null values. It doesn't specifically mention 0.
*/

-- checking if all the supposedly numeric values are actually positive numeric values or not

select
        max(product_name_length::numeric) as max_length_of_name,
        min(product_name_length::numeric) as min_length_of_name,
        max(product_description_length::numeric) as max_product_description_length,
        min(product_description_length::numeric) as min_product_description_length,
        max(product_photos_qtty::numeric) as max_product_photos_qtty,
        min(product_photos_qtty::numeric) as min_product_photos_qtty,
        max(product_weight_grams::numeric) as max_product_weight_grams,
        min(product_weight_grams::numeric) as min_product_weight_grams,
        max(product_length_cm::numeric) as max_product_length_cm,
        min(product_length_cm::numeric) as min_product_length_cm,
        max(product_height_cm::numeric) as max_product_height_cm,
        min(product_height_cm::numeric) as min_product_height_cm,
        max(product_width_cm::numeric) as max_product_width_cm,
        min(product_width_cm::numeric) as min_product_width_cm
from products_raw;

/*
Findings-
1.	Every description, length and dimension seems to be in order except weight. It has one or more than one
        rows which have products whose weights have been mentioned as zero. (needs further inspection)
*/

--checking which and how many products have weight=0 mentioned in the listings.
select
        *
from products_raw
where product_weight_grams='0';

/*
Findings-
1. There are 4 distinct products whose weights are mentioned as '0'.
*/

--counting the total distinct names of products available
select
        count(distinct(product_category_name))
from products_raw;

/*
Findings-
1. There are 73 distinct product categories.
*/

-- creating the staging table products_stg

drop table if exists products_stg;

create table products_stg
(
product_id varchar(32) primary key,
product_category_name text,
product_name_length numeric,
product_description_length numeric,
product_photos_qtty numeric,
product_weight_grams numeric,
product_length_cm numeric,
product_height_cm numeric,
product_width_cm numeric
);

select*from products_stg;

-- inserting cleaned values from products_raw into products_stg

insert into products_stg
select
        product_id::varchar(32) as product_id,
        lower(trim(product_category_name::text)) as product_category_name,
        product_name_length::numeric as product_name_length,
        product_description_length::numeric as product_description_length,
        product_photos_qtty::numeric as product_photos_qtty,
        product_weight_grams::numeric as product_weight_grams,
        product_length_cm::numeric as product_length_cm,
        product_height_cm::numeric as product_height_cm,
        product_width_cm::numeric as product_width_cm
from products_raw;

select * from products_stg;

--now creating the finally cleaned table called products

drop table if exists products;

create table products (like products_stg including all);
select*from products;

alter table products
        add column flag_missing_listing_info boolean,	--listing info: name, name length, description length, photos
        add column flag_missing_dimensions boolean,	--dimensions: length, height, width
        add column flag_weight_is_zero boolean;

select*from products;

with flag_checked as 
(
        select
                *,
                case
                        when (product_category_name is null) and (product_name_length is null) and (product_description_length is null) and (product_photos_qtty is null) then true
                        else false
                end as flag_missing_listing_info,
                case 
                        when (product_length_cm is null) and (product_height_cm is null) and (product_width_cm is null) then true
                        else false
                end as flag_missing_dimensions,
                case
                        when product_weight_grams=0 then true
                        else false
                end as flag_weight_is_zero
        from products_stg
)
insert into products
select
        *
from flag_checked;

select*from products;

-- verifying our table
select
        count(*) as total_rows,                                                         
        count(*) filter (where flag_missing_listing_info) as missing_listing_info,      
        count(*) filter (where flag_missing_dimensions) as missing_dimensions,        
        count(*) filter (where flag_weight_is_zero) as zero_weight,               
        count(*) filter (where flag_missing_listing_info is null
                            or flag_missing_dimensions is null
                            or flag_weight_is_zero is null) as null_flags               
from products;

/*
Findings-
1.	32,951 rows: 610 products flagged for missing listing info, 2 for missing dimensions,
	4 for zero weight, and no NULL flags. Matches the profiling findings.
*/

-- ======================================================
-- Part 2: category translation and final products_eng table
-- ======================================================

-- creating a raw table 'tproducts_raw' for product category names table

drop table if exists tproducts_raw;

create table tproducts_raw
(
product_category_name text,
product_category_name_english text
);
select*from tproducts_raw;

-- inserting values in our table

copy tproducts_raw(product_category_name,product_category_name_english)
from 'D:\LAZARUS\Portfolio Projects\Project 2 (SQL Cleaning and Analysis + PowerBI)\Olist\product_category_name_translation.csv'
csv header;
select*from tproducts_raw;

--checking for uniqueness
select
        count(*),
        count(distinct(product_category_name)) as total_distinct_names,
        count(distinct(product_category_name_english)) as total_distinct_english_names
from tproducts_raw;

/*
Finding-
1.	there are 71 rows, each containing a distinct product category name.
2. Since there are 71 rows and there are 71 distinct product category names, no cell is null.
*/

--creating the final tproducts table (both columns will still be text, so no change of data types needed here)
drop table if exists tproducts;

create table tproducts
(
product_category_name text primary key,
product_category_name_english text
);

select* from tproducts;

insert into tproducts
select
        lower(trim(product_category_name)) as product_category_name,
        lower(trim(product_category_name_english)) as product_category_name_english
from tproducts_raw;

select*from tproducts;

--now we check if there are products in 'products' table which have no translation in the 'tproducts' table

select
        count(distinct((p.product_category_name))),
        count(distinct((t.product_category_name_english)))
from products p
left join tproducts t on t.product_category_name=p.product_category_name;

/*
Findings-
1.	There are 73 distinct product category names in the 'products' table, but there are only 71 distinct product
        category names in the 'tproducts' table. Further inspection needed which are those 2 products in 'products' 
        table which are not there in the 'tproducts table'
*/

select
        distinct(p.product_category_name)
from products p
left join tproducts t on t.product_category_name=p.product_category_name
where p.product_category_name is not null and t.product_category_name is null;

/*
Findings-
There are 2 product_category names which don't find mention in the tproducts table-
1. portateis_cozinha_e_preparadores_de_alimentos
2. pc_gamer
*/

/*
manually searching for these product names online to get their english translations-
1.	'portateis_cozinha_e_preparadores_de_alimentos' means 'portable kitchen (appliances) and food preparers'
2.	'pc_gamer' means 'gaming pc'
*/

--now we update our tproducts table by inserting these 2 names and their english translations

insert into tproducts (product_category_name,product_category_name_english)
values ('pc_gamer','gaming_pc'),
        ('portateis_cozinha_e_preparadores_de_alimentos','portable_kitchen_and_food_preparers');

--creating a new 'products_eng' table in which we will join our products table but we'll have english names of product categories

drop table if exists products_eng;

create table products_eng (like products including all);

insert into products_eng
select
        p.product_id,
        t.product_category_name_english,
        p.product_name_length,
        p.product_description_length,
        p.product_photos_qtty,
        p.product_weight_grams,
        p.product_length_cm,
        p.product_height_cm,
        p.product_width_cm,
        p.flag_missing_listing_info,
        flag_missing_dimensions,
        flag_weight_is_zero
from products p
left join tproducts t on t.product_category_name=p.product_category_name;

