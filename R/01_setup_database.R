# ==============================================================================
# 01_setup_database.R
# Creates SQLite database and loads CSV data
# ==============================================================================

library(DBI)
library(RSQLite)

# Paths
project_root <- normalizePath(file.path(dirname(getwd()), "."), winslash = "/")
if (!file.exists(file.path(project_root, "data", "raw", "customers.csv"))) {
  project_root <- normalizePath(".", winslash = "/")
}

data_dir <- file.path(project_root, "data")
raw_dir  <- file.path(data_dir, "raw")
db_path  <- file.path(data_dir, "cloudsync.db")
sql_dir  <- file.path(project_root, "sql")

cat("Project root:", project_root, "\n")
cat("Database path:", db_path, "\n")

# Remove existing database for a clean build
if (file.exists(db_path)) file.remove(db_path)

# Connect and create schema
con <- dbConnect(SQLite(), db_path)

# Execute schema SQL
schema_sql <- readLines(file.path(sql_dir, "01_create_schema.sql"))
schema_text <- paste(schema_sql, collapse = "\n")

# Split on semicolons and execute each statement
statements <- unlist(strsplit(schema_text, ";"))
for (stmt in statements) {
  stmt <- trimws(stmt)
  # Skip empty or comment-only statements
  if (nchar(stmt) > 5 && !grepl("^\\s*--", stmt)) {
    tryCatch(
      dbExecute(con, paste0(stmt, ";")),
      error = function(e) cat("Note:", conditionMessage(e), "\n")
    )
  }
}

# Load CSVs
cat("\nLoading data...\n")

customers <- read.csv(file.path(raw_dir, "customers.csv"), stringsAsFactors = FALSE)
dbWriteTable(con, "customers", customers, overwrite = TRUE)
cat("  customers:", nrow(customers), "rows\n")

subscriptions <- read.csv(file.path(raw_dir, "subscriptions.csv"), stringsAsFactors = FALSE)
dbWriteTable(con, "subscriptions", subscriptions, overwrite = TRUE)
cat("  subscriptions:", nrow(subscriptions), "rows\n")

activity_logs <- read.csv(file.path(raw_dir, "activity_logs.csv"), stringsAsFactors = FALSE)
dbWriteTable(con, "activity_logs", activity_logs, overwrite = TRUE)
cat("  activity_logs:", nrow(activity_logs), "rows\n")

support_tickets <- read.csv(file.path(raw_dir, "support_tickets.csv"), stringsAsFactors = FALSE)
dbWriteTable(con, "support_tickets", support_tickets, overwrite = TRUE)
cat("  support_tickets:", nrow(support_tickets), "rows\n")

# Verify
cat("\nVerification:\n")
for (tbl in c("customers", "subscriptions", "activity_logs", "support_tickets")) {
  n <- dbGetQuery(con, paste("SELECT COUNT(*) AS n FROM", tbl))$n
  cat(sprintf("  %-20s %d rows\n", tbl, n))
}

dbDisconnect(con)
cat("\nDatabase created successfully at", db_path, "\n")
