-- Question: Which markets grew between FY2010 and FY2011 (December to November years), and how did their rank move?
-- Techniques: conditional aggregation, RANK() twice to compare positions, growth rates with a NULLIF guard
WITH fy AS (
    SELECT country,
           SUM(CASE WHEN fy = 'FY2010' THEN line_total ELSE 0 END) AS fy2010,
           SUM(CASE WHEN fy = 'FY2011' THEN line_total ELSE 0 END) AS fy2011
    FROM sales
    GROUP BY country
)
SELECT country,
       ROUND(fy2010, 2)                                          AS fy2010_revenue,
       ROUND(fy2011, 2)                                          AS fy2011_revenue,
       ROUND(100.0 * (fy2011 - fy2010) / NULLIF(fy2010, 0), 1)   AS growth_pct,
       RANK() OVER (ORDER BY fy2010 DESC)                        AS rank_fy2010,
       RANK() OVER (ORDER BY fy2011 DESC)                        AS rank_fy2011,
       ROUND(100.0 * fy2011 / SUM(fy2011) OVER (), 1)            AS share_fy2011_pct
FROM fy
ORDER BY fy2011 DESC
LIMIT 12;
