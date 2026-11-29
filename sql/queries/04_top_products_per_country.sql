-- Question: What are the three best-selling products in each of the eight largest markets?
-- Techniques: CTEs, RANK() OVER (PARTITION BY ...) for top-N per group, market size kept for ordering
WITH by_country AS (
    SELECT country, description, ROUND(SUM(line_total), 2) AS revenue, SUM(quantity) AS units
    FROM sales
    GROUP BY country, stock_code
), markets AS (
    SELECT country, SUM(line_total) AS market_revenue
    FROM sales
    GROUP BY country
    ORDER BY market_revenue DESC
    LIMIT 8
), ranked AS (
    SELECT b.*, m.market_revenue,
           RANK() OVER (PARTITION BY b.country ORDER BY b.revenue DESC) AS rank_in_country
    FROM by_country b
    JOIN markets m ON m.country = b.country
)
SELECT country, rank_in_country, description, revenue, units
FROM ranked
WHERE rank_in_country <= 3
ORDER BY market_revenue DESC, rank_in_country;
