-- STEP 1: Full data audit 


SELECT
    COUNT(*)                                                        AS total_rows,
    COUNT(DISTINCT user_id)                                         AS unique_users,
    COUNT(DISTINCT session_id)                                      AS unique_sessions,
    MIN(event_time)                                                 AS earliest_event,
    MAX(event_time)                                                 AS latest_event,
    DATEDIFF(MAX(event_time), MIN(event_time))                      AS date_span_days,
    SUM(CASE WHEN event_id    IS NULL THEN 1 ELSE 0 END)            AS null_event_id,
    SUM(CASE WHEN user_id     IS NULL THEN 1 ELSE 0 END)            AS null_user_id,
    SUM(CASE WHEN event_time  IS NULL THEN 1 ELSE 0 END)            AS null_event_time,
    SUM(CASE WHEN event_type  IS NULL THEN 1 ELSE 0 END)            AS null_event_type,
    SUM(CASE WHEN status      IS NULL THEN 1 ELSE 0 END)            AS null_status,
    SUM(CASE WHEN device      IS NULL THEN 1 ELSE 0 END)            AS null_device,
    SUM(CASE WHEN traffic_source IS NULL THEN 1 ELSE 0 END)         AS null_source,
    SUM(CASE WHEN amount      IS NULL THEN 1 ELSE 0 END)            AS null_amount
FROM ecommerce_events;

-- STEP 2: Event type distribution


SELECT
    event_type,
    status,
    COUNT(*)                                AS row_count,
    ROUND(COUNT(*) / SUM(COUNT(*)) OVER () * 100, 2) AS pct_of_total
FROM ecommerce_events
GROUP BY event_type, status
ORDER BY event_type, status;


-- STEP 3: Error type breakdown for failed login attempts


SELECT
    error_type,
    COUNT(*)                                AS occurrences,
    ROUND(COUNT(*) /
        (SELECT COUNT(*) FROM ecommerce_events WHERE status = 'failed') * 100, 2
    )                                       AS pct_of_all_failures
FROM ecommerce_events
WHERE status = 'failed'
  AND error_type IS NOT NULL
GROUP BY error_type
ORDER BY occurrences DESC;

-- STEP 4: Duplicate check


SELECT
    user_id, session_id, event_time, event_type,
    COUNT(*) AS duplicate_count
FROM ecommerce_events
GROUP BY user_id, session_id, event_time, event_type
HAVING COUNT(*) > 1
ORDER BY duplicate_count DESC
LIMIT 20;


-- STEP 5: Create the clean VIEW


CREATE OR REPLACE VIEW vw_clean_events AS
SELECT
    event_id,
    user_id,
    session_id,
    event_time,
    DATE(event_time)                        AS event_date,
    HOUR(event_time)                        AS event_hour,
    DAYNAME(event_time)                     AS day_of_week,
    DATE_FORMAT(event_time, '%Y-%m')        AS yr_month,
    event_type,
    status,
    COALESCE(error_type, 'none')            AS error_type,
    device,
    traffic_source,
    COALESCE(amount, 0)                     AS amount
FROM ecommerce_events
WHERE
    user_id     IS NOT NULL
    AND event_time  IS NOT NULL
    AND event_type  IS NOT NULL
    AND status      IS NOT NULL;

-- Verify clean view
SELECT COUNT(*) AS clean_rows FROM vw_clean_events;
