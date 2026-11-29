#!/usr/bin/env bash
# Test the MERGE upserts of 03_silver.sql and 04_gold.sql in olist.analytics_dev.
#
#   bash tools/run_dev_test.sh
#
# It never writes outside olist.analytics_dev: run_dbx.py is given --schema, and
# its guard refuses any statement that would write elsewhere before sending it.
# olist.raw is read and never written.
#
# What it runs, in order:
#   0  preflight: the CLI, the profile and the warehouse answer
#   1  the fixture (creates the dev schema and the late-arriving rows)
#   2  build 1, then the row counts          -- without the fixture
#   3  build 2, then the row counts          -- the idempotency test, step 4
#   4  compares the two count tables, which must be identical
#   5  build 3 with the fixture applied, then the counts and the report -- step 5
# 06_checks.sql runs inside every build and stops it if a check fails (its gate),
# so step 6 is covered three times over; the check table is printed each time.
#
# Every output is kept under .dev_test_out/ (git-ignored) so the run can be read
# afterwards and the two count tables compared by eye as well as by diff.
#
# AI use: drafted with Claude (Anthropic), 2026-11-29, with the --schema flag of
# run_dbx.py (see docs/ai_usage.md).
# Reviewed and understood by: TODO name
set -euo pipefail

SCHEMA="${DEV_SCHEMA:-analytics_dev}"
if [ -z "${DBX_PROFILE:-}" ] || [ -z "${DBX_WAREHOUSE:-}" ]; then
  echo "Set the workspace first:"
  echo "    export DBX_PROFILE=<your Databricks CLI profile>"
  echo "    export DBX_WAREHOUSE=<your SQL warehouse id>"
  echo "Neither has a default on purpose: a build writes tables, and a default"
  echo "would send it at whoever the repository was last set up for."
  exit 2
fi
WAREHOUSE="$DBX_WAREHOUSE"
PROFILE="$DBX_PROFILE"
ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
OUT="$ROOT/.dev_test_out"
SUB="olist.raw.orders=olist.$SCHEMA.raw_orders_plus_late"
cd "$ROOT"
mkdir -p "$OUT"

run() { python3 tools/run_dbx.py --schema "$SCHEMA" "$@"; }
build=(sql/03_silver.sql sql/04_gold.sql sql/05_metric_view.sql sql/06_checks.sql)

# counts <file> : the row-count table of 10_rerun_test.sql only, without the
# Delta history below it, whose timestamps differ between two identical runs.
counts() { grep -E '^   (Silver|Gold) ' "$1" || true; }

echo "=== 0. preflight"
if ! command -v databricks >/dev/null 2>&1; then
  echo "the Databricks CLI is not installed. Install and sign in, then run this again:"
  echo "    brew tap databricks/tap && brew install databricks"
  echo "    databricks auth login --host https://<workspace>.cloud.databricks.com --profile chord"
  exit 1
fi
if ! databricks api get "/api/2.0/sql/warehouses/$WAREHOUSE" --profile "$PROFILE" >/dev/null 2>&1; then
  echo "the CLI is installed but profile '$PROFILE' cannot reach warehouse $WAREHOUSE."
  echo "Sign in, or set DBX_PROFILE and DBX_WAREHOUSE for another workspace:"
  echo "    databricks auth login --host https://<workspace>.cloud.databricks.com --profile $PROFILE"
  exit 1
fi
echo "CLI present, profile $PROFILE reaches warehouse $WAREHOUSE. Target schema: olist.$SCHEMA"
python3 tools/test_run_dbx.py | tail -3

echo
echo "=== 1. the fixture (no --sub here: it builds the view the builds read)"
run sql/11_dev_fixture.sql 2>&1 | tee "$OUT/1_fixture.txt"

echo
echo "=== 2. build 1 of 3, without the fixture"
run "${build[@]}"      2>&1 | tee "$OUT/2_build1.txt"
run sql/10_rerun_test.sql 2>&1 | tee "$OUT/2_counts_after_build1.txt"

echo
echo "=== 3. build 2 of 3, the same input again: the idempotency test"
run "${build[@]}"      2>&1 | tee "$OUT/3_build2.txt"
run sql/10_rerun_test.sql 2>&1 | tee "$OUT/3_counts_after_build2.txt"

echo
echo "=== 4. the two count tables"
counts "$OUT/2_counts_after_build1.txt" > "$OUT/4_counts_run1.txt"
counts "$OUT/3_counts_after_build2.txt" > "$OUT/4_counts_run2.txt"
if [ ! -s "$OUT/4_counts_run1.txt" ]; then
  echo "IDEMPOTENCY: INCONCLUSIVE, no count rows were captured; read $OUT/2_counts_after_build1.txt"
elif diff -u "$OUT/4_counts_run1.txt" "$OUT/4_counts_run2.txt" > "$OUT/4_counts_diff.txt"; then
  echo "IDEMPOTENCY: PASS, the two runs agree on every table"
  cat "$OUT/4_counts_run2.txt"
else
  echo "IDEMPOTENCY: FAIL, the second run changed these rows:"
  cat "$OUT/4_counts_diff.txt"
fi

echo
echo "=== 5. build 3 of 3, with the late-arriving rows applied"
run --sub "$SUB" "${build[@]}"       2>&1 | tee "$OUT/5_build3_incremental.txt"
run --sub "$SUB" sql/10_rerun_test.sql 2>&1 | tee "$OUT/5_counts_after_incremental.txt"
run sql/12_dev_incremental_report.sql  2>&1 | tee "$OUT/5_incremental_report.txt"

echo
echo "=== done. Output kept in .dev_test_out/"
echo "Rows inserted and updated: the operationMetrics column of the DESCRIBE HISTORY"
echo "blocks in $OUT/5_incremental_report.txt"
