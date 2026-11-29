-- Question: When do orders arrive, by day of the week and hour?
-- Techniques: strftime() date parts, conditional aggregation into a pivot table
WITH orders AS (
    SELECT DISTINCT invoice_no, invoice_ts FROM sales
)
SELECT CAST(strftime('%H', invoice_ts) AS INT) AS hour,
       SUM(strftime('%w', invoice_ts) = '1') AS mon,
       SUM(strftime('%w', invoice_ts) = '2') AS tue,
       SUM(strftime('%w', invoice_ts) = '3') AS wed,
       SUM(strftime('%w', invoice_ts) = '4') AS thu,
       SUM(strftime('%w', invoice_ts) = '5') AS fri,
       SUM(strftime('%w', invoice_ts) = '6') AS sat,
       SUM(strftime('%w', invoice_ts) = '0') AS sun,
       COUNT(*)                              AS all_days
FROM orders
GROUP BY hour
ORDER BY hour;
