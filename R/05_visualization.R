# ==============================================================================
# 05_visualization.R
# Publication-quality charts for README and executive summary
# ==============================================================================

library(dplyr)
library(ggplot2)
library(tidyr)
library(scales)

# --- Load Data ---
project_root <- normalizePath(file.path(dirname(getwd()), "."), winslash = "/")
if (!file.exists(file.path(project_root, "data", "cleaned", "analysis_results.RData"))) {
  project_root <- normalizePath(".", winslash = "/")
}

load(file.path(project_root, "data", "cleaned", "analysis_results.RData"))

df <- read.csv(file.path(project_root, "data", "cleaned", "churn_analysis_dataset.csv"),
               stringsAsFactors = FALSE) %>%
  mutate(
    is_churned = factor(is_churned, levels = c(0, 1), labels = c("Retained", "Churned")),
    plan_tier = factor(plan_tier, levels = c("Basic", "Professional", "Enterprise")),
    company_size = factor(company_size,
      levels = c("Small (1-10)", "Medium (11-50)", "Large (51-200)"))
  )

fig_dir <- file.path(project_root, "output", "figures")
if (!dir.exists(fig_dir)) dir.create(fig_dir, recursive = TRUE)

# --- Theme ---
theme_cloudsync <- function() {
  theme_minimal(base_size = 13) +
  theme(
    plot.title = element_text(face = "bold", size = 15, hjust = 0),
    plot.subtitle = element_text(color = "grey40", size = 11, margin = margin(b = 10)),
    plot.caption = element_text(color = "grey60", size = 9),
    panel.grid.minor = element_blank(),
    legend.position = "bottom",
    strip.text = element_text(face = "bold")
  )
}

blue <- "#2196F3"
red  <- "#F44336"
colors_churn <- c("Retained" = blue, "Churned" = red)
colors_plan  <- c("Basic" = "#FF9800", "Professional" = "#2196F3", "Enterprise" = "#4CAF50")

# ==============================================================================
# 1. Monthly Churn Rate Trend
# ==============================================================================
monthly_churn$month_date <- as.Date(paste0(monthly_churn$month, "-01"))

p1 <- ggplot(monthly_churn, aes(x = month_date, y = churn_rate_pct)) +
  geom_line(color = red, linewidth = 1.2) +
  geom_point(color = red, size = 2.5) +
  geom_hline(yintercept = mean(monthly_churn$churn_rate_pct),
             linetype = "dashed", color = "grey50") +
  annotate("text", x = max(monthly_churn$month_date), y = mean(monthly_churn$churn_rate_pct),
           label = paste0("Avg: ", round(mean(monthly_churn$churn_rate_pct), 1), "%"),
           hjust = 1.1, vjust = -0.8, color = "grey50", size = 3.5) +
  scale_x_date(date_labels = "%b %Y", date_breaks = "2 months") +
  scale_y_continuous(labels = function(x) paste0(x, "%")) +
  labs(
    title = "Monthly Customer Churn Rate",
    subtitle = "CloudSync experiences consistent churn averaging ~5-7% monthly",
    x = "", y = "Churn Rate",
    caption = "Dashed line = period average"
  ) +
  theme_cloudsync() +
  theme(axis.text.x = element_text(angle = 45, hjust = 1))

ggsave(file.path(fig_dir, "churn_trend.png"), p1,
       width = 10, height = 5.5, dpi = 150, bg = "white")

# ==============================================================================
# 2. Churn Rate by Segment (Plan x Company Size)
# ==============================================================================
p2 <- ggplot(cross_tab, aes(x = company_size, y = churn_rate, fill = plan_tier)) +
  geom_col(position = "dodge", width = 0.7, alpha = 0.85) +
  geom_text(aes(label = paste0(churn_rate, "%")),
            position = position_dodge(width = 0.7), vjust = -0.5, size = 3.2) +
  scale_fill_manual(values = colors_plan) +
  scale_y_continuous(labels = function(x) paste0(x, "%"), expand = expansion(mult = c(0, 0.15))) +
  labs(
    title = "Churn Rate by Plan Tier and Company Size",
    subtitle = "Small companies on the Basic plan are the highest-risk segment",
    x = "", y = "Churn Rate", fill = "Plan Tier"
  ) +
  theme_cloudsync()

ggsave(file.path(fig_dir, "churn_by_segment.png"), p2,
       width = 10, height = 6, dpi = 150, bg = "white")

# ==============================================================================
# 3. Revenue Impact — Lost MRR by Churn Reason
# ==============================================================================
reason_impact_sorted <- reason_impact %>%
  mutate(churn_reason = reorder(churn_reason, total_lost_mrr))

p3 <- ggplot(reason_impact_sorted, aes(x = churn_reason, y = total_lost_mrr)) +
  geom_col(fill = red, alpha = 0.8, width = 0.6) +
  geom_text(aes(label = paste0("$", formatC(total_lost_mrr, format = "d", big.mark = ","))),
            hjust = -0.1, size = 3.5) +
  coord_flip() +
  scale_y_continuous(labels = dollar_format(), expand = expansion(mult = c(0, 0.2))) +
  labs(
    title = "Revenue Lost by Churn Reason",
    subtitle = "Price sensitivity is the leading driver of revenue loss",
    x = "", y = "Total Lost MRR",
    caption = "MRR = Monthly Recurring Revenue"
  ) +
  theme_cloudsync()

ggsave(file.path(fig_dir, "revenue_impact.png"), p3,
       width = 9, height = 5, dpi = 150, bg = "white")

# ==============================================================================
# 4. Behavioral Heatmap — Churned vs. Retained
# ==============================================================================
behavioral <- df %>%
  group_by(is_churned) %>%
  summarise(
    `Avg Logins` = mean(avg_monthly_logins, na.rm = TRUE),
    `Avg Features` = mean(avg_features_used, na.rm = TRUE),
    `Avg Storage (GB)` = mean(avg_storage_gb, na.rm = TRUE),
    `Avg Files Uploaded` = mean(avg_files_uploaded, na.rm = TRUE),
    `Avg API Calls` = mean(avg_api_calls, na.rm = TRUE),
    `Avg Tickets` = mean(total_tickets, na.rm = TRUE),
    `High-Priority Tickets` = mean(high_pri_tickets, na.rm = TRUE),
    .groups = "drop"
  )

# Normalize for heatmap (scale 0-1 per metric)
behavioral_long <- behavioral %>%
  pivot_longer(-is_churned, names_to = "Metric", values_to = "Value") %>%
  group_by(Metric) %>%
  mutate(Normalized = (Value - min(Value)) / (max(Value) - min(Value) + 0.001)) %>%
  ungroup()

p4 <- ggplot(behavioral_long, aes(x = is_churned, y = Metric, fill = Normalized)) +
  geom_tile(color = "white", linewidth = 1.5) +
  geom_text(aes(label = round(Value, 1)), size = 4, fontface = "bold") +
  scale_fill_gradient2(low = red, mid = "white", high = blue,
                       midpoint = 0.5, guide = "none") +
  labs(
    title = "Behavioral Comparison: Churned vs. Retained",
    subtitle = "Churned customers show lower engagement and higher support needs",
    x = "", y = ""
  ) +
  theme_cloudsync() +
  theme(panel.grid = element_blank())

ggsave(file.path(fig_dir, "behavioral_heatmap.png"), p4,
       width = 8, height = 6, dpi = 150, bg = "white")

# ==============================================================================
# 5. Churn Rate by Industry
# ==============================================================================
churn_by_industry <- churn_by_industry %>%
  mutate(industry = reorder(industry, churn_rate))

p5 <- ggplot(churn_by_industry, aes(x = industry, y = churn_rate)) +
  geom_col(fill = blue, alpha = 0.8, width = 0.6) +
  geom_text(aes(label = paste0(churn_rate, "%")), hjust = -0.2, size = 3.5) +
  geom_hline(yintercept = mean(churn_by_industry$churn_rate),
             linetype = "dashed", color = "grey50") +
  coord_flip() +
  scale_y_continuous(labels = function(x) paste0(x, "%"), expand = expansion(mult = c(0, 0.2))) +
  labs(
    title = "Churn Rate by Industry",
    subtitle = "Retail and Technology sectors show the highest churn rates",
    x = "", y = "Churn Rate",
    caption = "Dashed line = overall average"
  ) +
  theme_cloudsync()

ggsave(file.path(fig_dir, "churn_by_industry.png"), p5,
       width = 9, height = 5, dpi = 150, bg = "white")

# ==============================================================================
# 6. CLV by Plan Tier
# ==============================================================================
p6 <- ggplot(clv, aes(x = plan_tier, y = estimated_clv, fill = plan_tier)) +
  geom_col(alpha = 0.85, width = 0.6) +
  geom_text(aes(label = paste0("$", formatC(estimated_clv, format = "d", big.mark = ","))),
            vjust = -0.5, size = 4, fontface = "bold") +
  scale_fill_manual(values = colors_plan) +
  scale_y_continuous(labels = dollar_format(), expand = expansion(mult = c(0, 0.15))) +
  labs(
    title = "Estimated Customer Lifetime Value by Plan",
    subtitle = "Enterprise customers generate 10x+ the lifetime value of Basic tier",
    x = "", y = "Estimated CLV", fill = ""
  ) +
  theme_cloudsync()

ggsave(file.path(fig_dir, "clv_by_plan.png"), p6,
       width = 8, height = 5, dpi = 150, bg = "white")

cat("All visualizations saved to", fig_dir, "\n")
