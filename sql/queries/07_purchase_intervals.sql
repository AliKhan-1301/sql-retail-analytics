-- Question: When customers come back, how long do they wait between orders?
-- Techniques: LAG() over each customer's ordered invoices, bucketing with CASE, share of total with SUM() OVER ()
WITH orders AS (
    SELECT DISTINCT customer_id, invoice_no, invoice_ts
    FROM sales WHERE customer_id IS NOT NULL
), gaps AS (
    SELECT julianday(invoice_ts)
         - julianday(LAG(invoice_ts) OVER (PARTITION BY customer_id ORDER BY invoice_ts)) AS gap_days
    FROM orders
)
SELECT CASE WHEN gap_days < 1   THEN '1. same day'
            WHEN gap_days <= 7  THEN '2. within a week'
            WHEN gap_days <= 30 THEN '3. within a month'
            WHEN gap_days <= 90 THEN '4. 1 to 3 months'
            WHEN gap_days <= 180 THEN '5. 3 to 6 months'
            ELSE '6. over 6 months' END AS gap_bucket,
       COUNT(*)                                           AS repeat_orders,
       ROUND(100.0 * COUNT(*) / SUM(COUNT(*)) OVER (), 1) AS share_pct
FROM gaps
WHERE gap_days IS NOT NULL
GROUP BY gap_bucket
ORDER BY gap_bucket;
