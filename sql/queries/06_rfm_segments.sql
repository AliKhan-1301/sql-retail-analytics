-- Question: Which customer segments matter, scored on Recency, Frequency and Monetary value?
-- Techniques: CTEs, NTILE(5) scoring, julianday() date maths, CASE segmentation, share of total with SUM() OVER ()
WITH params AS (
    SELECT MAX(invoice_ts) AS as_of FROM sales
), per_customer AS (
    SELECT customer_id,
           julianday((SELECT as_of FROM params)) - julianday(MAX(invoice_ts)) AS recency_days,
           COUNT(DISTINCT invoice_no)                                         AS frequency,
           SUM(line_total)                                                    AS monetary
    FROM sales WHERE customer_id IS NOT NULL
    GROUP BY customer_id
), scored AS (
    SELECT *,
           NTILE(5) OVER (ORDER BY recency_days DESC) AS r,  -- 5 = bought most recently
           NTILE(5) OVER (ORDER BY frequency)         AS f,  -- 5 = most orders
           NTILE(5) OVER (ORDER BY monetary)          AS m   -- 5 = highest spend
    FROM per_customer
), segmented AS (
    SELECT *,
           CASE WHEN r >= 4 AND f >= 4 AND m >= 4 THEN 'Champions'
                WHEN r >= 3 AND f >= 3            THEN 'Loyal'
                WHEN r >= 4 AND f <= 2            THEN 'New or promising'
                WHEN r <= 2 AND f >= 4            THEN 'At risk (were frequent)'
                WHEN r <= 2 AND f <= 2            THEN 'Lost or hibernating'
                ELSE 'Needs attention' END AS segment
    FROM scored
)
SELECT segment,
       COUNT(*)                                                     AS customers,
       ROUND(100.0 * COUNT(*) / SUM(COUNT(*)) OVER (), 1)           AS customer_share_pct,
       ROUND(SUM(monetary), 2)                                      AS revenue,
       ROUND(100.0 * SUM(monetary) / SUM(SUM(monetary)) OVER (), 1) AS revenue_share_pct,
       ROUND(AVG(recency_days))                                     AS avg_recency_days,
       ROUND(AVG(frequency), 1)                                     AS avg_orders
FROM segmented
GROUP BY segment
ORDER BY revenue DESC;
