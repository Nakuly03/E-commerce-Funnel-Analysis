
-- SECTION A: Top-level revenue KPIs


SELECT
    COUNT(DISTINCT user_id)                                     AS paying_customers,
    COUNT(*)                                                    AS total_transactions,
    ROUND(SUM(amount), 2)                                       AS total_revenue,
    ROUND(AVG(amount), 2)                                       AS avg_order_value,
    ROUND(MIN(amount), 2)                                       AS min_order_value,
    ROUND(MAX(amount), 2)                                       AS max_order_value,
    ROUND(STDDEV(amount), 2)                                    AS stddev_order_value,
    -- Revenue per user who ever interacted (true monetisation rate)
    ROUND(SUM(amount) /
        (SELECT COUNT(DISTINCT user_id) FROM vw_clean_events), 2) AS revenue_per_visitor
FROM vw_clean_events
WHERE event_type = 'purchase'
  AND status = 'success';


-- SECTION B: Revenue by device


SELECT
    device,
    COUNT(DISTINCT user_id)                                     AS buyers,
    ROUND(SUM(amount), 2)                                       AS total_revenue,
    ROUND(AVG(amount), 2)                                       AS avg_order_value,
    ROUND(SUM(amount) / SUM(SUM(amount)) OVER () * 100, 2)     AS revenue_share_pct
FROM vw_clean_events
WHERE event_type = 'purchase'
  AND status = 'success'
GROUP BY device
ORDER BY total_revenue DESC;


-- SECTION C: Monthly revenue trend with MoM growth


WITH monthly AS (
    SELECT
        yr_month,
        COUNT(DISTINCT user_id)             AS buyers,
        COUNT(*)                            AS transactions,
        ROUND(SUM(amount), 2)               AS revenue
    FROM vw_clean_events
    WHERE event_type = 'purchase'
      AND status = 'success'
    GROUP BY yr_month
)
SELECT
    yr_month,
    buyers,
    transactions,
    revenue,
    LAG(revenue) OVER (ORDER BY yr_month)             AS prev_month_revenue,
    ROUND(
        (revenue - LAG(revenue) OVER (ORDER BY yr_month))
        / NULLIF(LAG(revenue) OVER (ORDER BY yr_month), 0) * 100, 2
    )                                                   AS mom_growth_pct,
    -- Running total
    ROUND(SUM(revenue) OVER (ORDER BY yr_month ROWS BETWEEN UNBOUNDED PRECEDING AND CURRENT ROW), 2)
                                                        AS cumulative_revenue
FROM monthly
ORDER BY yr_month;



-- SECTION D: AOV distribution buckets
-- Shows spread of order values — good for pricing strategy


SELECT
    CASE
        WHEN amount < 100  THEN '£0–99'
        WHEN amount < 200  THEN '£100–199'
        WHEN amount < 300  THEN '£200–299'
        WHEN amount < 400  THEN '£300–399'
        ELSE                    '£400+'
    END                                                 AS aov_bucket,
    COUNT(*)                                            AS transactions,
    COUNT(DISTINCT user_id)                             AS buyers,
    ROUND(SUM(amount), 2)                               AS bucket_revenue,
    ROUND(AVG(amount), 2)                               AS avg_in_bucket,
    ROUND(COUNT(*) / SUM(COUNT(*)) OVER () * 100, 2)   AS pct_of_transactions
FROM vw_clean_events
WHERE event_type = 'purchase'
  AND status = 'success'
GROUP BY aov_bucket
ORDER BY MIN(amount);


-- SECTION E: Hourly revenue pattern


SELECT
    event_hour,
    COUNT(*)                                            AS transactions,
    ROUND(SUM(amount), 2)                               AS revenue,
    ROUND(AVG(amount), 2)                               AS avg_order_value
FROM vw_clean_events
WHERE event_type = 'purchase'
  AND status = 'success'
GROUP BY event_hour
ORDER BY event_hour;
