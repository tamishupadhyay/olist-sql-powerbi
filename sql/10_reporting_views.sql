-- 10_reporting_views.sql
-- Reporting layer for Power BI: two views built on the cleaned tables.
--   vw_orders : one row per delivered order (revenue, freight, items, state, region, month,
--               promised/actual delivery days, delay, delay band, late flag, review score)
--   vw_items  : one row per delivered item (category, price, freight, price band)
-- Business logic lives here in SQL, so the dashboard shows exactly the same numbers as the analysis.
-- In Power BI, vw_items links to vw_orders on order_id (many-to-one).


-- ======================================================================================
-- vw_orders: one row per delivered order
-- ======================================================================================

drop view if exists vw_orders;

create view vw_orders as
with order_money as
(
	-- collapse order_items into one row per delivered order (order value, freight, item count)
	select
		o.order_id,
		o.customer_id,
		o.purchase_datetime,
		o.delivered_customer_datetime,
		o.estimated_delivery_datetime,
		o.flag_delivery_missing_dates,
		sum(i.price) as order_value,
		sum(i.freight_value) as freight,
		count(*) as items
	from orders o
	join order_items i on i.order_id = o.order_id
	where o.status = 'delivered'
	group by o.order_id, o.customer_id, o.purchase_datetime, o.delivered_customer_datetime,
	         o.estimated_delivery_datetime, o.flag_delivery_missing_dates
)
select
	m.order_id,
	c.customer_unique_id,
	s.state_name,
	s.region,
	m.order_value,
	m.freight,
	m.items,
	r.avg_review_score as review_score,
	date_trunc('month', m.purchase_datetime)::date as order_month,
	m.estimated_delivery_datetime::date - m.purchase_datetime::date as promised_days,
	-- delivery columns are left NULL for orders with missing delivery dates (flagged in 'orders')
	case
		when m.flag_delivery_missing_dates = true then null
		else m.delivered_customer_datetime::date - m.purchase_datetime::date
	end as delivery_days,
	case
		when m.flag_delivery_missing_dates = true then null
		else m.delivered_customer_datetime::date - m.estimated_delivery_datetime::date
	end as delay_days,
	case
		when m.flag_delivery_missing_dates = true then null
		when m.delivered_customer_datetime::date <= m.estimated_delivery_datetime::date then '1. On time or early'
		when m.delivered_customer_datetime::date - m.estimated_delivery_datetime::date <= 3 then '2. 1–3 days late'
		when m.delivered_customer_datetime::date - m.estimated_delivery_datetime::date <= 10 then '3. 4–10 days late'
		else '4. 10+ days late'
	end as delays_band,
	case
		when m.flag_delivery_missing_dates = true then null
		when m.delivered_customer_datetime::date > m.estimated_delivery_datetime::date then 1
		else 0
	end as is_late
from order_money m
join customers c on c.customer_id = m.customer_id
join states s on s.state_code  = c.customer_state
left join order_reviews r on r.order_id    = m.order_id;   -- left join keeps orders without a review

-- verifying vw_orders
select
	count(*) as rows,
	sum(order_value) as revenue,
	round(avg(is_late) * 100, 2) as late_pct,
	round(avg(review_score), 2) as avg_rating
from vw_orders;

/*
Findings-
1.	96,478 rows (one per delivered order), R$13,221,498.11 revenue, 6.77% late and 4.16 average rating,
	matching the analysis results (sources: Q1, Q2, Q5).
	vw_orders is verified and ready for Power BI.
*/


-- ======================================================================================
-- vw_items: one row per delivered item
-- ======================================================================================

drop view if exists vw_items;

create view vw_items as
select
	i.order_id,
	i.order_item_id,
	coalesce(p.product_category_name, 'unknown') as product_category,   -- products with no category shown as 'unknown'
	i.price,
	i.freight_value,
	case
		when i.price >= 500 then '5. R$500+'
		when i.price >= 200 then '4. R$200–500'
		when i.price >= 100 then '3. R$100–200'
		when i.price >= 50  then '2. R$50–100'
		else '1. Under R$50'
	end as price_band
from order_items i
join orders o            on o.order_id   = i.order_id
left join products_eng p on p.product_id = i.product_id
where o.status = 'delivered';

-- verifying vw_items
select
	count(*) as rows,
	sum(price) as revenue,
	sum(freight_value) as freight
from vw_items;

/*
Findings-
1.	110,197 rows (one per delivered item), R$13,221,498.11 revenue and R$2,198,275.64 freight,
	matching Q2. vw_items is verified and ready for Power BI.
*/