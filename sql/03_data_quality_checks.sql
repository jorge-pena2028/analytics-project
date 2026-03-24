-- ==============================================================================
-- 03_data_quality_checks.sql
-- Data validation queries to ensure integrity before analysis
-- ==============================================================================

-- -----------------------------------------------
-- 1. NULL checks across all tables
-- -----------------------------------------------
SELECT 'customers' AS tbl,
    SUM(CASE WHEN customer_id IS NULL THEN 1 ELSE 0 END) AS null_id,
    SUM(CASE WHEN company_name IS NULL THEN 1 ELSE 0 END) AS null_name,
    SUM(CASE WHEN industry IS NULL THEN 1 ELSE 0 END) AS null_industry,
    SUM(CASE WHEN signup_date IS NULL THEN 1 ELSE 0 END) AS null_signup
FROM customers;

SELECT 'subscriptions' AS tbl,
    SUM(CASE WHEN subscription_id IS NULL THEN 1 ELSE 0 END) AS null_id,
    SUM(CASE WHEN customer_id IS NULL THEN 1 ELSE 0 END) AS null_customer,
    SUM(CASE WHEN plan_tier IS NULL THEN 1 ELSE 0 END) AS null_plan,
    SUM(CASE WHEN monthly_revenue IS NULL THEN 1 ELSE 0 END) AS null_revenue,
    SUM(CASE WHEN status IS NULL THEN 1 ELSE 0 END) AS null_status
FROM subscriptions;

-- -----------------------------------------------
-- 2. Orphaned foreign keys
-- -----------------------------------------------
SELECT 'orphaned_subscriptions' AS check_name, COUNT(*) AS issues
FROM subscriptions s
LEFT JOIN customers c ON s.customer_id = c.customer_id
WHERE c.customer_id IS NULL;

SELECT 'orphaned_activity_logs' AS check_name, COUNT(*) AS issues
FROM activity_logs a
LEFT JOIN customers c ON a.customer_id = c.customer_id
WHERE c.customer_id IS NULL;

SELECT 'orphaned_tickets' AS check_name, COUNT(*) AS issues
FROM support_tickets t
LEFT JOIN customers c ON t.customer_id = c.customer_id
WHERE c.customer_id IS NULL;

-- -----------------------------------------------
-- 3. Date range validation
-- -----------------------------------------------

-- No future signup dates
SELECT 'future_signups' AS check_name, COUNT(*) AS issues
FROM customers
WHERE signup_date > DATE('now');

-- Subscription end_date must be >= start_date
SELECT 'invalid_sub_dates' AS check_name, COUNT(*) AS issues
FROM subscriptions
WHERE end_date IS NOT NULL AND end_date < start_date;

-- Subscription start_date should be >= customer signup_date
SELECT 'sub_before_signup' AS check_name, COUNT(*) AS issues
FROM subscriptions s
JOIN customers c ON s.customer_id = c.customer_id
WHERE s.start_date < c.signup_date;

-- -----------------------------------------------
-- 4. Duplicate checks
-- -----------------------------------------------
SELECT 'duplicate_customers' AS check_name, COUNT(*) AS issues
FROM (
    SELECT customer_id, COUNT(*) AS cnt
    FROM customers
    GROUP BY customer_id
    HAVING cnt > 1
);

SELECT 'duplicate_activity' AS check_name, COUNT(*) AS issues
FROM (
    SELECT customer_id, month, COUNT(*) AS cnt
    FROM activity_logs
    GROUP BY customer_id, month
    HAVING cnt > 1
);

-- -----------------------------------------------
-- 5. Business rule validation
-- -----------------------------------------------

-- Revenue matches plan tier
SELECT 'revenue_mismatch' AS check_name, COUNT(*) AS issues
FROM subscriptions
WHERE (plan_tier = 'Basic' AND monthly_revenue != 29)
   OR (plan_tier = 'Professional' AND monthly_revenue != 79)
   OR (plan_tier = 'Enterprise' AND monthly_revenue != 199);

-- Active subscriptions should not have a churn_reason
SELECT 'active_with_churn_reason' AS check_name, COUNT(*) AS issues
FROM subscriptions
WHERE status = 'active' AND churn_reason IS NOT NULL;

-- Churned subscriptions must have a churn_reason
SELECT 'churned_no_reason' AS check_name, COUNT(*) AS issues
FROM subscriptions
WHERE status = 'churned' AND churn_reason IS NULL;

-- Features used within valid range (0-12)
SELECT 'features_out_of_range' AS check_name, COUNT(*) AS issues
FROM activity_logs
WHERE features_used < 0 OR features_used > 12;

-- Satisfaction score within valid range (1-5)
SELECT 'satisfaction_out_of_range' AS check_name, COUNT(*) AS issues
FROM support_tickets
WHERE satisfaction_score < 1 OR satisfaction_score > 5;
