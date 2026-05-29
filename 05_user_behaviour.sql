
-- SECTION A: User journey classification
-- What % of users completed each possible path?


WITH user_journey AS (
    SELECT
        user_id,
        MAX(CASE WHEN event_type = 'interacted'    THEN 1 ELSE 0 END) AS did_interact,
        MAX(CASE WHEN event_type = 'login_attempt' THEN 1 ELSE 0 END) AS did_login_attempt,
        MAX(CASE WHEN event_type = 'login_attempt'
                  AND status = 'success'           THEN 1 ELSE 0 END) AS did_login_success,
        MAX(CASE WHEN event_type = 'purchase'      THEN 1 ELSE 0 END) AS did_purchase
    FROM vw_clean_events
    GROUP BY user_id
)
SELECT
    CASE
        WHEN did_interact = 1 AND did_login_attempt = 1
             AND did_login_success = 1 AND did_purchase = 1 THEN 'Full Journey ✓'
        WHEN did_interact = 1 AND did_login_attempt = 1
             AND did_login_success = 1 AND did_purchase = 0 THEN 'Logged In — No Purchase'
        WHEN did_interact = 1 AND did_login_attempt = 1
             AND did_login_success = 0                      THEN 'Login Failed — Dropped'
        WHEN did_interact = 1 AND did_login_attempt = 0    THEN 'Interacted — No Login'
        ELSE 'Other'
    END                                                         AS journey_path,
    COUNT(*)                                                    AS users,
    ROUND(COUNT(*) / SUM(COUNT(*)) OVER () * 100, 2)           AS pct_of_all_users
FROM user_journey
GROUP BY journey_path
ORDER BY users DESC;


-- SECTION B: Session depth — how many events per session?


SELECT
    event_count_per_session,
    COUNT(*)                                                    AS sessions,
    ROUND(COUNT(*) / SUM(COUNT(*)) OVER () * 100, 2)           AS pct_of_sessions
FROM (
    SELECT
        session_id,
        COUNT(*) AS event_count_per_session
    FROM vw_clean_events
    GROUP BY session_id
) session_depth
GROUP BY event_count_per_session
ORDER BY event_count_per_session;


-- SECTION C: Time to purchase (minutes from first interaction)


WITH session_times AS (
    SELECT
        user_id,
        session_id,
        MIN(CASE WHEN event_type = 'interacted'
                 THEN event_time END)                           AS first_interaction,
        MAX(CASE WHEN event_type = 'purchase'
                 AND status = 'success'
                 THEN event_time END)                           AS purchase_time
    FROM vw_clean_events
    GROUP BY user_id, session_id
    HAVING first_interaction IS NOT NULL
       AND purchase_time IS NOT NULL
)
SELECT
    ROUND(AVG(TIMESTAMPDIFF(MINUTE, first_interaction, purchase_time)), 1) AS avg_minutes_to_purchase,
    MIN(TIMESTAMPDIFF(MINUTE, first_interaction, purchase_time))            AS min_minutes,
    MAX(TIMESTAMPDIFF(MINUTE, first_interaction, purchase_time))            AS max_minutes,
    -- Bucket distribution
    SUM(CASE WHEN TIMESTAMPDIFF(MINUTE, first_interaction, purchase_time) <= 5  THEN 1 ELSE 0 END) AS within_5min,
    SUM(CASE WHEN TIMESTAMPDIFF(MINUTE, first_interaction, purchase_time) BETWEEN 6 AND 10 THEN 1 ELSE 0 END) AS min_6_to_10,
    SUM(CASE WHEN TIMESTAMPDIFF(MINUTE, first_interaction, purchase_time) > 10  THEN 1 ELSE 0 END) AS over_10min
FROM session_times;


-- SECTION D: Peak activity — day of week × hour heatmap data


SELECT
    day_of_week,
    event_hour,
    COUNT(DISTINCT user_id)                                     AS active_users,
    COUNT(DISTINCT CASE WHEN event_type = 'purchase'
                        THEN user_id END)                       AS purchasers,
    ROUND(SUM(CASE WHEN event_type = 'purchase'
                   THEN amount ELSE 0 END), 2)                  AS revenue
FROM vw_clean_events
GROUP BY day_of_week, event_hour
ORDER BY
    FIELD(day_of_week,'Monday','Tuesday','Wednesday','Thursday','Friday','Saturday','Sunday'),
    event_hour;


-- SECTION E: Monthly user cohort — first seen vs purchased


WITH first_seen AS (
    SELECT
        user_id,
        DATE_FORMAT(MIN(event_time), '%Y-%m')                   AS cohort_month
    FROM vw_clean_events
    GROUP BY user_id
),
purchases AS (
    SELECT DISTINCT user_id FROM vw_clean_events
    WHERE event_type = 'purchase' AND status = 'success'
)
SELECT
    f.cohort_month,
    COUNT(DISTINCT f.user_id)                                   AS cohort_size,
    COUNT(DISTINCT p.user_id)                                   AS converted_users,
    ROUND(COUNT(DISTINCT p.user_id) /
          COUNT(DISTINCT f.user_id) * 100, 2)                   AS cohort_cvr_pct
FROM first_seen f
LEFT JOIN purchases p ON f.user_id = p.user_id
GROUP BY f.cohort_month
ORDER BY f.cohort_month;

-- SECTION F: User value segmentation
-- Classify buyers by how much they spent


WITH buyer_spend AS (
    SELECT
        user_id,
        device,
        traffic_source,
        COUNT(*)                                AS total_purchases,
        ROUND(SUM(amount), 2)                   AS total_spend,
        ROUND(AVG(amount), 2)                   AS avg_order_value,
        MIN(event_date)                         AS first_purchase_date,
        MAX(event_date)                         AS last_purchase_date
    FROM vw_clean_events
    WHERE event_type = 'purchase'
      AND status = 'success'
    GROUP BY user_id, device, traffic_source
)
SELECT
    CASE
        WHEN total_spend >= 400 THEN 'High Value (£400+)'
        WHEN total_spend >= 200 THEN 'Mid Value (£200–399)'
        ELSE                         'Low Value (<£200)'
    END                                                     AS value_segment,
    COUNT(*)                                                AS users,
    ROUND(AVG(total_spend), 2)                              AS avg_spend,
    ROUND(AVG(avg_order_value), 2)                          AS avg_aov,
    ROUND(SUM(total_spend), 2)                              AS segment_revenue,
    ROUND(SUM(total_spend) /
          SUM(SUM(total_spend)) OVER () * 100, 2)           AS revenue_share_pct
FROM buyer_spend
GROUP BY value_segment
ORDER BY avg_spend DESC;


-- SECTION G: Engagement tier — how deeply did users engage?


WITH user_events AS (
    SELECT
        user_id,
        COUNT(*)                                            AS total_events,
        COUNT(DISTINCT event_type)                          AS distinct_event_types,
        MAX(CASE WHEN event_type = 'purchase' THEN 1 END)  AS is_buyer
    FROM vw_clean_events
    GROUP BY user_id
)
SELECT
    CASE
        WHEN total_events = 1                          THEN '1 — Bounced'
        WHEN total_events = 2 AND is_buyer IS NULL     THEN '2 — Browsed Only'
        WHEN total_events = 2 AND is_buyer = 1         THEN '2 — Quick Buyer'
        WHEN total_events = 3 AND is_buyer IS NULL     THEN '3 — Engaged Non-Buyer'
        WHEN total_events = 3 AND is_buyer = 1         THEN '3 — Full Funnel Buyer'
        ELSE 'Other'
    END                                                     AS engagement_tier,
    COUNT(*)                                                AS users,
    ROUND(COUNT(*) / SUM(COUNT(*)) OVER () * 100, 2)       AS pct_of_users,
    SUM(COALESCE(is_buyer, 0))                              AS buyers_in_tier
FROM user_events
GROUP BY engagement_tier
ORDER BY users DESC;