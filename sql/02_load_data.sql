-- ==============================================================================
-- 02_load_data.sql
-- Loads CSV data into CloudSync database
-- Note: In this project, data loading is handled by R/01_setup_database.R
-- using RSQLite. This file documents the equivalent SQL approach.
-- ==============================================================================

-- SQLite CSV import (run from sqlite3 CLI):
--
-- .mode csv
-- .import --skip 1 data/raw/customers.csv customers
-- .import --skip 1 data/raw/subscriptions.csv subscriptions
-- .import --skip 1 data/raw/activity_logs.csv activity_logs
-- .import --skip 1 data/raw/support_tickets.csv support_tickets

-- Verify row counts after loading
SELECT 'customers' AS table_name, COUNT(*) AS row_count FROM customers
UNION ALL
SELECT 'subscriptions', COUNT(*) FROM subscriptions
UNION ALL
SELECT 'activity_logs', COUNT(*) FROM activity_logs
UNION ALL
SELECT 'support_tickets', COUNT(*) FROM support_tickets;
