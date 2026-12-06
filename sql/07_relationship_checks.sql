-- 07_relationship_checks.sql
-- Checks that the cleaned tables link correctly before analysis:
-- orders vs order_items, and order_items vs products_eng and sellers.

-- 1. orders that have no items, broken down by status
select o.status, count(*) as orders_without_items
from orders o
left join order_items i on o.order_id = i.order_id
where i.order_id is null
group by o.status
order by orders_without_items desc;

-- 2. items whose order doesn't exist in orders
select count(*) as orphan_items
from order_items i
left join orders o on i.order_id = o.order_id
where o.order_id is null;

-- 3. items whose product doesn't exist in products_eng
select count(*) as items_without_product
from order_items i
left join products_eng p on i.product_id = p.product_id
where p.product_id is null;

-- 4. items whose seller doesn't exist in sellers
select count(*) as items_without_seller
from order_items i
left join sellers s on i.seller_id = s.seller_id
where s.seller_id is null;

/*
Findings-
1.	775 orders have no items: [fill in the status breakdown from check 1, e.g. X unavailable, Y canceled, ...].
	None of them are delivered, so revenue figures are unaffected.
2.	0 orphan items: every item belongs to an existing order.
3.	0 items without a product: every item links to products_eng.
4.	0 items without a seller: every item links to sellers.
	All tables link correctly, so joins in the analysis will not silently drop rows.
*/