# Power BI Dashboard Build Guide
## CloudSync Customer Churn Analysis

This guide walks you through building a 3-page recruiter-ready Power BI dashboard from the pre-built data exports.

**Time estimate:** 45-60 minutes

---

## Step 1: Import Data

1. Open **Power BI Desktop**
2. Click **Get Data > Text/CSV**
3. Import all 9 files from `powerbi/data/`:

| File | Type | Description |
|------|------|-------------|
| `dim_date.csv` | Dimension | Date calendar for time intelligence |
| `dim_customers.csv` | Dimension | Customer attributes + churn flag |
| `fact_activity.csv` | Fact | Monthly engagement metrics |
| `fact_tickets.csv` | Fact | Support ticket records |
| `summary_monthly_kpis.csv` | Summary | Pre-aggregated monthly KPIs |
| `summary_segment_churn.csv` | Summary | Churn by segment |
| `summary_plan_size.csv` | Summary | Plan x Size cross-tab |
| `summary_churn_reasons.csv` | Summary | Churn reasons breakdown |
| `summary_behavioral.csv` | Summary | Churned vs Active comparison |

4. In Power Query Editor, verify column types:
   - All date columns → **Date** type
   - Revenue/numeric columns → **Decimal Number**
   - Rate columns → **Decimal Number**
   - Integer columns (counts) → **Whole Number**

5. Click **Close & Apply**

---

## Step 2: Set Up Data Model

### Relationships
Go to **Model View** and create these relationships:

| From | To | Cardinality | Active |
|------|----|-------------|--------|
| `fact_activity[customer_id]` | `dim_customers[customer_id]` | Many-to-One | Yes |
| `fact_activity[month]` | `dim_date[date]` | Many-to-One | Yes |
| `fact_tickets[customer_id]` | `dim_customers[customer_id]` | Many-to-One | Yes |
| `fact_tickets[created_date]` | `dim_date[date]` | Many-to-One | Yes |
| `summary_monthly_kpis[month_date]` | `dim_date[date]` | Many-to-One | Yes |

### Mark Date Table
1. Click `dim_date` in Model View
2. Go to **Table Tools > Mark as date table**
3. Select `date` as the date column

---

## Step 3: Create DAX Measures

Create a new **Measures Table**: Modeling > New Table > `Measures = {BLANK()}`

Then add each measure below (Modeling > New Measure):

### KPI Card Measures

```dax
Total Customers = DISTINCTCOUNT(dim_customers[customer_id])
```

```dax
Active Customers =
CALCULATE(
    DISTINCTCOUNT(dim_customers[customer_id]),
    dim_customers[churn_status] = "Active"
)
```

```dax
Churned Customers =
CALCULATE(
    DISTINCTCOUNT(dim_customers[customer_id]),
    dim_customers[churn_status] = "Churned"
)
```

```dax
Overall Churn Rate =
DIVIDE([Churned Customers], [Total Customers], 0)
```

```dax
Active MRR =
CALCULATE(
    SUM(dim_customers[monthly_revenue]),
    dim_customers[churn_status] = "Active"
)
```

```dax
Lost MRR =
CALCULATE(
    SUM(dim_customers[monthly_revenue]),
    dim_customers[churn_status] = "Churned"
)
```

```dax
Avg Customer Lifetime Value =
AVERAGEX(
    dim_customers,
    dim_customers[monthly_revenue] * dim_customers[tenure_months]
)
```

### Engagement Measures

```dax
Avg Monthly Logins =
AVERAGE(fact_activity[logins])
```

```dax
Avg Features Used =
AVERAGE(fact_activity[features_used])
```

```dax
Avg Engagement Score =
AVERAGE(fact_activity[engagement_score])
```

```dax
Low Engagement Customers =
CALCULATE(
    DISTINCTCOUNT(fact_activity[customer_id]),
    fact_activity[engagement_level] = "Low"
)
```

### Support Measures

```dax
Total Tickets =
COUNTROWS(fact_tickets)
```

```dax
High Priority Ticket % =
DIVIDE(
    CALCULATE(COUNTROWS(fact_tickets), fact_tickets[is_high_priority] = 1),
    COUNTROWS(fact_tickets),
    0
)
```

```dax
Avg Resolution Hours =
AVERAGE(fact_tickets[resolution_hours])
```

```dax
Avg CSAT =
AVERAGE(fact_tickets[satisfaction_score])
```

```dax
SLA Met Rate =
DIVIDE(
    CALCULATE(COUNTROWS(fact_tickets), fact_tickets[sla_met] = 1),
    COUNTROWS(fact_tickets),
    0
)
```

### Formatted Display Measures

```dax
Churn Rate Display =
FORMAT([Overall Churn Rate], "0.0%")
```

```dax
MRR Display =
"$" & FORMAT([Active MRR], "#,##0")
```

```dax
Lost MRR Display =
"$" & FORMAT([Lost MRR], "#,##0")
```

---

## Step 4: Set Up Color Theme

Go to **View > Themes > Customize current theme** and set:

| Element | Hex Color |
|---------|-----------|
| Primary (blue) | `#2196F3` |
| Danger (red) | `#F44336` |
| Success (green) | `#4CAF50` |
| Warning (orange) | `#FF9800` |
| Background | `#F5F5F5` |
| Card background | `#FFFFFF` |
| Text primary | `#212121` |
| Text secondary | `#757575` |

Or paste this JSON into **View > Themes > Browse for themes** (save as `cloudsync_theme.json`):

```json
{
    "name": "CloudSync",
    "dataColors": ["#2196F3", "#F44336", "#4CAF50", "#FF9800", "#9C27B0", "#00BCD4", "#795548", "#607D8B"],
    "background": "#F5F5F5",
    "foreground": "#212121",
    "tableAccent": "#2196F3",
    "visualStyles": {
        "*": {
            "*": {
                "background": [{ "color": { "solid": { "color": "#FFFFFF" } } }]
            }
        }
    }
}
```

Save the JSON file to `powerbi/cloudsync_theme.json`.

---

## Step 5: Build Page 1 — Executive Overview

**Page name:** `Executive Overview`
**Background:** Light grey (`#F5F5F5`)

### Layout (top to bottom):

#### Row 1: Title Bar
- **Text box** (full width): "CloudSync Customer Churn Analysis"
  - Font: Segoe UI Semibold, 24pt, `#212121`
  - Subtitle: "Data-Driven Retention Strategy | 2,000 Customers | Jan 2024 – Dec 2025"
  - Font: Segoe UI, 12pt, `#757575`

#### Row 2: KPI Cards (5 cards, evenly spaced)

| Card | Measure | Format | Conditional Color |
|------|---------|--------|-------------------|
| Total Customers | `[Total Customers]` | #,##0 | Blue `#2196F3` |
| Overall Churn Rate | `[Overall Churn Rate]` | 0.0% | Red `#F44336` |
| Active MRR | `[Active MRR]` | $#,##0 | Green `#4CAF50` |
| Lost MRR | `[Lost MRR]` | $#,##0 | Red `#F44336` |
| Avg CLV | `[Avg Customer Lifetime Value]` | $#,##0 | Blue `#2196F3` |

**Card styling:**
- White background, rounded corners (5px)
- Shadow: subtle drop shadow
- Category label: 10pt, grey
- Value: 28pt, bold

#### Row 3: Main Charts (2 columns)

**Left: Monthly Churn Rate Trend** (Line Chart)
- **Data source:** `summary_monthly_kpis`
- **X-axis:** `month_date`
- **Y-axis:** `churn_rate_pct`
- **Line color:** `#F44336`
- **Add constant line** at Y = 5 (target), dashed grey
- **Title:** "Monthly Churn Rate Trend"

**Right: Churn Rate by Segment** (Clustered Bar Chart)
- **Data source:** `summary_plan_size`
- **Y-axis:** `company_size`
- **X-axis:** `churn_rate`
- **Legend:** `plan_tier`
- **Colors:** Basic = `#FF9800`, Professional = `#2196F3`, Enterprise = `#4CAF50`
- **Data labels:** ON, showing `XX.X%`
- **Title:** "Churn Rate by Plan Tier & Company Size"

#### Row 4: Bottom Charts (2 columns)

**Left: Revenue Lost by Churn Reason** (Horizontal Bar Chart)
- **Data source:** `summary_churn_reasons`
- **Y-axis:** `churn_reason`
- **X-axis:** `total_lost_mrr` (Sum)
- **Color:** `#F44336`
- **Data labels:** `$#,##0`
- **Sort:** Descending by value
- **Title:** "Revenue Lost by Churn Reason"

**Right: Churn Rate by Industry** (Bar Chart)
- **Data source:** `summary_segment_churn`
- **Y-axis:** `industry` (use a separate visual filter or summarize from dim_customers)
- **X-axis:** Churn rate calculated from `churned / total_customers`
- **Color:** `#2196F3`
- **Title:** "Churn Rate by Industry"
- **Add average line** (dashed)

#### Slicers (top right corner, horizontal):
- **Plan Tier** slicer → `dim_customers[plan_tier]` (Dropdown)
- **Company Size** slicer → `dim_customers[company_size]` (Dropdown)
- **Industry** slicer → `dim_customers[industry]` (Dropdown)

---

## Step 6: Build Page 2 — Customer Behavior & Engagement

**Page name:** `Engagement Analysis`

### Layout:

#### Row 1: KPI Cards (4 cards)

| Card | Measure | Color |
|------|---------|-------|
| Avg Monthly Logins | `[Avg Monthly Logins]` | Blue |
| Avg Features Used | `[Avg Features Used]` | Blue |
| Avg Engagement Score | `[Avg Engagement Score]` | Blue |
| Low Engagement Customers | `[Low Engagement Customers]` | Orange |

#### Row 2: Behavioral Comparison (full width)

**Grouped Bar Chart — Churned vs. Active Metrics**
- **Data source:** `summary_behavioral` (pivot the data in Power Query or use a multi-row card)
- **Alternative approach:** Create a **Table** visual with conditional formatting:
  - Rows: Metric names (Avg Logins, Avg Features, Avg Storage, etc.)
  - Columns: Active value, Churned value, Difference
  - Conditional formatting: data bars on the values
  - **This is the behavioral heatmap equivalent**

**Better visual option — Clustered Bar Chart:**
1. In Power Query, unpivot `summary_behavioral` so it has columns: `churn_status`, `metric`, `value`
2. Create clustered bar chart with `metric` on Y-axis, `value` on X-axis, legend = `churn_status`
3. Colors: Active = `#2196F3`, Churned = `#F44336`
4. **Title:** "Behavioral Comparison: Active vs. Churned Customers"

#### Row 3: Engagement Trends (2 columns)

**Left: Monthly Avg Logins Over Time** (Line Chart, split by churn_status)
- **Data source:** `fact_activity`
- **X-axis:** `month`
- **Y-axis:** Average of `logins`
- **Legend:** `churn_status`
- **Colors:** Active = `#2196F3`, Churned = `#F44336`
- **Title:** "Login Frequency Over Time"

**Right: Feature Adoption Distribution** (Stacked Bar / Histogram)
- **Data source:** `fact_activity`
- **X-axis:** `features_used` (as bins or categorical)
- **Y-axis:** Count of rows
- **Legend:** `churn_status`
- **Title:** "Feature Adoption: Active vs. Churned"

#### Row 4: Engagement Score Breakdown

**Donut Chart — Engagement Level Distribution**
- **Data source:** `fact_activity`
- **Legend:** `engagement_level`
- **Values:** Count of customer_id
- **Colors:** High = `#4CAF50`, Medium = `#FF9800`, Low = `#F44336`
- **Title:** "Engagement Level Distribution"

---

## Step 7: Build Page 3 — Support & Recommendations

**Page name:** `Support & Insights`

### Layout:

#### Row 1: Support KPI Cards (4 cards)

| Card | Measure | Color |
|------|---------|-------|
| Total Tickets | `[Total Tickets]` | Blue |
| High Priority % | `[High Priority Ticket %]` | Red |
| Avg Resolution Hours | `[Avg Resolution Hours]` | Orange |
| Avg CSAT | `[Avg CSAT]` | Green |

#### Row 2: Support Analysis (2 columns)

**Left: Ticket Volume by Category & Priority** (Stacked Bar)
- **Data source:** `fact_tickets`
- **Y-axis:** `category`
- **X-axis:** Count of `ticket_id`
- **Legend:** `priority`
- **Colors:** low = `#4CAF50`, medium = `#FF9800`, high = `#F44336`, critical = `#9C27B0`
- **Title:** "Support Tickets by Category & Priority"

**Right: Avg Satisfaction by Churn Status** (Clustered Column)
- **Data source:** `fact_tickets`
- **X-axis:** `churn_status`
- **Y-axis:** Average of `satisfaction_score`
- **Colors:** Active = `#2196F3`, Churned = `#F44336`
- **Data labels:** ON
- **Title:** "Customer Satisfaction: Active vs. Churned"

#### Row 3: Resolution & SLA (2 columns)

**Left: Resolution Time Distribution** (Histogram / Column Chart)
- **Data source:** `fact_tickets`
- **X-axis:** `resolution_bucket`
- **Y-axis:** Count
- **Color:** `#2196F3`
- **Title:** "Ticket Resolution Time Distribution"

**Right: SLA Met Rate by Priority** (Gauge or Bar)
- Create a measure per priority or use a table visual with conditional formatting
- Green for met, red for missed
- **Title:** "SLA Compliance by Priority"

#### Row 4: Key Insights Text Box (full width)

Add a **text box** at the bottom with the executive recommendations:

```
KEY RECOMMENDATIONS:

1. EARLY WARNING SYSTEM — Alert when logins drop >40% over 2 months,
   feature usage <4/month, or 2+ high-priority tickets in 30 days.
   Projected recovery: ~$3,600/month MRR.

2. ONBOARDING REDESIGN — Basic-tier customers churn at 62.5%.
   Guided feature adoption at Day 30/60 to drive engagement.

3. SUPPORT INVESTMENT — Dedicated support for Professional/Enterprise.
   Target <4hr resolution for high-priority tickets.

4. PRICING REVIEW — Consider starter tier or better feature bundling
   for small businesses not reaching value threshold.
```

Font: Segoe UI, 11pt. Background: Light blue tint `#E3F2FD`. Border: `#2196F3`.

---

## Step 8: Final Polish

### Navigation
1. Add **page navigation buttons** in the top-right of each page
2. Style: pill-shaped, blue background, white text

### Tooltips
- On all charts, ensure tooltips show relevant context (customer count, revenue, churn rate)
- Consider creating custom **tooltip pages** for the churn trend chart showing a mini-breakdown

### Formatting Checklist
- [ ] All chart titles use consistent font (Segoe UI Semibold, 14pt)
- [ ] All axes labeled clearly
- [ ] Number formats consistent ($, %, decimals)
- [ ] Legend placement consistent (bottom of charts)
- [ ] Slicer synced across all pages (View > Sync Slicers)
- [ ] No scrollbars on any visual
- [ ] White card backgrounds with subtle shadows
- [ ] Page background: `#F5F5F5`

### Publish
1. **File > Save As** → `CloudSync_Churn_Dashboard.pbix`
2. Save the `.pbix` in the `powerbi/` folder
3. **File > Export > PDF** for a static version to include in the GitHub repo
4. Optionally publish to Power BI Service for a live link on your resume

---

## Data Model Diagram

```
dim_date (731 rows)
  |
  |--< fact_activity (17,405 rows) >--|
  |                                     |
  |--< fact_tickets (8,458 rows)   >--dim_customers (2,000 rows)
  |
  |--< summary_monthly_kpis (24 rows)

Standalone summary tables:
  summary_segment_churn (54 rows)
  summary_plan_size (9 rows)
  summary_churn_reasons (15 rows)
  summary_behavioral (2 rows)
```

---

## Tips for Recruiters

When presenting this dashboard in an interview:

1. **Start with the business question** — "The VP of Customer Success asked who's churning and why"
2. **Lead with the KPI cards** — Show the $60K/month lost MRR to establish urgency
3. **Walk through the segmentation** — Point to Basic/Small as the 62.5% churn hotspot
4. **Show the behavioral signals** — Demonstrate that engagement decline predicts churn
5. **End with recommendations** — Each one has a projected dollar impact
6. **Mention the SQL/R pipeline** — "I built the full data pipeline from scratch"
