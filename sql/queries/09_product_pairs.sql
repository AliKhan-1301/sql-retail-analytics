-- Question: Which products are bought together more often than chance would predict (market basket analysis)?
-- Techniques: self-join on the same invoice, support / confidence / lift, CTEs restricting to the 300 most-ordered products
WITH baskets AS (
    SELECT DISTINCT invoice_no, stock_code FROM invoice_lines
), popular AS (
    SELECT stock_code, COUNT(*) AS n
    FROM baskets
    GROUP BY stock_code
    ORDER BY n DESC
    LIMIT 300
), b AS (
    SELECT bk.invoice_no, bk.stock_code
    FROM baskets bk
    JOIN popular p ON p.stock_code = bk.stock_code
), total AS (
    SELECT COUNT(DISTINCT invoice_no) AS n FROM baskets
), pairs AS (
    SELECT x.stock_code AS a, y.stock_code AS b, COUNT(*) AS together
    FROM b x
    JOIN b y ON x.invoice_no = y.invoice_no AND x.stock_code < y.stock_code
    GROUP BY x.stock_code, y.stock_code
    HAVING COUNT(*) >= 300
)
SELECT pa.description                                  AS product_a,
       pb.description                                  AS product_b,
       pairs.together                                  AS orders_together,
       ROUND(100.0 * pairs.together / t.n, 2)          AS support_pct,
       ROUND(100.0 * pairs.together / na.n, 1)         AS confidence_a_to_b_pct,
       ROUND(1.0 * pairs.together * t.n / (na.n * nb.n), 1) AS lift
FROM pairs
JOIN popular na ON na.stock_code = pairs.a
JOIN popular nb ON nb.stock_code = pairs.b
JOIN products pa ON pa.stock_code = pairs.a
JOIN products pb ON pb.stock_code = pairs.b
CROSS JOIN total t
ORDER BY lift DESC
LIMIT 15;
