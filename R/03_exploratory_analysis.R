# ==============================================================================
# 03_exploratory_analysis.R
# Exploratory Data Analysis: distributions, correlations, and summary stats
# ==============================================================================

library(dplyr)
library(ggplot2)
library(tidyr)

# --- Load Data ---
project_root <- normalizePath(file.path(dirname(getwd()), "."), winslash = "/")
if (!file.exists(file.path(project_root, "data", "cleaned", "churn_analysis_dataset.csv"))) {
  project_root <- normalizePath(".", winslash = "/")
}

df <- read.csv(file.path(project_root, "data", "cleaned", "churn_analysis_dataset.csv"),
               stringsAsFactors = FALSE)

df <- df %>%
  mutate(
    is_churned = factor(is_churned, levels = c(0, 1), labels = c("Retained", "Churned")),
    plan_tier = factor(plan_tier, levels = c("Basic", "Professional", "Enterprise")),
    company_size = factor(company_size,
      levels = c("Small (1-10)", "Medium (11-50)", "Large (51-200)"))
  )

fig_dir <- file.path(project_root, "output", "figures")
if (!dir.exists(fig_dir)) dir.create(fig_dir, recursive = TRUE)

# Custom theme for consistent styling
theme_cloudsync <- function() {
  theme_minimal(base_size = 13) +
  theme(
    plot.title = element_text(face = "bold", size = 15, hjust = 0),
    plot.subtitle = element_text(color = "grey40", size = 11),
    panel.grid.minor = element_blank(),
    legend.position = "bottom",
    strip.text = element_text(face = "bold")
  )
}

colors_churn <- c("Retained" = "#2196F3", "Churned" = "#F44336")

# ==============================================================================
# 1. Overall Summary Statistics
# ==============================================================================
cat("=== Summary Statistics ===\n\n")

cat("--- Categorical Variables ---\n")
cat("\nPlan Tier:\n")
print(table(df$plan_tier, df$is_churned))
cat("\nIndustry:\n")
print(table(df$industry, df$is_churned))
cat("\nCompany Size:\n")
print(table(df$company_size, df$is_churned))

cat("\n--- Numeric Variables (by Churn Status) ---\n")
numeric_summary <- df %>%
  group_by(is_churned) %>%
  summarise(
    avg_logins = round(mean(avg_monthly_logins, na.rm = TRUE), 1),
    avg_features = round(mean(avg_features_used, na.rm = TRUE), 1),
    avg_storage = round(mean(avg_storage_gb, na.rm = TRUE), 1),
    avg_tickets = round(mean(total_tickets, na.rm = TRUE), 1),
    avg_satisfaction = round(mean(avg_satisfaction, na.rm = TRUE), 2),
    avg_tenure = round(mean(tenure_months, na.rm = TRUE), 1),
    .groups = "drop"
  )
print(as.data.frame(numeric_summary))

# ==============================================================================
# 2. Distribution Plots
# ==============================================================================

# Login distribution by churn status
p1 <- ggplot(df, aes(x = avg_monthly_logins, fill = is_churned)) +
  geom_histogram(bins = 30, alpha = 0.7, position = "identity") +
  scale_fill_manual(values = colors_churn) +
  labs(
    title = "Distribution of Average Monthly Logins",
    subtitle = "Churned customers show significantly lower login frequency",
    x = "Average Monthly Logins", y = "Count", fill = ""
  ) +
  theme_cloudsync()

ggsave(file.path(fig_dir, "eda_login_distribution.png"), p1,
       width = 8, height = 5, dpi = 150, bg = "white")

# Feature usage boxplot
p2 <- ggplot(df, aes(x = is_churned, y = avg_features_used, fill = is_churned)) +
  geom_boxplot(alpha = 0.7, outlier.alpha = 0.3) +
  scale_fill_manual(values = colors_churn) +
  labs(
    title = "Feature Adoption by Churn Status",
    subtitle = "Customers using fewer features are more likely to churn",
    x = "", y = "Average Features Used (out of 12)", fill = ""
  ) +
  theme_cloudsync()

ggsave(file.path(fig_dir, "eda_features_boxplot.png"), p2,
       width = 7, height = 5, dpi = 150, bg = "white")

# Tenure distribution
p3 <- ggplot(df, aes(x = tenure_months, fill = is_churned)) +
  geom_histogram(bins = 25, alpha = 0.7, position = "identity") +
  scale_fill_manual(values = colors_churn) +
  labs(
    title = "Customer Tenure Distribution",
    subtitle = "Most churn occurs within the first 6-12 months",
    x = "Tenure (Months)", y = "Count", fill = ""
  ) +
  theme_cloudsync()

ggsave(file.path(fig_dir, "eda_tenure_distribution.png"), p3,
       width = 8, height = 5, dpi = 150, bg = "white")

# Support tickets vs churn
p4 <- ggplot(df, aes(x = is_churned, y = total_tickets, fill = is_churned)) +
  geom_boxplot(alpha = 0.7, outlier.alpha = 0.3) +
  scale_fill_manual(values = colors_churn) +
  labs(
    title = "Support Ticket Volume by Churn Status",
    subtitle = "Churned customers submit more support tickets on average",
    x = "", y = "Total Support Tickets", fill = ""
  ) +
  theme_cloudsync()

ggsave(file.path(fig_dir, "eda_tickets_boxplot.png"), p4,
       width = 7, height = 5, dpi = 150, bg = "white")

# Correlation matrix of numeric features
numeric_cols <- df %>%
  select(avg_monthly_logins, avg_storage_gb, avg_files_uploaded,
         avg_api_calls, avg_features_used, total_tickets,
         high_pri_tickets, tenure_months, monthly_revenue) %>%
  drop_na()

cor_matrix <- cor(numeric_cols)

# Simple correlation heatmap using ggplot
cor_long <- as.data.frame(as.table(cor_matrix))
names(cor_long) <- c("Var1", "Var2", "Correlation")

p5 <- ggplot(cor_long, aes(x = Var1, y = Var2, fill = Correlation)) +
  geom_tile(color = "white") +
  geom_text(aes(label = round(Correlation, 2)), size = 2.8) +
  scale_fill_gradient2(low = "#F44336", mid = "white", high = "#2196F3",
                       midpoint = 0, limits = c(-1, 1)) +
  labs(title = "Correlation Matrix of Key Metrics") +
  theme_cloudsync() +
  theme(axis.text.x = element_text(angle = 45, hjust = 1),
        axis.title = element_blank())

ggsave(file.path(fig_dir, "eda_correlation_matrix.png"), p5,
       width = 9, height = 7, dpi = 150, bg = "white")

cat("\nEDA complete. Figures saved to", fig_dir, "\n")
