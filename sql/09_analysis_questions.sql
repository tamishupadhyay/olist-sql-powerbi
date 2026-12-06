-- 09_analysis_questions.sql

/*
12 business questions answered on the cleaned tables (delivered orders only unless stated),
each followed by its findings. Trend questions use Jan 2017 – Aug 2018.
*/

/*
1. Order status breakdown. How many orders are in each status, and what % of the total is each?
*/

select
	status,
	count(*) as total_number,
	sum(count(*))over(),
	round(count(*)*100/sum(count(*))over(),2) as percentage_share
from orders
group by status
order by total_number desc;

/*
Findings-
1.	97% of orders were delivered, a strong fulfilment rate.
2.	1,234 orders (1.2%) failed: 625 cancelled + 609 unavailable. Almost half of all
	failures were "unavailable", i.e. the item couldn't be supplied after the customer
	ordered it, which points to seller stock problems rather than customers changing their minds.
3.	The remaining ~1.7% (shipped, invoiced, processing, created, approved) were still
	in progress when the data was captured, so they aren't failures.
*/

--======================================================================================================================

/*
2. Headline KPIs. For delivered orders: total orders, revenue, freight, unique customers, average 
items per order, average review score, and % of orders rated 1–2 stars.
*/

-- Q2a) total delivered orders and unique customers

select
	count(*) as total_delivered_orders,
	count(distinct(c.customer_unique_id)) as total_unique_customers
from orders o
left join customers c on c.customer_id=o.customer_id
where o.status='delivered';

/*
Findings-
1.	Olist delivered 96,478 orders to 93358 unique customers.
2.	93358 is only slightly below 96,478, which means almost every delivered order came from a different person.
	This is consistent with our earlier finding that only 3% customers are the repeat customers.
*/

-- Q2b) revenue, freight, items per order


select
	sum(i.price) as total_revenue,
	sum(i.freight_value) as total_freight,
	count(i.order_item_id) as total_items_ordered,
	round(count(i.order_item_id)*1.0/count(distinct(i.order_id)),2) as avg_items_per_order
from order_items i
left join orders o on o.order_id=i.order_id
where o.status='delivered';

/*
Findings-
1.	Delivered orders generated R$13.22 million in product revenue, plus R$2.20 million in freight
	(freight adds about 17% on top of product value).
2.	110,197 items were delivered, about 1.14 items per order: it means most customers buy a single item.
*/

-- Q2c) review score and low ratings

select
	round(avg(r.avg_review_score),2) as avg_score,
	count(*) filter (where r.avg_review_score<=2) as low_rated_orders,
	round((count(*) filter (where r.avg_review_score<=2))*100.0/count(*),2) as percent_low_rated_orders
from order_reviews r
left join orders o on o.order_id=r.order_id
where o.status='delivered';

/*
Findings-
1.	Delivered orders have an average review score of 4.16 out of 5.
2.	12.77% of delivered orders (12,237) were rated 1–2 stars: roughly 1 in 8 customers
	was clearly dissatisfied even though their order arrived.
*/

--======================================================================================================================

/*
3. Revenue by state. Which are the top 10 customer states by revenue, and what % of the total is each?
*/

select
	c.customer_state,
	s.state_name,
	s.region,
	round(sum(i.price),2) as revenue,
	round(sum(i.price)*100.0/sum(sum(i.price))over(),2) as percentage_share
from order_items i
left join orders o on o.order_id=i.order_id
left join customers c on c.customer_id=o.customer_id
left join states s on s.state_code=c.customer_state
where o.status='delivered'
group by c.customer_state,s.state_code
order by revenue desc limit 10;

/*
Findings-
1.	Revenue is heavily concentrated: São Paulo alone accounts for 38.33%, and the top 3 states
	(São Paulo, Rio de Janeiro, Minas Gerais), all in the Southeast, account for 63.38%.
2.	The top 10 states generate 87.90% of revenue, leaving about 12% for the remaining 17 states. 
*/

--======================================================================================================================

/*
4. Top categories. What are the top 10 categories by revenue, with items sold and average item price?
*/

select
	p.product_category_name,
	sum(i.price) as total_category_revenue,
	round(sum(i.price)*100.0/sum(sum(i.price))over(),2) as percent_share,
	count(*) as total_items_sold_in_this_category,
	round(sum(i.price)*1.0/count(*),2) as avg_item_price
from order_items i
left join products_eng p on p.product_id=i.product_id
left join orders o on o.order_id=i.order_id
where o.status='delivered'
group by p.product_category_name
order by total_category_revenue desc limit 10;

/*
Findings-
1.	health_beauty leads revenue (R$1.23 million), combining high volume (9,465 items) with mid-range prices (R$130).
2.	The top categories earn revenue in two different ways: bed_bath_table sells the most items (10,953)
	at low prices (R$93), while watches_gifts ranks #2 with only 5,859 items because of the highest
	average price (R$199).
3.	The top 10 categories account for ~62% of revenue. Products without a mentioned category did not
	appear in the top 10.
*/

--======================================================================================================================

/*
5. Late deliveries. What % of delivered orders arrived after the estimated date, by state? 
Show the 5 worst states with at least 500 orders.
*/

select
	s.state_name,
	s.region,
	count(*) as total_orders_delivered,
	count(*) filter (where o.estimated_delivery_datetime::date<o.delivered_customer_datetime::date) as late_orders,
	round(count(*) filter (where o.estimated_delivery_datetime::date<o.delivered_customer_datetime::date)*100.0/count(*),2) as percent_late_orders
from orders o
left join customers c on c.customer_id=o.customer_id
left join states s on s.state_code=c.customer_state
where o.status='delivered' and
	o.flag_delivery_missing_dates=false
group by s.state_code,s.state_name
having count(*)>=500
order by percent_late_orders desc limit 5;

select
	round(count(*) filter (where o.delivered_customer_datetime::date > o.estimated_delivery_datetime::date) * 100.0 / count(*), 2) as overall_percent_late
from orders o
where o.status = 'delivered'
  and o.flag_delivery_missing_dates = false;

/*
Findings-
1.	Overall, 6.77% of delivered orders arrived after the estimated date.
2.	Maranhão is the worst state: 17.46% of orders were late, about 2.6x the national rate.
	4 of the 5 worst states are in the North or Northeast, far from São Paulo where most sellers are based.
3.	Rio de Janeiro is an exception: From our 'sellers' table, we concluded that around 60% of the sellers are from Sau Paulo. Rio de Janeiro is 
	just beside Sau Paulo, yet 12.11% of its orders were late (nearly 2x the national rate).
	As a large market, its 1,495 late orders exceed the other four states combined (125+176+396+106), making it the biggest late-delivery problem in absolute terms.
*/

--======================================================================================================================

/*
6. Delivery time. What's the average number of days from purchase to delivery, by state?
*/

select
	c.customer_state,
	s.state_name,
	s.region,
	count(*) as total_order_count,
	round(avg(o.estimated_delivery_datetime::date - o.purchase_datetime::date), 1) as avg_promised_days_for_delivery,
	round(avg(o.delivered_customer_datetime::date-o.purchase_datetime::date),1) as actual_avg_days_from_purchase_to_delivery
from orders o
left join customers c on c.customer_id=o.customer_id
left join states s on s.state_code=c.customer_state
where o.status='delivered' and o.flag_delivery_missing_dates = false
group by s.state_code,c.customer_state
order by actual_avg_days_from_purchase_to_delivery desc;

/*
Findings-
1.	Orders to São Paulo on an average take the least time to get delivered (8.7 days), compared to Roraima (29.3 days).
	This means that on an average, customers in Roraima wait 3.4x more than customers in São Paulo.
2.	In general, orders to South and Southeast regions are delivered faster compared to North and northeast.
3.	There is a significant and consistent gap between avg_promised_days_for_delivery and the actual_avg_days_from_purchase_to_delivery
	for every state. On an average, every state has products delivered well under promised period.
	Olist can revise the promised delivery dates based on this evidence.
*/

--======================================================================================================================

/*
7. Price bands. Put items into price bands with CASE, and show item count and revenue per band.
*/

with item_price_bands as
(
	select
		i.price,
		case
			when i.price >= 500 then '5. R$500+'
			when i.price >= 200 then '4. R$200–500'
			when i.price >= 100 then '3. R$100–200'
			when i.price >= 50  then '2. R$50–100'
			else '1. Under R$50'
		end as price_band
	from order_items i
	join orders o on o.order_id = i.order_id
	where o.status = 'delivered'
)
select
	price_band,
	count(*) as number_of_items,
	round(count(*)*100.0/sum(count(*))over(),2) as percent_of_items,
	sum(price) as revenue,
	round(sum(price)*100.0/sum(sum(price))over(),2) as percent_of_revenue
from item_price_bands
group by price_band
order by price_band;

/*
Findings-
1.	The 'Under R$50' band has the most (35%) ordered items, but is contributing to only 9% of the revenue.
2.	The total revenue of 'Under R$50' band and 'R$50–100' band is less than the revenue generated from 'R$100–200' band alone.
3.	'R$100–200' band generates the most revenue. Products priced R$100 or above contribute to 72.5% of the revenue.
*/

--======================================================================================================================

/*
8. Freight burden. What is freight as a % of item price, by state (or region)?
*/

select
	s.region,
	sum(i.price) as revenue,
	round(sum(i.price)*100.0/sum(sum(i.price))over(),2) as percent_of_total_revenue,
	sum(i.freight_value) as total_freight_value,
	round(sum(i.freight_value)*100.0/sum(i.price),2) as freight_percent_of_price
from order_items i
left join orders o on o.order_id=i.order_id
left join customers c on c.customer_id=o.customer_id
left join states s on s.state_code=c.customer_state
where o.status='delivered'
group by s.region
order by freight_percent_of_price desc;

/*
Findings-
1.	The highest share of freights compared to prices is in North and Northeast region.
2.	From Q5, most late deliveries also happen in the North and Northeast, which are also the regions
	with the longest delivery times (Q6).
3.	Southeast alone accounts for 65% share of the revenue and pays the lowest freight rates. The
	reason for low freight rates is that most sellers are based there (eg: 60% in Sao Paulo)
*/

--======================================================================================================================

/*
9. Delivery delay vs. satisfaction. Group delivered orders into on time, 1–3 days late, 4–10 days late 
and 10+ days late. Show the order count and average review score for each group.
*/

with delays_table as
(
	select
		o.order_id,
		delivered_customer_datetime::date-estimated_delivery_datetime::date as delay_days,
		case
			when (delivered_customer_datetime::date-estimated_delivery_datetime::date)<=0 then '1. on_or_before_time'
			when (delivered_customer_datetime::date-estimated_delivery_datetime::date)>0 and (delivered_customer_datetime::date-estimated_delivery_datetime::date)<=3 then '2. 1–3 days late'
			when (delivered_customer_datetime::date-estimated_delivery_datetime::date)>3 and (delivered_customer_datetime::date-estimated_delivery_datetime::date)<=10 then '3. 4-10 days late'
			when (delivered_customer_datetime::date-estimated_delivery_datetime::date)>10 then '4. 10_plus_days_late'
		end as avg_delays_band,
		r.avg_review_score
	from orders o
	join order_reviews r on r.order_id=o.order_id
	where o.status='delivered' and o.flag_delivery_missing_dates = false
)
select
	avg_delays_band,
	count(*) as total_orders,
	round(count(*)*100.0/sum(count(*))over(),2) as percent_of_total,
	round(avg(avg_review_score)*1.0,2) as avg_review_score
from delays_table
group by avg_delays_band
order by avg_delays_band;

/*
Findings-
1-	93% orders delivered on or before time.
2-	The on or before time orders have an avg review score of 4.23, but even 1–3 days late 
	drops the average by a full star (3.29)
3-	The orders which are 4 or more days late tend to get avg reviews below 2. Hence, there seems to be a 
	strong link between order delay and avg review score for the order.
4-	Late deliveries are concentrated in the North, Northeast and Rio de Janeiro (source: Q5), the regions with the
	longest delivery times (Q6) and highest freight burden (Q8). Improving delivery reliability there is likely
	the most direct way to raise ratings.
*/

--======================================================================================================================

/*
10. Monthly trend. What were monthly revenue, order count, MoM growth % (LAG) and average review score, Jan 2017 to Aug 2018?
*/

with order_level2 as
(
	with order_level1 as
	(
		select
			o.order_id,
			extract(year from o.purchase_datetime) as year,
			extract(month from o.purchase_datetime) as month,
			sum(i.price) as order_value
		from orders o
		join order_items i on i.order_id = o.order_id
		where o.status = 'delivered'
		  and o.purchase_datetime::date >= '2017-01-01'
		  and o.purchase_datetime::date <= '2018-08-31'
		group by o.order_id, year, month
	)
	select
		ol.year,
		ol.month,
		count(*) as total_orders,
		sum(ol.order_value) as total_revenue,
		round(avg(r.avg_review_score), 2) as avg_review_score
	from order_level1 ol
	left join order_reviews r on r.order_id = ol.order_id
	group by ol.year, ol.month
)
select
	year,
	month,
	total_orders,
	total_revenue,
	round((total_revenue-lag(total_revenue)over(order by year,month))*100.0/lag(total_revenue) over (order by year, month),2) as month_on_month_growth_percent,
	avg_review_score
from order_level2 ol2
order by ol2.year, ol2.month;

/*
Findings-
1.	Feb 2017 saw the largest month-on-month rise (109.51%), mainly because of the small starting base (750 orders in Jan 2017).
2.	November 2017 was the peak month for both revenue (R$987,765) and orders (7,289), likely driven by Black Friday.
	December 2017 then saw the largest month-on-month fall (−26.50%), a return to normal after the spike.
3.	From 2018 revenue levelled off at roughly R$0.84–0.98M per month.
4.	Average ratings dipped in Nov 2017 (3.99) and Feb–Mar 2018 (3.81–3.88) vs ~4.2–4.3 in other months.
	Given the link between delays and ratings (source: Q9), busy periods may have caused more late deliveries.
*/

--======================================================================================================================

/*
11. Average order value. What's the overall AOV, and which states are above it?
*/

with state_prices as
(
	select
		o.order_id,
		s.state_name,
		s.region,
		sum(i.price) as total_order_price
	from orders o
	join order_items i on i.order_id=o.order_id
	left join customers c on c.customer_id=o.customer_id
	left join states s on s.state_code=c.customer_state
	where o.status='delivered'
	group by o.order_id,s.state_name,s.region
)
select
	state_name,
	region,
	count(*) as delivered_orders,
	round(avg(total_order_price),2) as avg_order_value,
	round((select avg(total_order_price) from state_prices), 2) as overall_aov
from state_prices
group by state_name, region
having avg(total_order_price) > (select avg(total_order_price) from state_prices)
order by avg_order_value desc;

/*
Findings-
1.	22 of 27 states have avg_order_values more than national avg. This may look surprising. A possible explanation is that São Paulo's 
	large volume of lower-value orders pulls the national average down. The bottom 5 states (São Paulo, Minas Gerais, Espírito Santo, 
	Paraná, Rio Grande do Sul) are all in Southeast/South.
2.	It is worth noting that Amapá (67 orders), Acre (80) and Roraima (41) sit near the top, but their averages rest on few orders.
	Hence, they may not reflect typical spending in those states.
3.	Paraíba has the highest avg_order_value (R$217.77). On the other hand, Rio de Janeiro sits at 142.48 (just above national avg)
4.	Top 11 of the top 22 states are in North or Northeast. These are the same regions with the slowest 
	deliveries and the highest freight burden. A plausible explanation: when shipping is expensive and slow, customers tend to 
	order higher-value items that make the cost and wait worthwhile, while São Paulo customers, with cheap and fast local delivery, 
	also order low-value items. That may be a possible explanation that even though São Paulo has more orders and faster 
	delivery, it is below the national avg when it comes to average order value of Sao Paulo.
*/

--======================================================================================================================

/*
12. Top 3 categories per state. For each of the top 5 states, which are its 3 best categories?
*/

-- Top 5 states by revenue taken from Q3: São Paulo, Rio de Janeiro, Minas Gerais, Rio Grande do Sul, Paraná.
with states_categories_sum as
(
	select
		s.state_name,
		p.product_category_name,
		sum(i.price) as total_price
	from orders o
	join order_items i on i.order_id = o.order_id
	left join products_eng p on p.product_id = i.product_id
	left join customers c on c.customer_id = o.customer_id
	left join states s on s.state_code = c.customer_state
	where o.status = 'delivered'
	  and p.product_category_name is not null
	group by s.state_name, p.product_category_name
),
ranked as
(
	select
		state_name,
		product_category_name,
		total_price,
		dense_rank() over (partition by state_name order by total_price desc) as ranking
	from states_categories_sum
)
select *
from ranked
where ranking <= 3
  and state_name in ('São Paulo', 'Rio de Janeiro', 'Minas Gerais', 'Rio Grande do Sul', 'Paraná')
order by state_name, ranking;

/*
Findings-
1.	Health and Beauty products find mention in 4 of the 5 states in their top 3 spendings.
2.	Three categories dominate almost everywhere: health_beauty, watches_gifts and bed_bath_table 
	each appear in 4 of the 5 states' top 3. They're also the national top 3 (source: Q4)
3.	The South differs: Paraná's top category is sports_leisure, and Rio Grande do Sul's top 3 include 
	furniture_decor and computers_accessories
*/

--======================================================================================================================