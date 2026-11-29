-- Question: How is revenue trending month to month, and against the same month last year?
-- Techniques: CTE, aggregation, LAG window function for month-on-month and year-on-year growth
WITH monthly AS (
    SELECT month,
           ROUND(SUM(line_total), 2)   AS revenue,
           COUNT(DISTINCT invoice_no)  AS orders,
           COUNT(DISTINCT customer_id) AS customers
    FROM sales
    GROUP BY month
)
SELECT month, revenue, orders, customers,
       ROUND(revenue / orders, 2)                                                       AS avg_order_value,
       ROUND(100.0 * (revenue - LAG(revenue) OVER w) / LAG(revenue) OVER w, 1)          AS mom_growth_pct,
       ROUND(100.0 * (revenue - LAG(revenue, 12) OVER w) / LAG(revenue, 12) OVER w, 1)  AS yoy_growth_pct,
       month = '2011-12'                                                                AS is_partial_month
FROM monthly
WINDOW w AS (ORDER BY month)
ORDER BY month;
