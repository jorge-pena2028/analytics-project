-- ==============================================================================
-- 05_churn_segmentation.sql
-- Segment-level churn analysis to identify high-risk customer groups
-- ==============================================================================

-- -----------------------------------------------
-- 1. Churn Rate by Plan Tier
-- -----------------------------------------------
SELECT
    s.plan_tier,
    COUNT(DISTINCT CASE WHEN s.status = 'churned' THEN s.customer_id END) AS churned,
    COUNT(DISTINCT s.customer_id) AS total,
    ROUND(
        COUNT(DISTINCT CASE WHEN s.status = 'churned' THEN s.customer_id END) * 100.0 /
        COUNT(DISTINCT s.customer_id),
    1) AS churn_rate_pct
FROM subscriptions s
GROUP BY s.plan_tier
ORDER BY churn_rate_pct DESC;

-- -----------------------------------------------
-- 2. Churn Rate by Industry
-- -----------------------------------------------
SELECT
    c.industry,
    COUNT(DISTINCT CASE WHEN s.status = 'churned' THEN c.customer_id END) AS churned,
    COUNT(DISTINCT c.customer_id) AS total,
    ROUND(
        COUNT(DISTINCT CASE WHEN s.status = 'churned' THEN c.customer_id END) * 100.0 /
        COUNT(DISTINCT c.customer_id),
    1) AS churn_rate_pct
FROM customers c
JOIN subscriptions s ON c.customer_id = s.customer_id
GROUP BY c.industry
ORDER BY churn_rate_pct DESC;

-- -----------------------------------------------
-- 3. Churn Rate by Company Size
-- -----------------------------------------------
SELECT
    c.company_size,
    COUNT(DISTINCT CASE WHEN s.status = 'churned' THEN c.customer_id END) AS churned,
    COUNT(DISTINCT c.customer_id) AS total,
    ROUND(
        COUNT(DISTINCT CASE WHEN s.status = 'churned' THEN c.customer_id END) * 100.0 /
        COUNT(DISTINCT c.customer_id),
    1) AS churn_rate_pct
FROM customers c
JOIN subscriptions s ON c.customer_id = s.customer_id
GROUP BY c.company_size
ORDER BY churn_rate_pct DESC;

-- -----------------------------------------------
-- 4. Churn Rate by Region
-- -----------------------------------------------
SELECT
    c.region,
    COUNT(DISTINCT CASE WHEN s.status = 'churned' THEN c.customer_id END) AS churned,
    COUNT(DISTINCT c.customer_id) AS total,
    ROUND(
        COUNT(DISTINCT CASE WHEN s.status = 'churned' THEN c.customer_id END) * 100.0 /
        COUNT(DISTINCT c.customer_id),
    1) AS churn_rate_pct
FROM customers c
JOIN subscriptions s ON c.customer_id = s.customer_id
GROUP BY c.region
ORDER BY churn_rate_pct DESC;

-- -----------------------------------------------
-- 5. Cross-Tabulation: Plan Tier x Company Size
--    Identifies the highest-risk combinations
-- -----------------------------------------------
SELECT
    s.plan_tier,
    c.company_size,
    COUNT(DISTINCT c.customer_id) AS total_customers,
    COUNT(DISTINCT CASE WHEN s.status = 'churned' THEN c.customer_id END) AS churned,
    ROUND(
        COUNT(DISTINCT CASE WHEN s.status = 'churned' THEN c.customer_id END) * 100.0 /
        COUNT(DISTINCT c.customer_id),
    1) AS churn_rate_pct,
    ROUND(SUM(CASE WHEN s.status = 'churned' THEN s.monthly_revenue ELSE 0 END), 0) AS lost_mrr
FROM customers c
JOIN subscriptions s ON c.customer_id = s.customer_id
GROUP BY s.plan_tier, c.company_size
ORDER BY churn_rate_pct DESC;

-- -----------------------------------------------
-- 6. Churn Reasons Breakdown
-- -----------------------------------------------
SELECT
    churn_reason,
    COUNT(*) AS occurrences,
    ROUND(COUNT(*) * 100.0 / SUM(COUNT(*)) OVER (), 1) AS pct_of_total
FROM subscriptions
WHERE status = 'churned' AND churn_reason IS NOT NULL
GROUP BY churn_reason
ORDER BY occurrences DESC;

-- -----------------------------------------------
-- 7. Churn Reasons by Plan Tier
-- -----------------------------------------------
SELECT
    plan_tier,
    churn_reason,
    COUNT(*) AS occurrences,
    ROUND(COUNT(*) * 100.0 / SUM(COUNT(*)) OVER (PARTITION BY plan_tier), 1) AS pct_within_tier
FROM subscriptions
WHERE status = 'churned' AND churn_reason IS NOT NULL
GROUP BY plan_tier, churn_reason
ORDER BY plan_tier, occurrences DESC;

-- -----------------------------------------------
-- 8. Cohort Analysis: Churn Rate by Signup Quarter
-- -----------------------------------------------
SELECT
    CASE
        WHEN CAST(strftime('%m', c.signup_date) AS INTEGER) BETWEEN 1 AND 3
            THEN strftime('%Y', c.signup_date) || '-Q1'
        WHEN CAST(strftime('%m', c.signup_date) AS INTEGER) BETWEEN 4 AND 6
            THEN strftime('%Y', c.signup_date) || '-Q2'
        WHEN CAST(strftime('%m', c.signup_date) AS INTEGER) BETWEEN 7 AND 9
            THEN strftime('%Y', c.signup_date) || '-Q3'
        ELSE strftime('%Y', c.signup_date) || '-Q4'
    END AS signup_cohort,
    COUNT(DISTINCT c.customer_id) AS total_customers,
    COUNT(DISTINCT CASE WHEN s.status = 'churned' THEN c.customer_id END) AS churned,
    ROUND(
        COUNT(DISTINCT CASE WHEN s.status = 'churned' THEN c.customer_id END) * 100.0 /
        COUNT(DISTINCT c.customer_id),
    1) AS churn_rate_pct
FROM customers c
JOIN subscriptions s ON c.customer_id = s.customer_id
GROUP BY signup_cohort
ORDER BY signup_cohort;
