-- ==============================================================================
-- 06_behavioral_signals.sql
-- Identifies behavioral patterns that predict customer churn
-- ==============================================================================

-- -----------------------------------------------
-- 1. Average Engagement: Churned vs. Retained
--    Compares mean usage metrics across both groups
-- -----------------------------------------------
SELECT
    CASE WHEN s.status = 'churned' THEN 'Churned' ELSE 'Retained' END AS customer_group,
    COUNT(DISTINCT a.customer_id) AS customers,
    ROUND(AVG(a.logins), 1) AS avg_logins,
    ROUND(AVG(a.storage_used_gb), 1) AS avg_storage_gb,
    ROUND(AVG(a.files_uploaded), 1) AS avg_uploads,
    ROUND(AVG(a.api_calls), 1) AS avg_api_calls,
    ROUND(AVG(a.features_used), 1) AS avg_features_used
FROM activity_logs a
JOIN (
    SELECT customer_id, MAX(status) AS status
    FROM subscriptions
    GROUP BY customer_id
) s ON a.customer_id = s.customer_id
GROUP BY customer_group;

-- -----------------------------------------------
-- 2. Login Trend Before Churn
--    Average logins in last 3 months vs. prior months
--    for churned customers only
-- -----------------------------------------------
WITH churned AS (
    SELECT customer_id, MAX(end_date) AS churn_date
    FROM subscriptions
    WHERE status = 'churned'
    GROUP BY customer_id
),
tagged_activity AS (
    SELECT
        a.customer_id,
        a.month,
        a.logins,
        CASE
            WHEN a.month >= DATE(c.churn_date, '-3 months') THEN 'last_3_months'
            ELSE 'earlier'
        END AS period
    FROM activity_logs a
    JOIN churned c ON a.customer_id = c.customer_id
)
SELECT
    period,
    COUNT(*) AS months_observed,
    ROUND(AVG(logins), 1) AS avg_logins,
    ROUND(AVG(logins) * 1.0 /
        NULLIF((SELECT AVG(logins) FROM tagged_activity WHERE period = 'earlier'), 0) * 100,
    1) AS pct_of_baseline
FROM tagged_activity
GROUP BY period
ORDER BY period DESC;

-- -----------------------------------------------
-- 3. Support Ticket Intensity: Churned vs. Retained
-- -----------------------------------------------
WITH customer_tickets AS (
    SELECT
        t.customer_id,
        COUNT(*) AS total_tickets,
        SUM(CASE WHEN t.priority IN ('high', 'critical') THEN 1 ELSE 0 END) AS high_pri_tickets,
        ROUND(AVG(t.resolution_hours), 1) AS avg_resolution_hrs,
        ROUND(AVG(t.satisfaction_score), 2) AS avg_satisfaction
    FROM support_tickets t
    GROUP BY t.customer_id
),
customer_status AS (
    SELECT customer_id,
        CASE WHEN MAX(CASE WHEN status = 'churned' THEN 1 ELSE 0 END) = 1
            THEN 'Churned' ELSE 'Retained' END AS grp
    FROM subscriptions
    GROUP BY customer_id
)
SELECT
    cs.grp AS customer_group,
    COUNT(DISTINCT cs.customer_id) AS customers,
    ROUND(AVG(COALESCE(ct.total_tickets, 0)), 1) AS avg_total_tickets,
    ROUND(AVG(COALESCE(ct.high_pri_tickets, 0)), 1) AS avg_high_pri_tickets,
    ROUND(AVG(ct.avg_resolution_hrs), 1) AS avg_resolution_hrs,
    ROUND(AVG(ct.avg_satisfaction), 2) AS avg_csat
FROM customer_status cs
LEFT JOIN customer_tickets ct ON cs.customer_id = ct.customer_id
GROUP BY cs.grp;

-- -----------------------------------------------
-- 4. Feature Adoption Breadth
--    Customers using fewer features churn more
-- -----------------------------------------------
WITH avg_features AS (
    SELECT
        customer_id,
        ROUND(AVG(features_used), 1) AS avg_features
    FROM activity_logs
    GROUP BY customer_id
),
customer_status AS (
    SELECT customer_id,
        CASE WHEN MAX(CASE WHEN status = 'churned' THEN 1 ELSE 0 END) = 1
            THEN 'Churned' ELSE 'Retained' END AS grp
    FROM subscriptions
    GROUP BY customer_id
)
SELECT
    cs.grp AS customer_group,
    ROUND(AVG(af.avg_features), 1) AS avg_features_used,
    MIN(af.avg_features) AS min_features,
    MAX(af.avg_features) AS max_features
FROM customer_status cs
JOIN avg_features af ON cs.customer_id = af.customer_id
GROUP BY cs.grp;

-- -----------------------------------------------
-- 5. Early Warning: Low-Engagement Active Customers
--    Active customers showing churn-like behavior
-- -----------------------------------------------
WITH recent_activity AS (
    SELECT
        customer_id,
        AVG(logins) AS avg_logins,
        AVG(features_used) AS avg_features
    FROM activity_logs
    WHERE month >= DATE('2025-12-31', '-3 months')
    GROUP BY customer_id
),
active_customers AS (
    SELECT DISTINCT customer_id
    FROM subscriptions
    WHERE status = 'active'
)
SELECT
    ac.customer_id,
    c.company_name,
    c.industry,
    s.plan_tier,
    s.monthly_revenue,
    ROUND(ra.avg_logins, 1) AS recent_avg_logins,
    ROUND(ra.avg_features, 1) AS recent_avg_features
FROM active_customers ac
JOIN recent_activity ra ON ac.customer_id = ra.customer_id
JOIN customers c ON ac.customer_id = c.customer_id
JOIN subscriptions s ON ac.customer_id = s.customer_id AND s.status = 'active'
WHERE ra.avg_logins < 5
   OR ra.avg_features < 3
ORDER BY s.monthly_revenue DESC
LIMIT 20;
