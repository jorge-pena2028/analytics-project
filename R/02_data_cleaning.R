# ==============================================================================
# 02_data_cleaning.R
# Reads from SQLite, cleans data, creates analysis-ready dataset
# ==============================================================================

library(DBI)
library(RSQLite)
library(dplyr)

# Paths
project_root <- normalizePath(file.path(dirname(getwd()), "."), winslash = "/")
if (!file.exists(file.path(project_root, "data", "cloudsync.db"))) {
  project_root <- normalizePath(".", winslash = "/")
}

db_path     <- file.path(project_root, "data", "cloudsync.db")
cleaned_dir <- file.path(project_root, "data", "cleaned")
if (!dir.exists(cleaned_dir)) dir.create(cleaned_dir, recursive = TRUE)

con <- dbConnect(SQLite(), db_path)

# --- Pull data using SQL joins ---
cat("Querying database...\n")

# Customer-level analysis dataset
analysis_query <- "
SELECT
    c.customer_id,
    c.company_name,
    c.industry,
    c.company_size,
    c.signup_date,
    c.region,
    s.plan_tier,
    s.monthly_revenue,
    s.status AS subscription_status,
    s.churn_reason,
    s.start_date AS sub_start_date,
    s.end_date AS sub_end_date
FROM customers c
JOIN (
    -- Get the most recent subscription per customer
    SELECT *
    FROM subscriptions
    WHERE subscription_id IN (
        SELECT MAX(subscription_id) FROM subscriptions GROUP BY customer_id
    )
) s ON c.customer_id = s.customer_id
"

customers_df <- dbGetQuery(con, analysis_query)

# Activity summary per customer
activity_query <- "
SELECT
    customer_id,
    COUNT(*) AS months_active,
    ROUND(AVG(logins), 1) AS avg_monthly_logins,
    ROUND(AVG(storage_used_gb), 1) AS avg_storage_gb,
    ROUND(AVG(files_uploaded), 1) AS avg_files_uploaded,
    ROUND(AVG(api_calls), 1) AS avg_api_calls,
    ROUND(AVG(features_used), 1) AS avg_features_used,
    MAX(logins) AS max_logins,
    MIN(logins) AS min_logins
FROM activity_logs
GROUP BY customer_id
"

activity_df <- dbGetQuery(con, activity_query)

# Login trend: compare last 3 months to earlier
login_trend_query <- "
WITH customer_months AS (
    SELECT
        a.customer_id,
        a.month,
        a.logins,
        ROW_NUMBER() OVER (PARTITION BY a.customer_id ORDER BY a.month DESC) AS rn,
        COUNT(*) OVER (PARTITION BY a.customer_id) AS total_months
    FROM activity_logs a
)
SELECT
    customer_id,
    ROUND(AVG(CASE WHEN rn <= 3 THEN logins END), 1) AS recent_avg_logins,
    ROUND(AVG(CASE WHEN rn > 3 THEN logins END), 1) AS earlier_avg_logins
FROM customer_months
WHERE total_months > 3
GROUP BY customer_id
"

login_trend_df <- dbGetQuery(con, login_trend_query)

# Support ticket summary per customer
ticket_query <- "
SELECT
    customer_id,
    COUNT(*) AS total_tickets,
    SUM(CASE WHEN priority IN ('high', 'critical') THEN 1 ELSE 0 END) AS high_pri_tickets,
    ROUND(AVG(resolution_hours), 1) AS avg_resolution_hours,
    ROUND(AVG(satisfaction_score), 1) AS avg_satisfaction
FROM support_tickets
GROUP BY customer_id
"

tickets_df <- dbGetQuery(con, ticket_query)

dbDisconnect(con)

# --- Merge all datasets ---
cat("Merging datasets...\n")

analysis_data <- customers_df %>%
  left_join(activity_df, by = "customer_id") %>%
  left_join(login_trend_df, by = "customer_id") %>%
  left_join(tickets_df, by = "customer_id")

# --- Data Cleaning ---
cat("Cleaning data...\n")

analysis_data <- analysis_data %>%
  mutate(
    # Parse dates
    signup_date = as.Date(signup_date),
    sub_start_date = as.Date(sub_start_date),
    sub_end_date = as.Date(sub_end_date),

    # Binary churn flag
    is_churned = as.integer(subscription_status == "churned"),

    # Customer tenure in months
    end_for_tenure = as.Date(ifelse(is.na(sub_end_date), "2025-12-31", as.character(sub_end_date))),
    tenure_months = as.numeric(difftime(end_for_tenure, signup_date, units = "days")) / 30,

    # Login trend (ratio: recent / earlier, <1 means declining)
    login_trend = ifelse(!is.na(earlier_avg_logins) & earlier_avg_logins > 0,
                         round(recent_avg_logins / earlier_avg_logins, 2), NA),

    # Ticket intensity (tickets per month active)
    ticket_intensity = ifelse(!is.na(months_active) & months_active > 0,
                              round(total_tickets / months_active, 2), 0),

    # Fill NAs for customers with no tickets
    total_tickets = ifelse(is.na(total_tickets), 0, total_tickets),
    high_pri_tickets = ifelse(is.na(high_pri_tickets), 0, high_pri_tickets),
    avg_resolution_hours = ifelse(is.na(avg_resolution_hours), NA, avg_resolution_hours),
    avg_satisfaction = ifelse(is.na(avg_satisfaction), NA, avg_satisfaction),
    ticket_intensity = ifelse(is.na(ticket_intensity), 0, ticket_intensity),

    # Factor levels for categorical variables
    plan_tier = factor(plan_tier, levels = c("Basic", "Professional", "Enterprise")),
    company_size = factor(company_size,
      levels = c("Small (1-10)", "Medium (11-50)", "Large (51-200)")),
    industry = as.factor(industry),
    region = as.factor(region)
  )

# --- Summary ---
cat("\nCleaned dataset summary:\n")
cat("  Rows:", nrow(analysis_data), "\n")
cat("  Columns:", ncol(analysis_data), "\n")
cat("  Churned:", sum(analysis_data$is_churned), "\n")
cat("  Retained:", sum(analysis_data$is_churned == 0), "\n")
cat("  Churn rate:", round(mean(analysis_data$is_churned) * 100, 1), "%\n")

# --- Export ---
output_path <- file.path(cleaned_dir, "churn_analysis_dataset.csv")
write.csv(analysis_data, output_path, row.names = FALSE)
cat("\nCleaned dataset saved to", output_path, "\n")
