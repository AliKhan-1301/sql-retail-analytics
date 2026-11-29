-- Question: How concentrated is revenue? What share comes from the top 1%, 5%, 10%, 20% and 50% of customers?
-- Techniques: running total with SUM() OVER (ORDER BY ...), ROW_NUMBER, COUNT() OVER (), join to a list of cut-offs
WITH per_customer AS (
    SELECT customer_id, SUM(line_total) AS revenue
    FROM sales WHERE customer_id IS NOT NULL
    GROUP BY customer_id
), ranked AS (
    SELECT ROW_NUMBER() OVER (ORDER BY revenue DESC)                          AS rn,
           COUNT(*) OVER ()                                                   AS n,
           SUM(revenue) OVER (ORDER BY revenue DESC ROWS UNBOUNDED PRECEDING) AS running,
           SUM(revenue) OVER ()                                               AS total
    FROM per_customer
), cutoffs(top_pct) AS (VALUES (1), (5), (10), (20), (50))
SELECT c.top_pct,
       MAX(r.rn)                                     AS customers,
       ROUND(100.0 * MAX(r.running) / MAX(r.total), 1) AS revenue_share_pct
FROM cutoffs c
JOIN ranked r ON r.rn <= r.n * c.top_pct / 100.0
GROUP BY c.top_pct
ORDER BY c.top_pct;
