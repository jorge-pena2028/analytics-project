-- ==============================================================================
-- 04_kpi_queries.sql
-- Core business KPI calculations for CloudSync churn analysis
-- ==============================================================================

-- -----------------------------------------------
-- 1. Monthly Churn Rate
--    = Customers churned in month / Active customers at start of month
-- -----------------------------------------------
WITH monthly_churn AS (
    SELECT
        strftime('%Y-%m', end_date) AS churn_month,
        COUNT(DISTINCT customer_id) AS churned_customers
    FROM subscriptions
    WHERE status = 'churned'
    GROUP BY strftime('%Y-%m', end_date)
),
monthly_active AS (
    SELECT
        strftime('%Y-%m', month) AS active_month,
        COUNT(DISTINCT customer_id) AS active_customers
    FROM activity_logs
    GROUP BY strftime('%Y-%m', month)
)
SELECT
    a.active_month AS month,
    a.active_customers,
    COALESCE(c.churned_customers, 0) AS churned_customers,
    ROUND(COALESCE(c.churned_customers, 0) * 100.0 / a.active_customers, 2) AS churn_rate_pct
FROM monthly_active a
LEFT JOIN monthly_churn c ON a.active_month = c.churn_month
ORDER BY a.active_month;

-- -----------------------------------------------
-- 2. Monthly Recurring Revenue (MRR) Breakdown
--    Total MRR, new MRR, churned MRR, expansion, contraction
-- -----------------------------------------------
WITH months AS (
    SELECT DISTINCT strftime('%Y-%m', month) AS ym FROM activity_logs
),
mrr_by_month AS (
    SELECT
        m.ym,
        SUM(CASE WHEN s.status = 'active' OR s.end_date >= DATE(m.ym || '-01', '+1 month')
            THEN s.monthly_revenue ELSE 0 END) AS total_mrr
    FROM months m
    CROSS JOIN subscriptions s
    WHERE s.start_date <= DATE(m.ym || '-28')
      AND (s.end_date IS NULL OR s.end_date >= DATE(m.ym || '-01'))
    GROUP BY m.ym
),
churned_mrr AS (
    SELECT
        strftime('%Y-%m', end_date) AS ym,
        SUM(monthly_revenue) AS lost_mrr
    FROM subscriptions
    WHERE status = 'churned'
    GROUP BY strftime('%Y-%m', end_date)
)
SELECT
    mrr.ym AS month,
    ROUND(mrr.total_mrr, 0) AS total_mrr,
    COALESCE(ROUND(ch.lost_mrr, 0), 0) AS churned_mrr
FROM mrr_by_month mrr
LEFT JOIN churned_mrr ch ON mrr.ym = ch.ym
ORDER BY mrr.ym;

-- -----------------------------------------------
-- 3. Customer Lifetime Value (CLV)
--    = Average monthly revenue * Average customer lifespan (months)
-- -----------------------------------------------
SELECT
    plan_tier,
    ROUND(AVG(monthly_revenue), 2) AS avg_monthly_revenue,
    ROUND(AVG(
        CASE WHEN end_date IS NOT NULL
        THEN JULIANDAY(end_date) - JULIANDAY(start_date)
        ELSE JULIANDAY('2025-12-31') - JULIANDAY(start_date)
        END
    ) / 30, 1) AS avg_lifespan_months,
    ROUND(
        AVG(monthly_revenue) *
        AVG(CASE WHEN end_date IS NOT NULL
            THEN (JULIANDAY(end_date) - JULIANDAY(start_date)) / 30
            ELSE (JULIANDAY('2025-12-31') - JULIANDAY(start_date)) / 30
        END),
    2) AS estimated_clv
FROM subscriptions
WHERE status IN ('active', 'churned')
GROUP BY plan_tier
ORDER BY estimated_clv DESC;

-- -----------------------------------------------
-- 4. Average Revenue Per Account (ARPA) by Segment
-- -----------------------------------------------
SELECT
    c.industry,
    c.company_size,
    COUNT(DISTINCT c.customer_id) AS customer_count,
    ROUND(AVG(s.monthly_revenue), 2) AS arpa
FROM customers c
JOIN subscriptions s ON c.customer_id = s.customer_id
WHERE s.status = 'active'
GROUP BY c.industry, c.company_size
ORDER BY arpa DESC;

-- -----------------------------------------------
-- 5. Overall Summary KPIs
-- -----------------------------------------------
SELECT
    (SELECT COUNT(DISTINCT customer_id) FROM subscriptions WHERE status = 'active') AS active_customers,
    (SELECT COUNT(DISTINCT customer_id) FROM subscriptions WHERE status = 'churned') AS churned_customers,
    (SELECT ROUND(SUM(monthly_revenue), 0) FROM subscriptions WHERE status = 'active') AS current_mrr,
    (SELECT ROUND(SUM(monthly_revenue), 0) FROM subscriptions WHERE status = 'churned') AS lost_mrr,
    ROUND(
        (SELECT COUNT(DISTINCT customer_id) FROM subscriptions WHERE status = 'churned') * 100.0 /
        (SELECT COUNT(DISTINCT customer_id) FROM customers),
    1) AS overall_churn_rate_pct;
