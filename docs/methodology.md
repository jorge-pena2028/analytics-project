# Methodology

## Analytical Approach

This analysis follows a structured framework to investigate customer churn at CloudSync:

1. **Data Quality Validation** — SQL-based checks for nulls, orphans, duplicates, and business rule violations
2. **Exploratory Data Analysis** — Distribution analysis, correlation mapping, and summary statistics
3. **Segment-Level Churn Analysis** — Churn rates by plan tier, industry, company size, and cross-tabulations
4. **Behavioral Signal Analysis** — Comparison of engagement metrics between churned and retained customers
5. **Statistical Hypothesis Testing** — Chi-square tests and t-tests to validate observed differences
6. **Predictive Modeling** — Logistic regression to quantify churn risk factors

---

## Statistical Methods

### Chi-Square Test of Independence
Used to test whether churn is statistically associated with categorical variables (plan tier, industry, company size). A p-value < 0.05 indicates a significant relationship.

### Two-Sample Welch's T-Test
Compares mean values of continuous metrics (logins, features, tickets) between churned and retained groups. Welch's variant does not assume equal variances.

### Logistic Regression
Models the probability of churn as a function of customer attributes and behavioral metrics:

```
P(churn) = logit(plan_tier + company_size + avg_monthly_logins +
                  avg_features_used + total_tickets + high_pri_tickets +
                  ticket_intensity + tenure_months)
```

**Interpretation:**
- **Odds Ratio > 1**: Variable increases churn probability
- **Odds Ratio < 1**: Variable decreases churn probability
- **McFadden's Pseudo R-squared**: Measures model fit (>0.2 is considered good; >0.4 is excellent)

---

## Data Generation

Synthetic data was generated with embedded churn signals to simulate realistic business patterns:

- **Plan tier affects churn**: Basic (8% base monthly churn) > Professional (5%) > Enterprise (3%)
- **Industry modifiers**: Healthcare (0.6x) and Finance (0.7x) have lower churn due to switching costs; Retail (1.2x) has higher churn
- **Company size modifiers**: Small (1.3x) > Medium (1.0x) > Large (0.7x)
- **Behavioral decay**: Churned customers show declining engagement in the 3-4 months before churn
- **Support correlation**: Churned customers generate more tickets, especially high-priority ones, and rate satisfaction lower

All data uses `set.seed(42)` for full reproducibility.

---

## Tools

| Tool | Purpose |
|------|---------|
| **R 4.5** | Data generation, cleaning, analysis, and visualization |
| **SQLite** | Relational data storage and SQL query development |
| **RSQLite / DBI** | R-SQLite interface |
| **dplyr / tidyr** | Data manipulation |
| **ggplot2** | Publication-quality visualizations |
| **broom** | Tidy model output |
