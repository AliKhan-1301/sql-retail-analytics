-- Question: How much of each month's revenue comes from first-time buyers versus returning customers?
-- Techniques: CTE for each customer's first purchase month, JOIN, conditional aggregation
WITH first_month AS (
    SELECT customer_id, MIN(month) AS first_month
    FROM sales WHERE customer_id IS NOT NULL
    GROUP BY customer_id
)
SELECT s.month,
       ROUND(SUM(CASE WHEN s.month = f.first_month THEN s.line_total END), 2)   AS new_customer_revenue,
       ROUND(SUM(CASE WHEN s.month > f.first_month THEN s.line_total END), 2)   AS returning_customer_revenue,
       COUNT(DISTINCT CASE WHEN s.month = f.first_month THEN s.customer_id END) AS new_customers,
       ROUND(100.0 * SUM(CASE WHEN s.month > f.first_month THEN s.line_total END) / SUM(s.line_total), 1) AS returning_share_pct
FROM sales s
JOIN first_month f ON f.customer_id = s.customer_id
GROUP BY s.month
ORDER BY s.month;
