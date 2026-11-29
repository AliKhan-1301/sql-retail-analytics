-- Question: Of the customers who first bought in a given month, what share came back in each following month?
-- Techniques: chained CTEs, date arithmetic, FIRST_VALUE window function for cohort size
WITH first_month AS (
    SELECT customer_id, MIN(month) AS cohort
    FROM sales WHERE customer_id IS NOT NULL
    GROUP BY customer_id
), activity AS (
    SELECT DISTINCT s.customer_id, f.cohort,
           (CAST(substr(s.month, 1, 4) AS INT) - CAST(substr(f.cohort, 1, 4) AS INT)) * 12
         + (CAST(substr(s.month, 6, 2) AS INT) - CAST(substr(f.cohort, 6, 2) AS INT)) AS months_since
    FROM sales s
    JOIN first_month f ON f.customer_id = s.customer_id
), counts AS (
    SELECT cohort, months_since, COUNT(*) AS active
    FROM activity
    GROUP BY cohort, months_since
)
SELECT cohort, months_since, active,
       FIRST_VALUE(active) OVER (PARTITION BY cohort ORDER BY months_since) AS cohort_size,
       ROUND(100.0 * active / FIRST_VALUE(active) OVER (PARTITION BY cohort ORDER BY months_since), 1) AS retention_pct
FROM counts
WHERE cohort < '2011-12' AND months_since <= 12
ORDER BY cohort, months_since;
