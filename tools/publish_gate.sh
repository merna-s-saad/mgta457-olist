#!/usr/bin/env bash
# Build Silver and Gold into a staging schema, check them there, and publish to
# olist.analytics only if all 26 checks pass.
#
#   bash tools/publish_gate.sh
#   DBX_PROFILE=mine DBX_WAREHOUSE=<id> bash tools/publish_gate.sh
#
# The point: olist.analytics is what the dashboards, the metric view and the
# Genie space read. Nothing reaches it that has not passed every check. A build
# that fails a check leaves analytics exactly as it was, still serving the last
# good data, rather than half-replacing it.
#
#   1  build   03, 04, 05 into olist.analytics_staging
#   2  check   06 against staging. Its own gate raises an error unless all 26
#              checks PASS, which stops this script before step 3.
#   3  publish 13_publish.sql copies the 21 tables into olist.analytics with
#              DEEP CLONE and declares the 15 foreign keys again, then 05 and
#              07 rebuild the views over the published tables.
#
# Every statement goes through run_dbx.py with --schema, which arms its write
# guard: the build may write only to the staging schema, and the publish only to
# analytics. A statement aimed anywhere else is refused before it is sent.
#
# Exit code 0 means published. Anything else means analytics was not touched.
#
# AI use: drafted with Claude (Anthropic), 2026-11-29, with sql/13_publish.sql
# (see docs/ai_usage.md).
# Reviewed and understood by: TODO name
set -euo pipefail

STAGING="${STAGING_SCHEMA:-analytics_staging}"
TARGET="${TARGET_SCHEMA:-analytics}"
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
cd "$ROOT"
OUT="$ROOT/.dev_test_out"
mkdir -p "$OUT"

echo "=== staging gate: build and check in olist.$STAGING, publish to olist.$TARGET"
echo "    profile $PROFILE, warehouse $WAREHOUSE"

# The staging schema, so a first run has somewhere to build. 00_setup.sql also
# declares it; this line is here so the gate works on a workspace where only
# analytics was ever created. It is the one statement not sent through
# run_dbx.py, because it is fixed text naming the script's own target.
databricks api post /api/2.0/sql/statements --profile "$PROFILE" \
  --json "{\"warehouse_id\":\"$WAREHOUSE\",\"statement\":\"CREATE SCHEMA IF NOT EXISTS olist.$STAGING\",\"wait_timeout\":\"30s\"}" \
  > /dev/null

echo
echo "--- 1 and 2. build and check in olist.$STAGING"
if ! python3 tools/run_dbx.py --schema "$STAGING" \
       sql/03_silver.sql sql/04_gold.sql sql/05_metric_view.sql sql/06_checks.sql \
       2>&1 | tee "$OUT/gate_1_staging.txt"; then
  echo
  echo "GATE: FAILED in staging. olist.$TARGET was NOT touched and still holds the last published build."
  echo "What went wrong is the last statement in $OUT/gate_1_staging.txt;"
  echo "the full check table is in olist.$STAGING.pipeline_checks."
  exit 1
fi

# tee hides the exit code of the pipeline's first command, so confirm the gate
# of 06_checks.sql actually reported a pass rather than the run merely ending.
if ! grep -q "pipeline checks pass" "$OUT/gate_1_staging.txt"; then
  echo
  echo "GATE: FAILED, 06_checks.sql did not report a pass. olist.$TARGET was NOT touched."
  exit 1
fi
echo
echo "GATE: PASSED in staging -> publishing to olist.$TARGET"

echo
echo "--- 3. publish"
python3 tools/run_dbx.py --schema "$TARGET" sql/13_publish.sql 2>&1 | tee "$OUT/gate_2_publish.txt"

# 05 and 07 rebuild the views over the published tables. 06 is here for two
# reasons: pipeline_checks and silver_rule_counts are views it creates, and the
# "Can we trust it" dashboard page reads them, so without this they would keep
# whatever a past build left in the target schema; and running the checks once
# more against what was actually published turns the gate's promise into a
# proof, rather than trusting that the clone carried staging over faithfully.
python3 tools/run_dbx.py --schema "$TARGET" \
  sql/05_metric_view.sql sql/07_dashboard_views.sql sql/06_checks.sql \
  2>&1 | tee "$OUT/gate_3_views.txt"

echo
echo "=== published. olist.$TARGET now holds the build that passed all 26 checks."
