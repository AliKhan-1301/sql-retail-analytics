-- Question: Which markets cancel the largest share of what they order?
-- Techniques: two aggregated CTEs joined on country, LEFT JOIN with COALESCE, a minimum-size filter
WITH sold AS (
    SELECT country, SUM(line_total) AS sold_value
    FROM sales
    GROUP BY country
), cancelled AS (
    SELECT i.country, SUM(c.line_total) AS cancelled_value, COUNT(DISTINCT c.invoice_no) AS cancelled_invoices
    FROM cancellations c
    JOIN invoices i ON i.invoice_no = c.invoice_no
    GROUP BY i.country
)
SELECT s.country,
       ROUND(s.sold_value, 2)                                            AS sold_value,
       ROUND(COALESCE(c.cancelled_value, 0), 2)                          AS cancelled_value,
       COALESCE(c.cancelled_invoices, 0)                                 AS cancelled_invoices,
       ROUND(100.0 * COALESCE(c.cancelled_value, 0) / s.sold_value, 1)   AS cancelled_pct_of_sold
FROM sold s
LEFT JOIN cancelled c ON c.country = s.country
WHERE s.sold_value >= 50000
ORDER BY cancelled_pct_of_sold DESC;
