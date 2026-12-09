# Olist E-commerce Analysis: SQL Cleaning, Analysis & Power BI Dashboard

An end-to-end analysis of ~100,000 orders from **Olist**, a Brazilian online marketplace (2016–2018).
The project cleans six raw tables in **PostgreSQL**, answers 12 business questions in SQL, and presents the results in a 4-page **Power BI** dashboard.

**Main question:** *What drives revenue, how reliable are deliveries, and how does delivery performance affect customer satisfaction?*

![Dashboard overview](images/02_overview.png)

---

## Key Findings

1. **Late deliveries hurt ratings sharply.** On-time orders average **4.29★**. Even 1–3 days late drops to **3.29★**; 4–10 days late to **1.97★**; 10+ days late to **1.71★**.
2. **The North and Northeast are underserved.** Customers there wait longest (e.g. Roraima **29.3 days** vs São Paulo **8.7**), are late most often (Northeast **12.7%** vs South **5.9%**), and pay the highest freight relative to product value (North **22.7%** vs Southeast **15.2%**).
3. **Rio de Janeiro is the biggest late-delivery problem in absolute terms.** Despite bordering São Paulo, where ~60% of sellers are based, **12.1%** of its orders arrive late, and its **1,495** late orders exceed the four worst-percentage states combined.
4. **Revenue is highly concentrated.** São Paulo alone generates **38%** of revenue; the top 3 states (all Southeast) generate **63%**.
5. **A minority of higher-priced items drives revenue.** Items priced R$100+ are **36%** of items sold but **72.5%** of revenue.
6. **Customers rarely return.** Only **3.1%** of customers placed more than one order, and orders average just **1.14 items**.

## Business Recommendations

- **Prioritise delivery reliability in the North, Northeast and Rio de Janeiro.** These regions combine the longest waits, most late orders and the highest freight burden, and delays are strongly linked to low ratings.
- **Test tighter delivery estimates carefully.** Orders arrive well before the promised date on average (e.g. São Paulo: 8.7 days actual vs 19.8 promised), but shortening estimates would increase the share of late orders, which hurts ratings.
- **Grow basket size and retention.** With 1.14 items per order and 97% one-time customers, bundles, "frequently bought together" suggestions and post-purchase incentives are clear opportunities.

---

## Headline Numbers (delivered orders)

| Metric | Value |
|---|---|
| Delivered orders | 96,478 |
| Product revenue | R$13.22M |
| Freight | R$2.20M (16.6% of product value) |
| Average order value | R$137.04 |
| Average rating | 4.16 / 5 |
| Orders rated 1–2★ | 12.8% (≈ 1 in 8) |
| Late deliveries | 6.77% |

*All amounts are in Brazilian reais (R$).*

---

## Tools

- **PostgreSQL (pgAdmin)**: data loading, profiling, cleaning, analysis, reporting views
- **Power BI Desktop**: data model, DAX measures, dashboard

## Dataset

- **Source:** [Brazilian E-Commerce Public Dataset by Olist (Kaggle)](https://www.kaggle.com/datasets/olistbr/brazilian-ecommerce). The CSV files are not included in this repository; download them from Kaggle.
- **Tables used:** orders, customers, order_items, products (+ category translation), sellers, order_reviews.
- **Not used:** geolocation and payments (out of scope).
- **State names and regions:** added from IBGE, Brazil's official statistics agency ([states](https://www.ibge.gov.br/apps/quadrogeografico/pdf/qg_2024_020_UF.pdf), [regions](https://www.ibge.gov.br/apps/quadrogeografico/pdf/qg_2024_010_GrandReg.pdf)).

---

## Approach

The project follows a **raw → staging → final → reporting** structure:

1. **Raw layer (`_raw` tables):** each CSV loaded as all-text columns, so nothing fails on import and every value can be inspected.
2. **Profiling:** checks for NULLs, uniqueness, formats, value ranges, date sequences and status/date consistency. Every check is followed by a written finding.
3. **Staging and final tables:** typed columns, primary keys, constraints, and **flag columns** for data-quality issues. Problem rows are flagged, not deleted, so analysis can include or exclude them explicitly.
4. **Relationship checks:** verified that tables link correctly before analysis, so joins don't silently drop rows.
5. **Analysis:** 12 business questions, each with its query and findings.
6. **Reporting views:** `vw_orders` (one row per delivered order) and `vw_items` (one row per delivered item) hold the business logic, so the Power BI dashboard shows exactly the same numbers as the SQL analysis.

### Data-quality highlights

| Table | Issue found | Handling |
|---|---|---|
| orders | 1,359 orders handed to carrier before payment approval; 166 before purchase; 23 delivered before carrier pickup; 23 delivered orders missing dates | Flagged; delivery metrics exclude rows with missing dates |
| order_items | 4 shipping deadlines after 2018 | Flagged |
| products | 610 products with no category or listing info; 2 with no dimensions; 4 with zero weight | Flagged; missing categories shown as "unknown" |
| products | 2 categories missing from the translation file | Translated manually |
| order_reviews | 551 extra rows where an order had more than one review | Averaged to one score per order |
| sellers | Irregular city names (state suffixes, digits, emails) | Left uncleaned by design; geography analysis uses state |
| customers | `customer_id` is new for every order | Used `customer_unique_id` to count real customers |

### SQL skills demonstrated

Multi-table joins (inner vs left, chosen per question), CTEs (including chained CTEs), `CASE`, `FILTER`, `HAVING`, subqueries, window functions (`SUM() OVER`, `LAG`, `DENSE_RANK … PARTITION BY`), date logic, constraints and composite keys, views, and careful handling of **grain** (items vs orders vs customers).

---

## Analysis Questions

All in [`sql/09_analysis_questions.sql`](sql/09_analysis_questions.sql), each with findings:

1. Order status breakdown
2. Headline KPIs for delivered orders
3. Revenue by state
4. Top categories by revenue
5. Late deliveries by state
6. Delivery time by state (actual vs promised)
7. Revenue by price band
8. Freight burden by region
9. Delivery delay vs customer rating
10. Monthly trend with month-on-month growth
11. Average order value by state
12. Top 3 categories in the 5 largest states

---

## Dashboard

Four pages with navigation buttons: **Home**, **Overview**, **Delivery & Satisfaction**, **Products & Geography**. Business logic is kept in the SQL views; DAX is used for five simple KPI measures (revenue, orders, average rating, late %, freight burden %).

| Home | Overview |
|---|---|
| ![Home](images/01_home.png) | ![Overview](images/02_overview.png) |

| Delivery & Satisfaction | Products & Geography |
|---|---|
| ![Delivery and Satisfaction](images/03_delivery_satisfaction.png) | ![Products and Geography](images/04_products_geography.png) |

---

## Repository Structure

```
olist_sql_powerbi/
├── sql/
│   ├── 01_orders_cleaning.sql
│   ├── 02_customers_cleaning.sql
│   ├── 03_products_cleaning.sql
│   ├── 04_sellers_cleaning.sql
│   ├── 05_order_items_cleaning.sql
│   ├── 06_order_reviews_cleaning.sql
│   ├── 07_relationship_checks.sql
│   ├── 08_states_lookup.sql
│   ├── 09_analysis_questions.sql
│   └── 10_reporting_views.sql
├── powerbi/
│   └── olist_dashboard.pbix
├── images/
│   └── dashboard screenshots
└── README.md
```

## How to Reproduce

1. Download the Olist dataset from Kaggle.
2. Create a PostgreSQL database.
3. In each `COPY` command, replace `'path/to/...csv'` with the location of the CSV on your machine.
4. Run the SQL files in order, `01` to `10`.
5. Open `powerbi/olist_dashboard.pbix` and point the PostgreSQL connection to your database (Transform data → Data source settings).

---

## Limitations & Future Work

- Payments and geolocation data were not analysed; payment methods and installments could add insight into purchasing behaviour.
- Seller cities were left uncleaned; seller-level geography uses state only.
- The delay–rating link is an association; a controlled comparison (e.g. same category and region) would strengthen the causal case.
- Some states have few orders, so their averages should be read with caution.

---

## Author

**Tamish Upadhyay**
[LinkedIn](https://www.linkedin.com/in/tamish-upadhyay-901095141/) · [tamishupadhyay@gmail.com](mailto:tamishupadhyay@gmail.com)
- Also see: [Vendor Performance Analysis: Supply Chain Dashboard in Excel](https://github.com/tamishupadhyay/vendor-performance-excel)
