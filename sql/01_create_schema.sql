-- ==============================================================================
-- 01_create_schema.sql
-- CloudSync SaaS Database Schema
-- Creates normalized tables for customer churn analysis
-- ==============================================================================

DROP TABLE IF EXISTS support_tickets;
DROP TABLE IF EXISTS activity_logs;
DROP TABLE IF EXISTS subscriptions;
DROP TABLE IF EXISTS customers;

-- Customer master data
CREATE TABLE customers (
    customer_id   INTEGER PRIMARY KEY,
    company_name  TEXT NOT NULL,
    industry      TEXT NOT NULL CHECK (industry IN (
        'Technology', 'Healthcare', 'Retail', 'Finance', 'Education', 'Manufacturing'
    )),
    company_size  TEXT NOT NULL CHECK (company_size IN (
        'Small (1-10)', 'Medium (11-50)', 'Large (51-200)'
    )),
    signup_date   DATE NOT NULL,
    region        TEXT NOT NULL CHECK (region IN (
        'Northeast', 'Southeast', 'Midwest', 'West', 'International'
    ))
);

-- Subscription events (start, upgrade, downgrade, churn)
CREATE TABLE subscriptions (
    subscription_id  INTEGER PRIMARY KEY,
    customer_id      INTEGER NOT NULL REFERENCES customers(customer_id),
    plan_tier        TEXT NOT NULL CHECK (plan_tier IN ('Basic', 'Professional', 'Enterprise')),
    monthly_revenue  REAL NOT NULL CHECK (monthly_revenue > 0),
    start_date       DATE NOT NULL,
    end_date         DATE,
    status           TEXT NOT NULL CHECK (status IN ('active', 'churned', 'upgraded', 'downgraded')),
    churn_reason     TEXT CHECK (churn_reason IN (
        'price', 'competitor', 'no_longer_needed', 'poor_support', 'missing_features', NULL
    ))
);

-- Monthly engagement metrics per customer
CREATE TABLE activity_logs (
    customer_id    INTEGER NOT NULL REFERENCES customers(customer_id),
    month          DATE NOT NULL,
    logins         INTEGER NOT NULL DEFAULT 0,
    storage_used_gb REAL NOT NULL DEFAULT 0,
    files_uploaded INTEGER NOT NULL DEFAULT 0,
    api_calls      INTEGER NOT NULL DEFAULT 0,
    features_used  INTEGER NOT NULL DEFAULT 0 CHECK (features_used BETWEEN 0 AND 12),
    PRIMARY KEY (customer_id, month)
);

-- Support interaction history
CREATE TABLE support_tickets (
    ticket_id          INTEGER PRIMARY KEY,
    customer_id        INTEGER NOT NULL REFERENCES customers(customer_id),
    created_date       DATE NOT NULL,
    category           TEXT NOT NULL CHECK (category IN (
        'billing', 'technical', 'feature_request', 'onboarding'
    )),
    priority           TEXT NOT NULL CHECK (priority IN ('low', 'medium', 'high', 'critical')),
    resolution_hours   REAL NOT NULL CHECK (resolution_hours > 0),
    satisfaction_score INTEGER CHECK (satisfaction_score BETWEEN 1 AND 5)
);

-- Indexes for common query patterns
CREATE INDEX idx_subscriptions_customer ON subscriptions(customer_id);
CREATE INDEX idx_subscriptions_status ON subscriptions(status);
CREATE INDEX idx_activity_month ON activity_logs(month);
CREATE INDEX idx_tickets_customer ON support_tickets(customer_id);
CREATE INDEX idx_tickets_date ON support_tickets(created_date);
