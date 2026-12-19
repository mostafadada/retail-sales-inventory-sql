-- =====================================================================
-- Retail Sales & Inventory Analysis — business questions
-- Data period: 2025-01-01 to 2026-11-30 · MySQL 8.0
-- Each query answers one question a store owner or operations manager asks.
-- =====================================================================
USE retail_store;

-- ---------------------------------------------------------------------
-- 0. Helper view: one row per line sold, with revenue and profit
-- ---------------------------------------------------------------------
CREATE OR REPLACE VIEW v_sales_lines AS
SELECT
    s.sale_id,
    s.store_id,
    s.sold_at,
    DATE(s.sold_at)                          AS sale_date,
    s.payment_type,
    si.product_id,
    p.category_id,
    si.quantity,
    si.unit_price,
    si.quantity * si.unit_price              AS revenue,
    -- cost before the March 2026 price rise was 15% lower (same as prices)
    si.quantity * CASE WHEN s.sold_at < '2026-03-01'
                       THEN ROUND(p.unit_cost / 1.15, 2)
                       ELSE p.unit_cost END  AS cost
FROM sales s
JOIN sale_items si ON si.sale_id = s.sale_id
JOIN products  p  ON p.product_id = si.product_id;


-- ---------------------------------------------------------------------
-- Q1. How are we doing overall? Headline KPIs
-- ---------------------------------------------------------------------
SELECT
    COUNT(DISTINCT sale_id)                              AS receipts,
    ROUND(SUM(revenue))                                  AS revenue_egp,
    ROUND(SUM(revenue - cost))                           AS gross_profit_egp,
    ROUND(100 * SUM(revenue - cost) / SUM(revenue), 1)   AS gross_margin_pct,
    ROUND(SUM(revenue) / COUNT(DISTINCT sale_id), 1)     AS avg_basket_egp,
    ROUND(SUM(quantity) / COUNT(DISTINCT sale_id), 2)    AS avg_units_per_basket
FROM v_sales_lines;


-- ---------------------------------------------------------------------
-- Q2. Monthly revenue and month-over-month growth
--     (window function LAG)
-- ---------------------------------------------------------------------
WITH monthly AS (
    SELECT DATE_FORMAT(sale_date, '%Y-%m') AS month,
           SUM(revenue)                    AS revenue
    FROM v_sales_lines
    GROUP BY month
)
SELECT
    month,
    ROUND(revenue)                                                   AS revenue_egp,
    ROUND(100 * (revenue / LAG(revenue) OVER (ORDER BY month) - 1), 1) AS mom_growth_pct
FROM monthly
ORDER BY month;


-- ---------------------------------------------------------------------
-- Q3. Year-over-year: Jan–Nov 2026 vs Jan–Nov 2025, per store
--     How much of the growth is price (inflation) and how much is volume?
-- ---------------------------------------------------------------------
SELECT
    st.store_name,
    ROUND(SUM(CASE WHEN YEAR(sale_date) = 2025 THEN revenue END))  AS revenue_2025,
    ROUND(SUM(CASE WHEN YEAR(sale_date) = 2026 THEN revenue END))  AS revenue_2026,
    ROUND(100 * (SUM(CASE WHEN YEAR(sale_date) = 2026 THEN revenue END)
               / SUM(CASE WHEN YEAR(sale_date) = 2025 THEN revenue END) - 1), 1) AS revenue_growth_pct,
    ROUND(100 * (SUM(CASE WHEN YEAR(sale_date) = 2026 THEN quantity END)
               / SUM(CASE WHEN YEAR(sale_date) = 2025 THEN quantity END) - 1), 1) AS unit_growth_pct
FROM v_sales_lines v
JOIN stores st ON st.store_id = v.store_id
WHERE MONTH(sale_date) <= 11
GROUP BY st.store_name
ORDER BY revenue_2026 DESC;


-- ---------------------------------------------------------------------
-- Q4. Which categories make the money? Revenue, profit and margin
-- ---------------------------------------------------------------------
SELECT
    c.category_name,
    ROUND(SUM(revenue))                                  AS revenue_egp,
    ROUND(100 * SUM(revenue) / SUM(SUM(revenue)) OVER (), 1) AS revenue_share_pct,
    ROUND(SUM(revenue - cost))                           AS gross_profit_egp,
    ROUND(100 * SUM(revenue - cost) / SUM(revenue), 1)   AS margin_pct
FROM v_sales_lines v
JOIN categories c ON c.category_id = v.category_id
GROUP BY c.category_name
ORDER BY gross_profit_egp DESC;


-- ---------------------------------------------------------------------
-- Q5. ABC analysis: which products bring 80% of revenue?
--     A = top 80% of revenue, B = next 15%, C = last 5%
--     (running total with SUM() OVER)
-- ---------------------------------------------------------------------
WITH product_revenue AS (
    SELECT product_id, SUM(revenue) AS revenue
    FROM v_sales_lines
    GROUP BY product_id
),
ranked AS (
    SELECT
        product_id,
        revenue,
        SUM(revenue) OVER (ORDER BY revenue DESC) / SUM(revenue) OVER () AS cum_share
    FROM product_revenue
)
SELECT
    CASE WHEN cum_share <= 0.80 THEN 'A'
         WHEN cum_share <= 0.95 THEN 'B'
         ELSE 'C' END                                     AS abc_class,
    COUNT(*)                                              AS products,
    ROUND(100 * COUNT(*) / SUM(COUNT(*)) OVER (), 1)      AS share_of_products_pct,
    ROUND(100 * SUM(revenue) / SUM(SUM(revenue)) OVER (), 1) AS share_of_revenue_pct
FROM ranked
GROUP BY abc_class
ORDER BY abc_class;


-- ---------------------------------------------------------------------
-- Q6. Top 10 products by revenue, with their rank inside their category
-- ---------------------------------------------------------------------
WITH product_revenue AS (
    SELECT p.product_name, c.category_name,
           SUM(v.quantity) AS units, SUM(v.revenue) AS revenue
    FROM v_sales_lines v
    JOIN products   p ON p.product_id  = v.product_id
    JOIN categories c ON c.category_id = p.category_id
    GROUP BY p.product_name, c.category_name
)
SELECT
    RANK() OVER (ORDER BY revenue DESC)                          AS overall_rank,
    product_name,
    category_name,
    RANK() OVER (PARTITION BY category_name ORDER BY revenue DESC) AS rank_in_category,
    units,
    ROUND(revenue)                                               AS revenue_egp
FROM product_revenue
ORDER BY revenue DESC
LIMIT 10;


-- ---------------------------------------------------------------------
-- Q7. Dead stock: products still on the shelf that have not sold
--     in the last 90 days — money tied up for nothing
-- ---------------------------------------------------------------------
SELECT
    st.store_name,
    p.product_name,
    i.qty_on_hand,
    ROUND(i.qty_on_hand * p.unit_cost)          AS stock_value_egp,
    MAX(v.sale_date)                            AS last_sold_on,
    DATEDIFF('2026-11-30', MAX(v.sale_date))    AS days_since_last_sale
FROM inventory i
JOIN products p ON p.product_id = i.product_id
JOIN stores  st ON st.store_id  = i.store_id
LEFT JOIN v_sales_lines v
       ON v.product_id = i.product_id AND v.store_id = i.store_id
WHERE i.qty_on_hand > 0
GROUP BY st.store_name, p.product_name, i.qty_on_hand, p.unit_cost
HAVING last_sold_on IS NULL OR last_sold_on < '2026-11-30' - INTERVAL 90 DAY
ORDER BY stock_value_egp DESC;


-- ---------------------------------------------------------------------
-- Q8. Stock-out risk: products that will run out before a new order
--     can arrive. Days of cover = stock / average daily sales (last 30 days)
-- ---------------------------------------------------------------------
WITH daily_demand AS (
    SELECT store_id, product_id, SUM(quantity) / 30 AS avg_daily_units
    FROM v_sales_lines
    WHERE sale_date > '2026-11-30' - INTERVAL 30 DAY
    GROUP BY store_id, product_id
)
SELECT
    st.store_name,
    p.product_name,
    i.qty_on_hand,
    ROUND(d.avg_daily_units, 1)                    AS avg_daily_units,
    ROUND(i.qty_on_hand / d.avg_daily_units, 1)    AS days_of_cover,
    su.promised_lead_days                          AS supplier_lead_days,
    CASE WHEN i.qty_on_hand = 0 THEN 'Out of stock'
         ELSE 'Order now' END                      AS action
FROM inventory i
JOIN daily_demand d ON d.store_id = i.store_id AND d.product_id = i.product_id
JOIN products  p  ON p.product_id  = i.product_id
JOIN suppliers su ON su.supplier_id = p.supplier_id
JOIN stores    st ON st.store_id    = i.store_id
WHERE i.qty_on_hand / d.avg_daily_units < su.promised_lead_days
  AND d.avg_daily_units >= 0.5            -- ignore items that sell less than once every 2 days
ORDER BY days_of_cover, avg_daily_units DESC;


-- ---------------------------------------------------------------------
-- Q9. Supplier scorecard: who delivers on time and in full?
-- ---------------------------------------------------------------------
SELECT
    su.supplier_name,
    COUNT(*)                                                         AS orders_delivered,
    su.promised_lead_days,
    ROUND(AVG(DATEDIFF(po.received_on, po.ordered_on)), 1)           AS avg_actual_lead_days,
    ROUND(100 * AVG(DATEDIFF(po.received_on, po.ordered_on) <= su.promised_lead_days), 1) AS on_time_pct,
    ROUND(100 * AVG(po.qty_received = po.qty_ordered), 1)            AS in_full_pct,
    ROUND(100 * AVG(DATEDIFF(po.received_on, po.ordered_on) <= su.promised_lead_days
                    AND po.qty_received = po.qty_ordered), 1)        AS otif_pct
FROM purchase_orders po
JOIN suppliers su ON su.supplier_id = po.supplier_id
WHERE po.received_on IS NOT NULL
GROUP BY su.supplier_name, su.promised_lead_days
ORDER BY otif_pct;


-- ---------------------------------------------------------------------
-- Q10. When do customers shop? Revenue by hour, normal days vs Ramadan
-- ---------------------------------------------------------------------
SELECT
    HOUR(sold_at)                                                   AS hour_of_day,
    COALESCE(ROUND(100 * SUM(CASE WHEN NOT is_ramadan THEN revenue END)
              / SUM(SUM(CASE WHEN NOT is_ramadan THEN revenue END)) OVER (), 1), 0) AS normal_days_pct,
    ROUND(100 * SUM(CASE WHEN is_ramadan THEN revenue END)
              / SUM(SUM(CASE WHEN is_ramadan THEN revenue END)) OVER (), 1)     AS ramadan_pct
FROM (
    SELECT sold_at, revenue,
           -- the shopping day runs to 2 a.m.: count 00:00–01:59 with the day before
           (DATE(sold_at - INTERVAL 2 HOUR) BETWEEN '2025-03-01' AND '2025-03-29'
            OR DATE(sold_at - INTERVAL 2 HOUR) BETWEEN '2026-02-18' AND '2026-03-19') AS is_ramadan
    FROM v_sales_lines
) t
GROUP BY hour_of_day
ORDER BY (hour_of_day + 22) % 24;      -- list from 02:00 so the night hours come last


-- ---------------------------------------------------------------------
-- Q11. Which day of the week is busiest?
-- ---------------------------------------------------------------------
SELECT
    DAYNAME(sale_date)                                       AS day_of_week,
    ROUND(COUNT(DISTINCT sale_id) / COUNT(DISTINCT sale_date)) AS avg_receipts_per_day,
    ROUND(SUM(revenue) / COUNT(DISTINCT sale_date))          AS avg_revenue_per_day
FROM v_sales_lines
GROUP BY day_of_week, WEEKDAY(sale_date)
ORDER BY WEEKDAY(sale_date);


-- ---------------------------------------------------------------------
-- Q12. Market basket: which product pairs are bought together most?
--      lift > 1 means they sell together more often than by chance
-- ---------------------------------------------------------------------
WITH baskets AS (SELECT COUNT(*) AS n FROM sales),
product_baskets AS (
    SELECT product_id, COUNT(*) AS n FROM sale_items GROUP BY product_id
),
pairs AS (
    SELECT a.product_id AS p1, b.product_id AS p2, COUNT(*) AS together
    FROM sale_items a
    JOIN sale_items b ON a.sale_id = b.sale_id AND a.product_id < b.product_id
    GROUP BY a.product_id, b.product_id
    HAVING together >= 200
)
SELECT
    x.product_name                                         AS product_1,
    y.product_name                                         AS product_2,
    pr.together                                            AS baskets_together,
    ROUND(pr.together / (pb1.n * pb2.n / bk.n), 2)         AS lift
FROM pairs pr
JOIN product_baskets pb1 ON pb1.product_id = pr.p1
JOIN product_baskets pb2 ON pb2.product_id = pr.p2
JOIN products x ON x.product_id = pr.p1
JOIN products y ON y.product_id = pr.p2
CROSS JOIN baskets bk
ORDER BY lift DESC
LIMIT 10;


-- ---------------------------------------------------------------------
-- Q13. Seasonality: summer vs winter for each category
--      (Jun–Aug compared with Dec–Feb, average revenue per day)
-- ---------------------------------------------------------------------
SELECT
    c.category_name,
    ROUND(SUM(CASE WHEN MONTH(sale_date) IN (6,7,8)  THEN revenue END)
        / COUNT(DISTINCT CASE WHEN MONTH(sale_date) IN (6,7,8)  THEN sale_date END)) AS summer_per_day,
    ROUND(SUM(CASE WHEN MONTH(sale_date) IN (12,1,2) THEN revenue END)
        / COUNT(DISTINCT CASE WHEN MONTH(sale_date) IN (12,1,2) THEN sale_date END)) AS winter_per_day,
    ROUND(SUM(CASE WHEN MONTH(sale_date) IN (6,7,8)  THEN revenue END)
        / COUNT(DISTINCT CASE WHEN MONTH(sale_date) IN (6,7,8)  THEN sale_date END)
        / (SUM(CASE WHEN MONTH(sale_date) IN (12,1,2) THEN revenue END)
        / COUNT(DISTINCT CASE WHEN MONTH(sale_date) IN (12,1,2) THEN sale_date END)), 2) AS summer_vs_winter
FROM v_sales_lines v
JOIN categories c ON c.category_id = v.category_id
GROUP BY c.category_name
ORDER BY summer_vs_winter DESC;


-- ---------------------------------------------------------------------
-- Q14. Payment mix over time: is cash losing ground to wallets?
-- ---------------------------------------------------------------------
SELECT
    CONCAT(YEAR(sold_at), '-Q', QUARTER(sold_at))                     AS quarter,
    ROUND(100 * AVG(payment_type = 'Cash'), 1)                        AS cash_pct,
    ROUND(100 * AVG(payment_type = 'Card'), 1)                        AS card_pct,
    ROUND(100 * AVG(payment_type = 'Wallet'), 1)                      AS wallet_pct
FROM sales
GROUP BY quarter
ORDER BY quarter;


-- ---------------------------------------------------------------------
-- Q15. New store ramp-up: how fast did New Cairo reach the level
--      of the older stores? (revenue per day by month since opening)
-- ---------------------------------------------------------------------
WITH store_month AS (
    SELECT store_id,
           DATE_FORMAT(sale_date, '%Y-%m')                   AS month,
           SUM(revenue) / COUNT(DISTINCT sale_date)          AS revenue_per_day
    FROM v_sales_lines
    WHERE sale_date >= '2025-06-01'
    GROUP BY store_id, month
)
SELECT
    month,
    ROUND(MAX(CASE WHEN store_id = 3 THEN revenue_per_day END))          AS new_cairo_per_day,
    ROUND(AVG(CASE WHEN store_id IN (1,2) THEN revenue_per_day END))     AS older_stores_avg_per_day,
    ROUND(100 * MAX(CASE WHEN store_id = 3 THEN revenue_per_day END)
              / AVG(CASE WHEN store_id IN (1,2) THEN revenue_per_day END)) AS new_cairo_vs_older_pct
FROM store_month
GROUP BY month
ORDER BY month;
