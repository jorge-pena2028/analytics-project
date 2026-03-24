# ==============================================================================
# 06_statistical_tests.R
# Hypothesis testing and logistic regression for churn prediction
# ==============================================================================

library(dplyr)
library(tidyr)
library(ggplot2)
library(broom)

# --- Load Data ---
project_root <- normalizePath(file.path(dirname(getwd()), "."), winslash = "/")
if (!file.exists(file.path(project_root, "data", "cleaned", "churn_analysis_dataset.csv"))) {
  project_root <- normalizePath(".", winslash = "/")
}

df <- read.csv(file.path(project_root, "data", "cleaned", "churn_analysis_dataset.csv"),
               stringsAsFactors = FALSE) %>%
  mutate(
    plan_tier = factor(plan_tier, levels = c("Basic", "Professional", "Enterprise")),
    company_size = factor(company_size,
      levels = c("Small (1-10)", "Medium (11-50)", "Large (51-200)")),
    industry = as.factor(industry)
  )

fig_dir <- file.path(project_root, "output", "figures")

theme_cloudsync <- function() {
  theme_minimal(base_size = 13) +
  theme(
    plot.title = element_text(face = "bold", size = 15, hjust = 0),
    plot.subtitle = element_text(color = "grey40", size = 11, margin = margin(b = 10)),
    panel.grid.minor = element_blank(),
    legend.position = "bottom"
  )
}

# ==============================================================================
# 1. Chi-Square Tests of Independence
# ==============================================================================
cat("=== Chi-Square Tests ===\n\n")

# Churn vs Plan Tier
chi_plan <- chisq.test(table(df$is_churned, df$plan_tier))
cat("Churn vs. Plan Tier:\n")
cat("  X-squared =", round(chi_plan$statistic, 2),
    " df =", chi_plan$parameter,
    " p-value =", format.pval(chi_plan$p.value, digits = 4), "\n")
cat("  Interpretation:", ifelse(chi_plan$p.value < 0.05,
    "Statistically significant relationship", "No significant relationship"), "\n\n")

# Churn vs Industry
chi_industry <- chisq.test(table(df$is_churned, df$industry))
cat("Churn vs. Industry:\n")
cat("  X-squared =", round(chi_industry$statistic, 2),
    " df =", chi_industry$parameter,
    " p-value =", format.pval(chi_industry$p.value, digits = 4), "\n")
cat("  Interpretation:", ifelse(chi_industry$p.value < 0.05,
    "Statistically significant relationship", "No significant relationship"), "\n\n")

# Churn vs Company Size
chi_size <- chisq.test(table(df$is_churned, df$company_size))
cat("Churn vs. Company Size:\n")
cat("  X-squared =", round(chi_size$statistic, 2),
    " df =", chi_size$parameter,
    " p-value =", format.pval(chi_size$p.value, digits = 4), "\n")
cat("  Interpretation:", ifelse(chi_size$p.value < 0.05,
    "Statistically significant relationship", "No significant relationship"), "\n\n")

# ==============================================================================
# 2. Two-Sample T-Tests
# ==============================================================================
cat("=== T-Tests: Churned vs. Retained ===\n\n")

run_ttest <- function(var_name) {
  churned <- df[[var_name]][df$is_churned == 1]
  retained <- df[[var_name]][df$is_churned == 0]
  churned <- churned[!is.na(churned)]
  retained <- retained[!is.na(retained)]

  if (length(churned) < 2 || length(retained) < 2) {
    cat(var_name, ": insufficient data\n")
    return(NULL)
  }

  result <- t.test(churned, retained)
  cat(sprintf("%-25s Churned mean: %6.1f | Retained mean: %6.1f | p-value: %s | %s\n",
              var_name,
              mean(churned), mean(retained),
              format.pval(result$p.value, digits = 3),
              ifelse(result$p.value < 0.05, "***", "n.s.")))
  return(result)
}

t_logins   <- run_ttest("avg_monthly_logins")
t_features <- run_ttest("avg_features_used")
t_storage  <- run_ttest("avg_storage_gb")
t_tickets  <- run_ttest("total_tickets")
t_highpri  <- run_ttest("high_pri_tickets")
t_tenure   <- run_ttest("tenure_months")

# ==============================================================================
# 3. Logistic Regression
# ==============================================================================
cat("\n=== Logistic Regression ===\n\n")

# Prepare data (remove rows with NA in predictors)
model_df <- df %>%
  select(is_churned, plan_tier, company_size, avg_monthly_logins,
         avg_features_used, total_tickets, high_pri_tickets,
         ticket_intensity, tenure_months, monthly_revenue) %>%
  drop_na()

cat("Model dataset:", nrow(model_df), "observations\n\n")

# Fit logistic regression
model <- glm(is_churned ~ plan_tier + company_size + avg_monthly_logins +
               avg_features_used + total_tickets + high_pri_tickets +
               ticket_intensity + tenure_months,
             data = model_df, family = binomial)

cat("--- Model Summary ---\n")
print(summary(model))

# Odds ratios with confidence intervals
cat("\n--- Odds Ratios ---\n")
odds_ratios <- tidy(model, conf.int = TRUE, exponentiate = TRUE) %>%
  filter(term != "(Intercept)") %>%
  mutate(
    significance = case_when(
      p.value < 0.001 ~ "***",
      p.value < 0.01  ~ "**",
      p.value < 0.05  ~ "*",
      TRUE             ~ ""
    )
  ) %>%
  select(term, estimate, conf.low, conf.high, p.value, significance) %>%
  arrange(desc(abs(log(estimate))))

print(as.data.frame(odds_ratios))

# Pseudo R-squared (McFadden)
null_model <- glm(is_churned ~ 1, data = model_df, family = binomial)
pseudo_r2 <- 1 - (logLik(model) / logLik(null_model))
cat("\nMcFadden's Pseudo R-squared:", round(as.numeric(pseudo_r2), 4), "\n")

# ==============================================================================
# 4. Odds Ratio Visualization
# ==============================================================================

# Clean up term names for display
odds_plot_data <- odds_ratios %>%
  mutate(
    term_clean = case_when(
      term == "plan_tierProfessional"     ~ "Professional Plan (vs Basic)",
      term == "plan_tierEnterprise"       ~ "Enterprise Plan (vs Basic)",
      term == "company_sizeMedium (11-50)" ~ "Medium Company (vs Small)",
      term == "company_sizeLarge (51-200)" ~ "Large Company (vs Small)",
      term == "avg_monthly_logins"        ~ "Avg Monthly Logins",
      term == "avg_features_used"         ~ "Avg Features Used",
      term == "total_tickets"             ~ "Total Support Tickets",
      term == "high_pri_tickets"          ~ "High-Priority Tickets",
      term == "ticket_intensity"          ~ "Ticket Intensity",
      term == "tenure_months"             ~ "Tenure (Months)",
      TRUE                                ~ term
    ),
    direction = ifelse(estimate > 1, "Increases Churn", "Decreases Churn"),
    term_clean = reorder(term_clean, estimate)
  )

p_odds <- ggplot(odds_plot_data, aes(x = estimate, y = term_clean, color = direction)) +
  geom_vline(xintercept = 1, linetype = "dashed", color = "grey50") +
  geom_point(size = 3.5) +
  geom_errorbarh(aes(xmin = conf.low, xmax = conf.high), height = 0.25, linewidth = 0.8) +
  scale_x_log10(labels = function(x) ifelse(x >= 1, paste0(round(x, 1), "x"), paste0(round(x, 2), "x"))) +
  scale_color_manual(values = c("Increases Churn" = "#F44336", "Decreases Churn" = "#2196F3")) +
  labs(
    title = "Logistic Regression: Odds Ratios for Churn",
    subtitle = "Log scale: values >1x increase churn probability; <1x decrease it",
    x = "Odds Ratio (95% CI, log scale)", y = "", color = "",
    caption = "Reference categories: Basic plan, Small company"
  ) +
  theme_cloudsync()

ggsave(file.path(fig_dir, "logistic_regression_coefs.png"), p_odds,
       width = 10, height = 6, dpi = 150, bg = "white")

# Save model results for documentation
save(chi_plan, chi_industry, chi_size, model, odds_ratios, pseudo_r2,
     file = file.path(project_root, "data", "cleaned", "statistical_results.RData"))

cat("\nStatistical analysis complete. Results saved.\n")
