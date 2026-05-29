
-- SECTION A: Funnel stage counts — single pass using CASE WHEN

WITH funnel AS (
    SELECT
        COUNT(DISTINCT user_id)                                         AS s1_interacted,
        COUNT(DISTINCT CASE WHEN event_type = 'login_attempt'
                            THEN user_id END)                           AS s2_login_attempted,
        COUNT(DISTINCT CASE WHEN event_type = 'login_attempt'
                             AND status = 'success'
                            THEN user_id END)                           AS s3_login_success,
        COUNT(DISTINCT CASE WHEN event_type = 'purchase'
                             AND status = 'success'
                            THEN user_id END)                           AS s4_purchased
    FROM vw_clean_events
)
SELECT
    s1_interacted,
    s2_login_attempted,
    s3_login_success,
    s4_purchased,

    -- Stage-over-stage conversion rates
    ROUND(s2_login_attempted / s1_interacted    * 100, 2) AS cvr_to_login_attempt_pct,
    ROUND(s3_login_success   / s2_login_attempted * 100, 2) AS cvr_login_success_pct,
    ROUND(s4_purchased       / s3_login_success  * 100, 2) AS cvr_to_purchase_pct,

    -- Overall end-to-end conversion
    ROUND(s4_purchased       / s1_interacted    * 100, 2) AS overall_cvr_pct,

    -- Drop-off counts
    (s1_interacted    - s2_login_attempted) AS drop_s1_to_s2,
    (s2_login_attempted - s3_login_success) AS drop_s2_to_s3,
    (s3_login_success  - s4_purchased)      AS drop_s3_to_s4
FROM funnel;


-- SECTION B: Funnel by device — shows mobile vs desktop drop-off

WITH device_funnel AS (
    SELECT
        device,
        COUNT(DISTINCT user_id)                                         AS s1_interacted,
        COUNT(DISTINCT CASE WHEN event_type = 'login_attempt'
                            THEN user_id END)                           AS s2_login_attempted,
        COUNT(DISTINCT CASE WHEN event_type = 'login_attempt'
                             AND status = 'success'
                            THEN user_id END)                           AS s3_login_success,
        COUNT(DISTINCT CASE WHEN event_type = 'purchase'
                            THEN user_id END)                           AS s4_purchased
    FROM vw_clean_events
    GROUP BY device
)
SELECT
    device,
    s1_interacted,
    s2_login_attempted,
    s3_login_success,
    s4_purchased,
    ROUND(s4_purchased / s1_interacted * 100, 2)            AS overall_cvr_pct,
    ROUND(s3_login_success / s2_login_attempted * 100, 2)   AS login_success_rate_pct
FROM device_funnel
ORDER BY s4_purchased DESC;


-- SECTION C: Funnel by traffic source 


WITH source_funnel AS (
    SELECT
        traffic_source,
        COUNT(DISTINCT user_id)                                         AS s1_interacted,
        COUNT(DISTINCT CASE WHEN event_type = 'login_attempt'
                            THEN user_id END)                           AS s2_login_attempted,
        COUNT(DISTINCT CASE WHEN event_type = 'login_attempt'
                             AND status = 'success'
                            THEN user_id END)                           AS s3_login_success,
        COUNT(DISTINCT CASE WHEN event_type = 'purchase'
                            THEN user_id END)                           AS s4_purchased,
        ROUND(SUM(CASE WHEN event_type = 'purchase'
                       THEN amount ELSE 0 END), 2)                      AS total_revenue
    FROM vw_clean_events
    GROUP BY traffic_source
)
SELECT
    traffic_source,
    s1_interacted,
    s2_login_attempted,
    s3_login_success,
    s4_purchased,
    total_revenue,
    ROUND(s4_purchased / s1_interacted * 100, 2)            AS overall_cvr_pct,
    ROUND(total_revenue / NULLIF(s4_purchased, 0), 2)       AS revenue_per_buyer,
    ROUND(total_revenue / NULLIF(s1_interacted, 0), 2)      AS revenue_per_visitor
FROM source_funnel
ORDER BY overall_cvr_pct DESC;


-- SECTION D: Monthly funnel trend


SELECT
    yr_month,
    COUNT(DISTINCT user_id)                                             AS total_users,
    COUNT(DISTINCT CASE WHEN event_type = 'login_attempt'
                        THEN user_id END)                               AS login_attempted,
    COUNT(DISTINCT CASE WHEN event_type = 'login_attempt'
                         AND status = 'success'
                        THEN user_id END)                               AS login_success,
    COUNT(DISTINCT CASE WHEN event_type = 'purchase'
                        THEN user_id END)                               AS purchasers,
    ROUND(SUM(CASE WHEN event_type = 'purchase'
                   THEN amount ELSE 0 END), 2)                          AS monthly_revenue,
    ROUND(
        COUNT(DISTINCT CASE WHEN event_type = 'purchase'
                            THEN user_id END) /
        COUNT(DISTINCT user_id) * 100, 2
    )                                                                   AS monthly_cvr_pct
FROM vw_clean_events
GROUP BY yr_month
ORDER BY yr_month;
