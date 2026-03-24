# ==============================================================================
# 07_powerbi_export.R
# Exports dashboard-ready tables optimized for Power BI
# Creates: date dimension, fact tables, and pre-aggregated summary tables
# ==============================================================================

library(dplyr)
library(tidyr)

# --- Load Data ---
project_root <- normalizePath(file.path(dirname(getwd()), "."), winslash = "/")
if (!file.exists(file.path(project_root, "data", "cleaned", "churn_analysis_dataset.csv"))) {
  project_root <- normalizePath(".", winslash = "/")
}

raw_dir <- file.path(project_root, "data", "raw")
pbi_dir <- file.path(project_root, "powerbi", "data")
if (!dir.exists(pbi_dir)) dir.create(pbi_dir, recursive = TRUE)

customers     <- read.csv(file.path(raw_dir, "customers.csv"), stringsAsFactors = FALSE)
subscriptions <- read.csv(file.path(raw_dir, "subscriptions.csv"), stringsAsFactors = FALSE)
activity_logs <- read.csv(file.path(raw_dir, "activity_logs.csv"), stringsAsFactors = FALSE)
support_tickets <- read.csv(file.path(raw_dir, "support_tickets.csv"), stringsAsFactors = FALSE)
analysis_df   <- read.csv(file.path(project_root, "data", "cleaned", "churn_analysis_dataset.csv"),
                           stringsAsFactors = FALSE)

# ==============================================================================
# 1. DATE DIMENSION TABLE
#    Essential for time intelligence in Power BI
# ==============================================================================
cat("Creating date dimension...\n")

date_seq <- seq(as.Date("2024-01-01"), as.Date("2025-12-31"), by = "day")

dim_date <- data.frame(
  date = date_seq,
  year = as.integer(format(date_seq, "%Y")),
  quarter = paste0("Q", ceiling(as.integer(format(date_seq, "%m")) / 3)),
  year_quarter = paste0(format(date_seq, "%Y"), "-Q", ceiling(as.integer(format(date_seq, "%m")) / 3)),
  month_num = as.integer(format(date_seq, "%m")),
  month_name = format(date_seq, "%B"),
  month_short = format(date_seq, "%b"),
  year_month = format(date_seq, "%Y-%m"),
  day_of_week = format(date_seq, "%A"),
  day_of_month = as.integer(format(date_seq, "%d")),
  is_weekend = as.integer(format(date_seq, "%u") %in% c(6, 7)),
  month_sort = as.integer(format(date_seq, "%Y%m")),
  stringsAsFactors = FALSE
)

# ==============================================================================
# 2. DIMENSION: CUSTOMERS (enriched)
# ==============================================================================
cat("Creating customer dimension...\n")

dim_customers <- analysis_df %>%
  select(
    customer_id, company_name, industry, company_size, signup_date, region,
    plan_tier, monthly_revenue, subscription_status, churn_reason,
    is_churned, tenure_months
  ) %>%
  mutate(
    signup_date = as.Date(signup_date),
    churn_status = ifelse(is_churned == 1, "Churned", "Active"),
    revenue_tier = case_when(
      monthly_revenue <= 29  ~ "$29 - Basic",
      monthly_revenue <= 79  ~ "$79 - Professional",
      monthly_revenue <= 199 ~ "$199 - Enterprise"
    ),
    tenure_bucket = case_when(
      tenure_months <= 3  ~ "0-3 months",
      tenure_months <= 6  ~ "3-6 months",
      tenure_months <= 12 ~ "6-12 months",
      TRUE                ~ "12+ months"
    ),
    signup_quarter = paste0(format(signup_date, "%Y"), "-Q",
                            ceiling(as.integer(format(signup_date, "%m")) / 3))
  )

# ==============================================================================
# 3. FACT: MONTHLY ACTIVITY (with churn flag)
# ==============================================================================
cat("Creating monthly activity fact table...\n")

fact_activity <- activity_logs %>%
  mutate(month = as.Date(month)) %>%
  left_join(
    dim_customers %>% select(customer_id, plan_tier, industry, company_size,
                              churn_status, monthly_revenue),
    by = "customer_id"
  ) %>%
  mutate(
    year_month = format(month, "%Y-%m"),
    engagement_score = round(
      (logins / 50 * 25) +
      (features_used / 12 * 25) +
      (files_uploaded / 200 * 25) +
      (api_calls / 200 * 25),
    1),
    engagement_level = case_when(
      engagement_score >= 60 ~ "High",
      engagement_score >= 30 ~ "Medium",
      TRUE                   ~ "Low"
    )
  )

# ==============================================================================
# 4. FACT: SUPPORT TICKETS (enriched)
# ==============================================================================
cat("Creating support tickets fact table...\n")

fact_tickets <- support_tickets %>%
  mutate(created_date = as.Date(created_date)) %>%
  left_join(
    dim_customers %>% select(customer_id, plan_tier, industry, company_size,
                              churn_status),
    by = "customer_id"
  ) %>%
  mutate(
    year_month = format(created_date, "%Y-%m"),
    resolution_bucket = case_when(
      resolution_hours <= 4  ~ "< 4 hours",
      resolution_hours <= 12 ~ "4-12 hours",
      resolution_hours <= 24 ~ "12-24 hours",
      resolution_hours <= 48 ~ "24-48 hours",
      TRUE                   ~ "48+ hours"
    ),
    is_high_priority = as.integer(priority %in% c("high", "critical")),
    sla_met = as.integer(
      (priority == "critical" & resolution_hours <= 4) |
      (priority == "high" & resolution_hours <= 12) |
      (priority == "medium" & resolution_hours <= 24) |
      (priority == "low" & resolution_hours <= 48)
    )
  )

# ==============================================================================
# 5. SUMMARY: MONTHLY KPIs (pre-aggregated for KPI cards)
# ==============================================================================
cat("Creating monthly KPI summary...\n")

# Monthly active customers and churn
monthly_active <- activity_logs %>%
  mutate(year_month = format(as.Date(month), "%Y-%m")) %>%
  group_by(year_month) %>%
  summarise(active_customers = n_distinct(customer_id), .groups = "drop")

monthly_churned <- subscriptions %>%
  filter(status == "churned", !is.na(end_date)) %>%
  mutate(year_month = format(as.Date(end_date), "%Y-%m")) %>%
  group_by(year_month) %>%
  summarise(
    churned_customers = n_distinct(customer_id),
    churned_mrr = sum(monthly_revenue),
    .groups = "drop"
  )

monthly_new <- customers %>%
  mutate(year_month = format(as.Date(signup_date), "%Y-%m")) %>%
  group_by(year_month) %>%
  summarise(new_customers = n(), .groups = "drop")

summary_monthly <- monthly_active %>%
  left_join(monthly_churned, by = "year_month") %>%
  left_join(monthly_new, by = "year_month") %>%
  mutate(
    churned_customers = ifelse(is.na(churned_customers), 0, churned_customers),
    churned_mrr = ifelse(is.na(churned_mrr), 0, churned_mrr),
    new_customers = ifelse(is.na(new_customers), 0, new_customers),
    churn_rate_pct = round(churned_customers / active_customers * 100, 2),
    month_date = as.Date(paste0(year_month, "-01"))
  )

# ==============================================================================
# 6. SUMMARY: SEGMENT CHURN (for segmentation visuals)
# ==============================================================================
cat("Creating segment summary...\n")

summary_segment <- dim_customers %>%
  group_by(plan_tier, company_size, industry) %>%
  summarise(
    total_customers = n(),
    churned = sum(is_churned),
    retained = sum(is_churned == 0),
    churn_rate = round(mean(is_churned) * 100, 1),
    total_mrr = sum(monthly_revenue),
    lost_mrr = sum(monthly_revenue * is_churned),
    active_mrr = sum(monthly_revenue * (1 - is_churned)),
    .groups = "drop"
  )

# Plan x Size cross-tab (for matrix visual)
summary_plan_size <- dim_customers %>%
  group_by(plan_tier, company_size) %>%
  summarise(
    total_customers = n(),
    churned = sum(is_churned),
    churn_rate = round(mean(is_churned) * 100, 1),
    lost_mrr = sum(monthly_revenue * is_churned),
    avg_tenure = round(mean(tenure_months, na.rm = TRUE), 1),
    .groups = "drop"
  )

# ==============================================================================
# 7. SUMMARY: CHURN REASONS
# ==============================================================================
cat("Creating churn reasons summary...\n")

summary_churn_reasons <- dim_customers %>%
  filter(is_churned == 1, !is.na(churn_reason)) %>%
  group_by(churn_reason, plan_tier) %>%
  summarise(
    customers = n(),
    total_lost_mrr = sum(monthly_revenue),
    avg_revenue = round(mean(monthly_revenue), 0),
    .groups = "drop"
  )

# ==============================================================================
# 8. SUMMARY: BEHAVIORAL COMPARISON
# ==============================================================================
cat("Creating behavioral comparison...\n")

summary_behavioral <- analysis_df %>%
  mutate(churn_status = ifelse(is_churned == 1, "Churned", "Active")) %>%
  group_by(churn_status) %>%
  summarise(
    avg_logins = round(mean(avg_monthly_logins, na.rm = TRUE), 1),
    avg_features = round(mean(avg_features_used, na.rm = TRUE), 1),
    avg_storage_gb = round(mean(avg_storage_gb, na.rm = TRUE), 1),
    avg_files_uploaded = round(mean(avg_files_uploaded, na.rm = TRUE), 1),
    avg_api_calls = round(mean(avg_api_calls, na.rm = TRUE), 1),
    avg_tickets = round(mean(total_tickets, na.rm = TRUE), 1),
    avg_high_pri_tickets = round(mean(high_pri_tickets, na.rm = TRUE), 1),
    avg_satisfaction = round(mean(avg_satisfaction, na.rm = TRUE), 2),
    avg_tenure = round(mean(tenure_months, na.rm = TRUE), 1),
    .groups = "drop"
  )

# ==============================================================================
# 9. WRITE ALL TABLES
# ==============================================================================
cat("\nWriting Power BI data files...\n")

write.csv(dim_date, file.path(pbi_dir, "dim_date.csv"), row.names = FALSE)
write.csv(dim_customers, file.path(pbi_dir, "dim_customers.csv"), row.names = FALSE)
write.csv(fact_activity, file.path(pbi_dir, "fact_activity.csv"), row.names = FALSE)
write.csv(fact_tickets, file.path(pbi_dir, "fact_tickets.csv"), row.names = FALSE)
write.csv(summary_monthly, file.path(pbi_dir, "summary_monthly_kpis.csv"), row.names = FALSE)
write.csv(summary_segment, file.path(pbi_dir, "summary_segment_churn.csv"), row.names = FALSE)
write.csv(summary_plan_size, file.path(pbi_dir, "summary_plan_size.csv"), row.names = FALSE)
write.csv(summary_churn_reasons, file.path(pbi_dir, "summary_churn_reasons.csv"), row.names = FALSE)
write.csv(summary_behavioral, file.path(pbi_dir, "summary_behavioral.csv"), row.names = FALSE)

cat("\nPower BI export complete!\n")
cat("Files written to:", pbi_dir, "\n\n")

for (f in list.files(pbi_dir, pattern = "\\.csv$")) {
  n <- nrow(read.csv(file.path(pbi_dir, f)))
  cat(sprintf("  %-35s %s rows\n", f, formatC(n, big.mark = ",")))
}
