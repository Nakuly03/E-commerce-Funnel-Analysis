
-- SECTION A: Login failure rate overall and by error type


SELECT
    error_type,
    COUNT(*)                                                    AS occurrences,
    COUNT(DISTINCT user_id)                                     AS affected_users,
    ROUND(COUNT(*) /
        SUM(COUNT(*)) OVER () * 100, 2)                         AS pct_of_all_logins,
    ROUND(COUNT(DISTINCT user_id) /
        (SELECT COUNT(DISTINCT user_id)
         FROM vw_clean_events
         WHERE event_type = 'login_attempt') * 100, 2)          AS pct_of_login_users
FROM vw_clean_events
WHERE event_type = 'login_attempt'
GROUP BY error_type
ORDER BY occurrences DESC;


-- SECTION B: Did users who failed login still purchase?


WITH login_outcomes AS (
    SELECT
        user_id,
        MAX(CASE WHEN event_type = 'login_attempt'
                  AND status = 'failed' THEN 1 ELSE 0 END)      AS had_failed_login,
        MAX(CASE WHEN event_type = 'login_attempt'
                  AND status = 'success' THEN 1 ELSE 0 END)     AS had_success_login,
        MAX(CASE WHEN event_type = 'purchase' THEN 1 ELSE 0 END) AS did_purchase
    FROM vw_clean_events
    GROUP BY user_id
)
SELECT
    CASE
        WHEN had_failed_login = 1 AND had_success_login = 1 THEN 'Failed then Recovered'
        WHEN had_failed_login = 1 AND had_success_login = 0 THEN 'Failed — No Recovery'
        WHEN had_failed_login = 0 AND had_success_login = 1 THEN 'Direct Success'
        ELSE 'No Login Attempt'
    END                                                         AS login_journey,
    COUNT(*)                                                    AS users,
    SUM(did_purchase)                                           AS purchasers,
    ROUND(SUM(did_purchase) / COUNT(*) * 100, 2)               AS purchase_rate_pct
FROM login_outcomes
GROUP BY login_journey
ORDER BY users DESC;


-- SECTION C: Error rate by device and traffic source
-- Helps identify which channel/device has the worst login UX

SELECT
    device,
    traffic_source,
    COUNT(*)                                                    AS login_attempts,
    SUM(CASE WHEN status = 'failed' THEN 1 ELSE 0 END)         AS failures,
    SUM(CASE WHEN status = 'success' THEN 1 ELSE 0 END)        AS successes,
    ROUND(SUM(CASE WHEN status = 'failed' THEN 1 ELSE 0 END)
          / COUNT(*) * 100, 2)                                  AS failure_rate_pct
FROM vw_clean_events
WHERE event_type = 'login_attempt'
GROUP BY device, traffic_source
ORDER BY failure_rate_pct DESC;


-- SECTION D: Error type by device 


SELECT
    device,
    error_type,
    COUNT(*)                                                    AS occurrences,
    ROUND(COUNT(*) /
        SUM(COUNT(*)) OVER (PARTITION BY device) * 100, 2)     AS pct_within_device
FROM vw_clean_events
WHERE event_type = 'login_attempt'
  AND status = 'failed'
  AND error_type != 'none'
GROUP BY device, error_type
ORDER BY device, occurrences DESC;


-- SECTION E: Hourly login failure pattern
-- Spot infrastructure issues (e.g. timeouts peaking at certain hours)


SELECT
    event_hour,
    COUNT(*)                                                    AS total_logins,
    SUM(CASE WHEN status = 'failed' THEN 1 ELSE 0 END)         AS failures,
    ROUND(SUM(CASE WHEN status = 'failed' THEN 1 ELSE 0 END)
          / COUNT(*) * 100, 2)                                  AS failure_rate_pct
FROM vw_clean_events
WHERE event_type = 'login_attempt'
GROUP BY event_hour
ORDER BY event_hour;
