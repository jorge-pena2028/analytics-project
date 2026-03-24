# ==============================================================================
# 04_churn_analysis.R
# Core churn analysis: KPIs, segmentation, revenue impact
# ==============================================================================

library(DBI)
library(RSQLite)
library(dplyr)
library(tidyr)

# --- Load Data ---
project_root <- normalizePath(file.path(dirname(getwd()), "."), winslash = "/")
if (!file.exists(file.path(project_root, "data", "cloudsync.db"))) {
  project_root <- normalizePath(".", winslash = "/")
}

df <- read.csv(file.path(project_root, "data", "cleaned", "churn_analysis_dataset.csv"),
               stringsAsFactors = FALSE) %>%
  mutate(
    plan_tier = factor(plan_tier, levels = c("Basic", "Professional", "Enterprise")),
    company_size = factor(company_size,
      levels = c("Small (1-10)", "Medium (11-50)", "Large (51-200)")),
    is_churned_flag = is_churned
  )

con <- dbConnect(SQLite(), file.path(project_root, "data", "cloudsync.db"))

# ==============================================================================
# 1. Monthly Churn Rate Trend
# ==============================================================================
cat("=== Monthly Churn Rate ===\n")

monthly_churn <- dbGetQuery(con, "
  WITH monthly_churn AS (
      SELECT strftime('%Y-%m', end_date) AS churn_month,
             COUNT(DISTINCT customer_id) AS churned
      FROM subscriptions WHERE status = 'churned'
      GROUP BY strftime('%Y-%m', end_date)
  ),
  monthly_active AS (
      SELECT strftime('%Y-%m', month) AS month,
             COUNT(DISTINCT customer_id) AS active
      FROM activity_logs
      GROUP BY strftime('%Y-%m', month)
  )
  SELECT a.month, a.active AS active_customers,
         COALESCE(c.churned, 0) AS churned_customers,
         ROUND(COALESCE(c.churned, 0) * 100.0 / a.active, 2) AS churn_rate_pct
  FROM monthly_active a
  LEFT JOIN monthly_churn c ON a.month = c.churn_month
  ORDER BY a.month
")

print(monthly_churn)

# ==============================================================================
# 2. Churn by Segment
# ==============================================================================
cat("\n=== Churn by Plan Tier ===\n")

churn_by_plan <- df %>%
  group_by(plan_tier) %>%
  summarise(
    total = n(),
    churned = sum(is_churned_flag),
    churn_rate = round(mean(is_churned_flag) * 100, 1),
    lost_mrr = sum(monthly_revenue * is_churned_flag),
    .groups = "drop"
  )
print(as.data.frame(churn_by_plan))

cat("\n=== Churn by Industry ===\n")

churn_by_industry <- df %>%
  group_by(industry) %>%
  summarise(
    total = n(),
    churned = sum(is_churned_flag),
    churn_rate = round(mean(is_churned_flag) * 100, 1),
    .groups = "drop"
  ) %>%
  arrange(desc(churn_rate))
print(as.data.frame(churn_by_industry))

cat("\n=== Churn by Company Size ===\n")

churn_by_size <- df %>%
  group_by(company_size) %>%
  summarise(
    total = n(),
    churned = sum(is_churned_flag),
    churn_rate = round(mean(is_churned_flag) * 100, 1),
    .groups = "drop"
  )
print(as.data.frame(churn_by_size))

# ==============================================================================
# 3. Cross-Tabulation: Plan x Size (highest risk combos)
# ==============================================================================
cat("\n=== Highest Risk Segments (Plan x Size) ===\n")

cross_tab <- df %>%
  group_by(plan_tier, company_size) %>%
  summarise(
    customers = n(),
    churned = sum(is_churned_flag),
    churn_rate = round(mean(is_churned_flag) * 100, 1),
    at_risk_mrr = sum(monthly_revenue * (1 - is_churned_flag)),
    .groups = "drop"
  ) %>%
  arrange(desc(churn_rate))
print(as.data.frame(cross_tab))

# ==============================================================================
# 4. Revenue Impact Analysis
# ==============================================================================
cat("\n=== Revenue Impact ===\n")

revenue_impact <- df %>%
  summarise(
    active_mrr = sum(monthly_revenue * (1 - is_churned_flag)),
    lost_mrr = sum(monthly_revenue * is_churned_flag),
    total_mrr_potential = sum(monthly_revenue),
    pct_revenue_lost = round(lost_mrr / total_mrr_potential * 100, 1)
  )
print(as.data.frame(revenue_impact))

cat("\n=== Lost MRR by Churn Reason ===\n")

reason_impact <- df %>%
  filter(is_churned_flag == 1, !is.na(churn_reason)) %>%
  group_by(churn_reason) %>%
  summarise(
    customers = n(),
    total_lost_mrr = sum(monthly_revenue),
    avg_revenue = round(mean(monthly_revenue), 0),
    .groups = "drop"
  ) %>%
  arrange(desc(total_lost_mrr))
print(as.data.frame(reason_impact))

# ==============================================================================
# 5. Customer Lifetime Value by Segment
# ==============================================================================
cat("\n=== CLV by Plan Tier ===\n")

clv <- df %>%
  group_by(plan_tier) %>%
  summarise(
    avg_monthly_rev = round(mean(monthly_revenue), 0),
    avg_tenure = round(mean(tenure_months, na.rm = TRUE), 1),
    estimated_clv = round(mean(monthly_revenue) * mean(tenure_months, na.rm = TRUE), 0),
    .groups = "drop"
  )
print(as.data.frame(clv))

# Save key results for visualization script
save(monthly_churn, churn_by_plan, churn_by_industry, churn_by_size,
     cross_tab, revenue_impact, reason_impact, clv,
     file = file.path(project_root, "data", "cleaned", "analysis_results.RData"))

dbDisconnect(con)
cat("\nChurn analysis complete. Results saved.\n")
