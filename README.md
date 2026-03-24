# Reducing Customer Churn at CloudSync
### A Data-Driven Retention Strategy Using SQL and R

A B2B SaaS company is losing customers faster than expected. This project analyzes 2,000 customer accounts across 24 months to identify **who** is churning, **why** they leave, and **what** the Customer Success team should do about it. The analysis combines SQL-based data modeling with R statistical analysis to deliver actionable, revenue-backed recommendations.

---

## Key Findings

- **Small businesses on the Basic plan churn at 62.5%** — nearly 2x the company average, making them the highest-risk segment
- **Engagement decline starts 3-4 months before churn** — login frequency drops 43% and feature usage falls to 4.4/12 features
- **Each additional high-priority support ticket increases churn odds by 2.4x** — churned customers average 2.7 high-priority tickets vs. 1.1 for retained
- **$60,257/month in revenue is lost to churn**, with "competitor" and "poor support" driving more revenue loss than "price" despite fewer occurrences

---

## Dashboard Preview

### Monthly Churn Trend
![Monthly Churn Rate](output/figures/churn_trend.png)

### Churn Rate by Segment
![Churn by Segment](output/figures/churn_by_segment.png)

### Behavioral Comparison: Churned vs. Retained
![Behavioral Heatmap](output/figures/behavioral_heatmap.png)

### Revenue Lost by Churn Reason
![Revenue Impact](output/figures/revenue_impact.png)

### Logistic Regression: Churn Risk Factors
![Logistic Regression](output/figures/logistic_regression_coefs.png)

---

## Recommendations

1. **Implement an early warning system** — Trigger alerts when logins drop >40% over 2 months, feature usage falls below 4/month, or 2+ high-priority tickets occur in 30 days. *Projected recovery: ~$3,600/month MRR.*

2. **Redesign Basic-tier onboarding** — Guided feature adoption sequence at Day 30/60 to help small businesses reach the product's value threshold before they churn.

3. **Upgrade support for high-value accounts** — Dedicated support with <4 hour resolution targets for Professional/Enterprise customers, where "poor support" drives disproportionate revenue loss.

4. **Review pricing for small businesses** — The Basic plan may not deliver enough value at $29/month. Consider a starter tier or better feature bundling.

See the full [Executive Summary](output/executive_summary.md) for details.

---

## Project Structure

```
analytics-portfolio/
|-- data/
|   |-- raw/                    # Synthetic source data (4 CSV files)
|   |-- cleaned/                # Analysis-ready dataset
|   |-- cloudsync.db            # SQLite database
|
|-- sql/
|   |-- 01_create_schema.sql    # Table definitions with constraints
|   |-- 02_load_data.sql        # Data loading reference
|   |-- 03_data_quality_checks.sql  # Validation queries
|   |-- 04_kpi_queries.sql      # MRR, churn rate, CLV, ARPA
|   |-- 05_churn_segmentation.sql   # Segment-level analysis
|   |-- 06_behavioral_signals.sql   # Usage patterns vs. churn
|
|-- R/
|   |-- 00_generate_synthetic_data.R  # Reproducible data generation
|   |-- 01_setup_database.R     # CSV -> SQLite pipeline
|   |-- 02_data_cleaning.R      # Joins, feature engineering
|   |-- 03_exploratory_analysis.R   # EDA and distributions
|   |-- 04_churn_analysis.R     # KPIs and segmentation
|   |-- 05_visualization.R      # Publication-quality charts
|   |-- 06_statistical_tests.R  # Hypothesis tests + logistic regression
|
|-- output/
|   |-- figures/                # All charts (PNG)
|   |-- executive_summary.md    # Business recommendations
|
|-- docs/
|   |-- data_dictionary.md      # Column-level documentation
|   |-- methodology.md          # Statistical methods explained
```

---

## SQL Highlights

The SQL portfolio demonstrates data modeling, quality assurance, and business metric calculation. Here's the monthly churn rate query:

```sql
WITH monthly_churn AS (
    SELECT strftime('%Y-%m', end_date) AS churn_month,
           COUNT(DISTINCT customer_id) AS churned_customers
    FROM subscriptions
    WHERE status = 'churned'
    GROUP BY strftime('%Y-%m', end_date)
),
monthly_active AS (
    SELECT strftime('%Y-%m', month) AS active_month,
           COUNT(DISTINCT customer_id) AS active_customers
    FROM activity_logs
    GROUP BY strftime('%Y-%m', month)
)
SELECT a.active_month AS month,
       a.active_customers,
       COALESCE(c.churned_customers, 0) AS churned_customers,
       ROUND(COALESCE(c.churned_customers, 0) * 100.0 / a.active_customers, 2)
           AS churn_rate_pct
FROM monthly_active a
LEFT JOIN monthly_churn c ON a.active_month = c.churn_month
ORDER BY a.active_month;
```

See all 6 SQL files in the [`sql/`](sql/) directory.

---

## Methodology

- **Data**: 2,000 synthetic customers, 2,472 subscription events, 17,405 activity records, 8,458 support tickets
- **SQL**: SQLite for relational data modeling, quality checks, and KPI calculations (MRR, CLV, ARPA, churn rate)
- **R**: dplyr/tidyr for data wrangling, ggplot2 for visualization, logistic regression for churn risk modeling
- **Statistical tests**: Chi-square tests (all p < 0.001), Welch's t-tests, logistic regression (McFadden R² = 0.74)

See [methodology.md](docs/methodology.md) for full details.

---

## How to Reproduce

**Prerequisites:** R 4.x with packages: `dplyr`, `tidyr`, `ggplot2`, `RSQLite`, `DBI`, `broom`, `scales`

```bash
# Clone the repo
git clone https://github.com/YOUR_USERNAME/analytics-portfolio.git
cd analytics-portfolio

# Run the full pipeline in order
Rscript R/00_generate_synthetic_data.R
Rscript R/01_setup_database.R
Rscript R/02_data_cleaning.R
Rscript R/03_exploratory_analysis.R
Rscript R/04_churn_analysis.R
Rscript R/05_visualization.R
Rscript R/06_statistical_tests.R
```

All outputs regenerate deterministically from `set.seed(42)`.

---

## Tools Used

**SQL** (SQLite) | **R** (dplyr, tidyr, ggplot2, RSQLite, broom) | **Git/GitHub**

---

## License

This project is open source under the [MIT License](LICENSE).
