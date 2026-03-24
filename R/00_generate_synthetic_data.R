# ==============================================================================
# 00_generate_synthetic_data.R
# Generates realistic synthetic data for CloudSync SaaS churn analysis
# ==============================================================================

set.seed(42)

library(dplyr)
library(tidyr)

# --- Configuration ---
N_CUSTOMERS    <- 2000
DATE_START     <- as.Date("2024-01-01")
DATE_END       <- as.Date("2025-12-31")
OUTPUT_DIR     <- file.path(dirname(getwd()), "data", "raw")

# If running from project root instead of R/
if (!dir.exists(OUTPUT_DIR)) {
  OUTPUT_DIR <- file.path("data", "raw")
}
if (!dir.exists(OUTPUT_DIR)) {
  dir.create(OUTPUT_DIR, recursive = TRUE)
}

cat("Output directory:", OUTPUT_DIR, "\n")

# --- Helper Functions ---
random_date <- function(n, start, end) {
  start + sample(0:as.integer(end - start), n, replace = TRUE)
}

fake_company <- function(n) {
  prefixes <- c("Apex", "Nova", "Vertex", "Catalyst", "Pinnacle", "Summit",
                "Horizon", "Nexus", "Vanguard", "Eclipse", "Stellar", "Quantum",
                "Forge", "Keystone", "Atlas", "Prism", "Beacon", "Crest",
                "Pulse", "Orbit", "Ember", "Stratos", "Clarity", "Onyx",
                "Titan", "Zenith", "Cobalt", "Crimson", "Ironclad", "Lumen")
  suffixes <- c("Solutions", "Technologies", "Systems", "Group", "Labs",
                "Dynamics", "Analytics", "Consulting", "Ventures", "Partners",
                "Digital", "Innovations", "Services", "Corp", "Industries")
  paste(sample(prefixes, n, replace = TRUE), sample(suffixes, n, replace = TRUE))
}

# ==============================================================================
# 1. CUSTOMERS TABLE
# ==============================================================================
cat("Generating customers...\n")

industries <- c("Technology", "Healthcare", "Retail", "Finance",
                "Education", "Manufacturing")
industry_weights <- c(0.25, 0.15, 0.20, 0.15, 0.10, 0.15)

company_sizes <- c("Small (1-10)", "Medium (11-50)", "Large (51-200)")
size_weights <- c(0.45, 0.35, 0.20)

regions <- c("Northeast", "Southeast", "Midwest", "West", "International")
region_weights <- c(0.22, 0.18, 0.15, 0.28, 0.17)

customers <- data.frame(
  customer_id  = 1:N_CUSTOMERS,
  company_name = fake_company(N_CUSTOMERS),
  industry     = sample(industries, N_CUSTOMERS, replace = TRUE, prob = industry_weights),
  company_size = sample(company_sizes, N_CUSTOMERS, replace = TRUE, prob = size_weights),
  signup_date  = random_date(N_CUSTOMERS, DATE_START, DATE_END),
  region       = sample(regions, N_CUSTOMERS, replace = TRUE, prob = region_weights),
  stringsAsFactors = FALSE
)

# ==============================================================================
# 2. SUBSCRIPTIONS TABLE (with realistic churn signals)
# ==============================================================================
cat("Generating subscriptions...\n")

plan_tiers <- c("Basic", "Professional", "Enterprise")
plan_prices <- c(Basic = 29, Professional = 79, Enterprise = 199)

# Plan assignment correlated with company size
assign_plan <- function(size) {
  probs <- switch(size,
    "Small (1-10)"    = c(0.60, 0.30, 0.10),
    "Medium (11-50)"  = c(0.25, 0.50, 0.25),
    "Large (51-200)"  = c(0.10, 0.35, 0.55)
  )
  sample(plan_tiers, 1, prob = probs)
}

# Base churn probability by plan tier
base_churn_prob <- c(Basic = 0.08, Professional = 0.05, Enterprise = 0.03)

# Industry modifier (Healthcare/Finance have lower churn due to switching costs)
industry_churn_mod <- c(
  Technology = 1.0, Healthcare = 0.6, Retail = 1.2,
  Finance = 0.7, Education = 0.9, Manufacturing = 0.85
)

# Size modifier
size_churn_mod <- c("Small (1-10)" = 1.3, "Medium (11-50)" = 1.0, "Large (51-200)" = 0.7)

churn_reasons <- c("price", "competitor", "no_longer_needed", "poor_support", "missing_features")
churn_reason_probs <- list(
  Basic        = c(0.35, 0.20, 0.20, 0.15, 0.10),
  Professional = c(0.15, 0.30, 0.15, 0.20, 0.20),
  Enterprise   = c(0.10, 0.25, 0.10, 0.25, 0.30)
)

subscriptions <- data.frame(
  subscription_id = integer(),
  customer_id     = integer(),
  plan_tier       = character(),
  monthly_revenue = numeric(),
  start_date      = as.Date(character()),
  end_date        = as.Date(character()),
  status          = character(),
  churn_reason    = character(),
  stringsAsFactors = FALSE
)

sub_id <- 0

for (i in 1:N_CUSTOMERS) {
  cust <- customers[i, ]
  plan <- assign_plan(cust$company_size)
  revenue <- plan_prices[plan]
  start <- cust$signup_date

  # Calculate churn probability for this customer
  churn_prob <- base_churn_prob[plan] *
    industry_churn_mod[cust$industry] *
    size_churn_mod[cust$company_size]

  # Simulate subscription lifecycle month by month
  current_date <- start
  current_plan <- plan
  current_rev  <- revenue

  while (current_date <= DATE_END) {
    next_month <- current_date + 30

    # Check for churn this month
    if (runif(1) < churn_prob) {
      churn_date <- current_date + sample(5:28, 1)
      if (churn_date > DATE_END) break

      reason <- sample(churn_reasons, 1,
                       prob = churn_reason_probs[[current_plan]])
      sub_id <- sub_id + 1
      subscriptions <- rbind(subscriptions, data.frame(
        subscription_id = sub_id,
        customer_id     = cust$customer_id,
        plan_tier       = current_plan,
        monthly_revenue = as.numeric(current_rev),
        start_date      = current_date,
        end_date        = churn_date,
        status          = "churned",
        churn_reason    = reason,
        stringsAsFactors = FALSE
      ))
      break
    }

    # Small chance of upgrade/downgrade
    plan_change <- runif(1)
    new_plan <- current_plan
    new_status <- "active"

    if (plan_change < 0.02 && current_plan != "Enterprise") {
      # Upgrade
      new_plan <- ifelse(current_plan == "Basic", "Professional", "Enterprise")
      new_status <- "upgraded"
    } else if (plan_change < 0.03 && current_plan != "Basic") {
      # Downgrade
      new_plan <- ifelse(current_plan == "Enterprise", "Professional", "Basic")
      new_status <- "downgraded"
    }

    if (new_status != "active") {
      sub_id <- sub_id + 1
      subscriptions <- rbind(subscriptions, data.frame(
        subscription_id = sub_id,
        customer_id     = cust$customer_id,
        plan_tier       = current_plan,
        monthly_revenue = as.numeric(current_rev),
        start_date      = current_date,
        end_date        = next_month,
        status          = new_status,
        churn_reason    = NA_character_,
        stringsAsFactors = FALSE
      ))
      current_plan <- new_plan
      current_rev  <- plan_prices[new_plan]
      current_date <- next_month
      next
    }

    current_date <- next_month
  }

  # If customer is still active, record the active subscription
  if (current_date <= DATE_END || subscriptions$customer_id[nrow(subscriptions)] != cust$customer_id ||
      tail(subscriptions$status[subscriptions$customer_id == cust$customer_id], 1) != "churned") {

    # Check if last sub for this customer was a churn
    cust_subs <- subscriptions[subscriptions$customer_id == cust$customer_id, ]
    if (nrow(cust_subs) == 0 || tail(cust_subs$status, 1) != "churned") {
      sub_id <- sub_id + 1
      subscriptions <- rbind(subscriptions, data.frame(
        subscription_id = sub_id,
        customer_id     = cust$customer_id,
        plan_tier       = current_plan,
        monthly_revenue = as.numeric(current_rev),
        start_date      = current_date,
        end_date        = NA,
        status          = "active",
        churn_reason    = NA_character_,
        stringsAsFactors = FALSE
      ))
    }
  }
}

cat("  Subscriptions generated:", nrow(subscriptions), "\n")
cat("  Status breakdown:\n")
print(table(subscriptions$status))

# ==============================================================================
# 3. ACTIVITY LOGS TABLE (usage correlated with churn)
# ==============================================================================
cat("Generating activity logs...\n")

# Determine each customer's final status
customer_status <- subscriptions %>%
  group_by(customer_id) %>%
  summarise(
    is_churned = any(status == "churned"),
    churn_date = if (any(status == "churned")) max(end_date[status == "churned"], na.rm = TRUE) else NA,
    final_plan = tail(plan_tier, 1),
    .groups = "drop"
  )

customers <- customers %>% left_join(customer_status, by = "customer_id")

# Generate monthly activity for each customer
activity_list <- list()
idx <- 0

for (i in 1:N_CUSTOMERS) {
  cust <- customers[i, ]
  months_active <- seq(
    from = as.Date(format(cust$signup_date, "%Y-%m-01")),
    to   = if (!is.na(cust$churn_date)) as.Date(format(cust$churn_date, "%Y-%m-01")) else DATE_END,
    by   = "month"
  )

  if (length(months_active) == 0) next

  n_months <- length(months_active)

  # Base engagement levels by plan
  base_logins <- switch(cust$final_plan,
    "Basic" = 12, "Professional" = 25, "Enterprise" = 45)
  base_storage <- switch(cust$final_plan,
    "Basic" = 15, "Professional" = 50, "Enterprise" = 150)
  base_uploads <- switch(cust$final_plan,
    "Basic" = 30, "Professional" = 80, "Enterprise" = 200)
  base_api <- switch(cust$final_plan,
    "Basic" = 5, "Professional" = 50, "Enterprise" = 200)
  base_features <- switch(cust$final_plan,
    "Basic" = 4, "Professional" = 7, "Enterprise" = 10)

  for (j in 1:n_months) {
    # Decay factor for churned customers (engagement drops before churn)
    decay <- 1.0
    if (cust$is_churned && j > max(1, n_months - 4)) {
      months_to_churn <- n_months - j
      decay <- max(0.1, 0.3 + 0.7 * (months_to_churn / 4))
    }

    # Random noise
    noise <- function(base, sd_frac = 0.3) {
      max(0, round(base * decay * rnorm(1, mean = 1, sd = sd_frac)))
    }

    idx <- idx + 1
    activity_list[[idx]] <- data.frame(
      customer_id   = cust$customer_id,
      month         = months_active[j],
      logins        = noise(base_logins),
      storage_used_gb = round(max(0, base_storage * decay * rnorm(1, 1, 0.2)), 1),
      files_uploaded = noise(base_uploads),
      api_calls     = noise(base_api, 0.5),
      features_used = min(12, max(1, round(base_features * decay * rnorm(1, 1, 0.15)))),
      stringsAsFactors = FALSE
    )
  }
}

activity_logs <- bind_rows(activity_list)
cat("  Activity log rows:", nrow(activity_logs), "\n")

# ==============================================================================
# 4. SUPPORT TICKETS TABLE
# ==============================================================================
cat("Generating support tickets...\n")

categories <- c("billing", "technical", "feature_request", "onboarding")
priorities <- c("low", "medium", "high", "critical")

ticket_list <- list()
ticket_id <- 0

for (i in 1:N_CUSTOMERS) {
  cust <- customers[i, ]

  # Churned customers generate more tickets (especially high priority)
  months_active <- as.integer(difftime(
    if (!is.na(cust$churn_date)) cust$churn_date else DATE_END,
    cust$signup_date, units = "days"
  )) / 30

  if (months_active <= 0) next

  # Ticket rate: higher for churned customers
  base_rate <- if (cust$is_churned) 0.8 else 0.4  # tickets per month
  n_tickets <- rpois(1, lambda = base_rate * months_active)

  if (n_tickets == 0) next

  for (t in 1:n_tickets) {
    ticket_id <- ticket_id + 1
    ticket_date <- random_date(1, cust$signup_date,
      if (!is.na(cust$churn_date)) cust$churn_date else DATE_END)

    # Churned customers have more high-priority tickets
    if (cust$is_churned) {
      pri_probs <- c(0.15, 0.30, 0.35, 0.20)
      cat_probs <- c(0.20, 0.40, 0.15, 0.25)
    } else {
      pri_probs <- c(0.30, 0.40, 0.20, 0.10)
      cat_probs <- c(0.25, 0.30, 0.25, 0.20)
    }

    priority <- sample(priorities, 1, prob = pri_probs)
    category <- sample(categories, 1, prob = cat_probs)

    # Resolution time correlated with priority
    base_hours <- switch(priority,
      "low" = 48, "medium" = 24, "high" = 8, "critical" = 3)
    resolution_hours <- round(max(0.5, rnorm(1, base_hours, base_hours * 0.4)), 1)

    # Satisfaction: churned customers rate lower
    base_sat <- if (cust$is_churned) 2.8 else 3.8
    satisfaction <- min(5, max(1, round(rnorm(1, base_sat, 0.8))))

    ticket_list[[ticket_id]] <- data.frame(
      ticket_id         = ticket_id,
      customer_id       = cust$customer_id,
      created_date      = ticket_date,
      category          = category,
      priority          = priority,
      resolution_hours  = resolution_hours,
      satisfaction_score = satisfaction,
      stringsAsFactors  = FALSE
    )
  }
}

support_tickets <- bind_rows(ticket_list)
cat("  Support tickets generated:", nrow(support_tickets), "\n")

# ==============================================================================
# 5. WRITE CSV FILES
# ==============================================================================
cat("\nWriting CSV files to", OUTPUT_DIR, "...\n")

# Remove helper columns before writing customers
customers_out <- customers %>% select(customer_id:region)

write.csv(customers_out, file.path(OUTPUT_DIR, "customers.csv"), row.names = FALSE)
write.csv(subscriptions, file.path(OUTPUT_DIR, "subscriptions.csv"), row.names = FALSE)
write.csv(activity_logs, file.path(OUTPUT_DIR, "activity_logs.csv"), row.names = FALSE)
write.csv(support_tickets, file.path(OUTPUT_DIR, "support_tickets.csv"), row.names = FALSE)

cat("\nData generation complete!\n")
cat("  customers.csv:       ", nrow(customers_out), "rows\n")
cat("  subscriptions.csv:   ", nrow(subscriptions), "rows\n")
cat("  activity_logs.csv:   ", nrow(activity_logs), "rows\n")
cat("  support_tickets.csv: ", nrow(support_tickets), "rows\n")
