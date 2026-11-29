-- ============================================================
-- MGTA 457 | Olist marketplace project
-- File:     10_rerun_test.sql
-- Owner:    Merna
-- Purpose:  The rerun test. Prints the row count and the key count of
--           every Silver and Gold table, so the same file can be
--           run before and after a second build and the two outputs
--           compared line by line. An incremental load that works adds
--           no row and repeats no key when it runs again on raw data
--           that has not changed. The tables marked (rebuilt) are
--           replaced rather than upserted, and have to come out the
--           same too: a rebuild on unchanged input is unchanged.
-- Run:      Read-only, like 02_profile_bronze.sql and
--           08_robustness.sql. Nothing here writes. Run it, run
--           03 to 06 again, then run it a second time:
--
--             python3 tools/run_dbx.py sql/10_rerun_test.sql
--             python3 tools/run_dbx.py sql/03_silver.sql sql/04_gold.sql \
--                                      sql/05_metric_view.sql sql/06_checks.sql
--             python3 tools/run_dbx.py sql/10_rerun_test.sql
--
--           Query 1 must print the same numbers both times, with
--           repeated = 0 on every row. Check 25 of 06_checks.sql tests
--           the same thing on every build, and fails the run if a key
--           is repeated. The README records the result under
--           "The rerun test".
-- AI use:   Drafted with Claude (Anthropic), 2026-11-28, with the MERGE
--           upserts of 03_silver.sql and 04_gold.sql
--           (see docs/ai_usage.md). Revised with Claude, 2026-11-29:
--           the four Gold tables that went back to being rebuilt are
--           marked (rebuilt).
--           Reviewed and understood by: TODO name
-- ============================================================

-- ------------------------------------------------------------
-- 1. One row per Silver and Gold table: how many rows it holds, how
--    many distinct keys, and the difference. Expected: repeated = 0
--    everywhere, and every count the same as the run before.
--    A row whose key part is empty is not counted among the distinct
--    keys, so it raises repeated as a duplicate would.
-- ------------------------------------------------------------
SELECT 'Silver' AS layer, 'silver_states' AS table_name, COUNT(*) AS row_count, COUNT(DISTINCT state) AS key_count,
       COUNT(*) - COUNT(DISTINCT state) AS repeated
FROM olist.analytics.silver_states
UNION ALL SELECT 'Silver', 'silver_geolocation', COUNT(*), COUNT(DISTINCT zip_prefix),
       COUNT(*) - COUNT(DISTINCT zip_prefix)
FROM olist.analytics.silver_geolocation
UNION ALL SELECT 'Silver', 'silver_customers', COUNT(*), COUNT(DISTINCT customer_id),
       COUNT(*) - COUNT(DISTINCT customer_id)
FROM olist.analytics.silver_customers
UNION ALL SELECT 'Silver', 'silver_sellers', COUNT(*), COUNT(DISTINCT seller_id),
       COUNT(*) - COUNT(DISTINCT seller_id)
FROM olist.analytics.silver_sellers
UNION ALL SELECT 'Silver', 'silver_products', COUNT(*), COUNT(DISTINCT product_id),
       COUNT(*) - COUNT(DISTINCT product_id)
FROM olist.analytics.silver_products
UNION ALL SELECT 'Silver', 'silver_orders', COUNT(*), COUNT(DISTINCT order_id),
       COUNT(*) - COUNT(DISTINCT order_id)
FROM olist.analytics.silver_orders
UNION ALL SELECT 'Silver', 'silver_order_items', COUNT(*), COUNT(DISTINCT order_id, order_item_id),
       COUNT(*) - COUNT(DISTINCT order_id, order_item_id)
FROM olist.analytics.silver_order_items
UNION ALL SELECT 'Silver', 'silver_order_payments', COUNT(*), COUNT(DISTINCT order_id, payment_sequential),
       COUNT(*) - COUNT(DISTINCT order_id, payment_sequential)
FROM olist.analytics.silver_order_payments
UNION ALL SELECT 'Silver', 'silver_order_reviews', COUNT(*), COUNT(DISTINCT review_id, order_id),
       COUNT(*) - COUNT(DISTINCT review_id, order_id)
FROM olist.analytics.silver_order_reviews
UNION ALL SELECT 'Silver', 'silver_leads', COUNT(*), COUNT(DISTINCT mql_id),
       COUNT(*) - COUNT(DISTINCT mql_id)
FROM olist.analytics.silver_leads
UNION ALL SELECT 'Silver', 'silver_closed_deals', COUNT(*), COUNT(DISTINCT mql_id),
       COUNT(*) - COUNT(DISTINCT mql_id)
FROM olist.analytics.silver_closed_deals
-- quarantine is rebuilt, not upserted (03_silver.sql, section 11), and
-- has no key of its own. Its count is here because it has to stay the
-- same too: checks 1 to 4 compare it with the raw tables.
UNION ALL SELECT 'Silver', 'quarantine (rebuilt)', COUNT(*), CAST(NULL AS BIGINT), CAST(NULL AS BIGINT)
FROM olist.analytics.quarantine
UNION ALL SELECT 'Gold', 'dim_state', COUNT(*), COUNT(DISTINCT state),
       COUNT(*) - COUNT(DISTINCT state)
FROM olist.analytics.dim_state
UNION ALL SELECT 'Gold', 'dim_seller', COUNT(*), COUNT(DISTINCT seller_id),
       COUNT(*) - COUNT(DISTINCT seller_id)
FROM olist.analytics.dim_seller
UNION ALL SELECT 'Gold', 'dim_product', COUNT(*), COUNT(DISTINCT product_id),
       COUNT(*) - COUNT(DISTINCT product_id)
FROM olist.analytics.dim_product
UNION ALL SELECT 'Gold', 'dim_date (rebuilt)', COUNT(*), COUNT(DISTINCT date_key),
       COUNT(*) - COUNT(DISTINCT date_key)
FROM olist.analytics.dim_date
UNION ALL SELECT 'Gold', 'fact_orders', COUNT(*), COUNT(DISTINCT order_id),
       COUNT(*) - COUNT(DISTINCT order_id)
FROM olist.analytics.fact_orders
UNION ALL SELECT 'Gold', 'fact_order_items', COUNT(*), COUNT(DISTINCT order_id, order_item_id),
       COUNT(*) - COUNT(DISTINCT order_id, order_item_id)
FROM olist.analytics.fact_order_items
UNION ALL SELECT 'Gold', 'gold_months (rebuilt)', COUNT(*), COUNT(DISTINCT month_start),
       COUNT(*) - COUNT(DISTINCT month_start)
FROM olist.analytics.gold_months
UNION ALL SELECT 'Gold', 'gold_routes (rebuilt)', COUNT(*), COUNT(DISTINCT route),
       COUNT(*) - COUNT(DISTINCT route)
FROM olist.analytics.gold_routes
UNION ALL SELECT 'Gold', 'gold_states (rebuilt)', COUNT(*), COUNT(DISTINCT state),
       COUNT(*) - COUNT(DISTINCT state)
FROM olist.analytics.gold_states
ORDER BY layer DESC, table_name;

-- ------------------------------------------------------------
-- 2. What the last MERGE actually did, from the Delta history of the
--    two fact tables. operationMetrics holds numTargetRowsInserted,
--    numTargetRowsUpdated and numTargetRowsDeleted. On the first build
--    every row is an insert; on a rerun over unchanged raw data the
--    inserted count is 0, which is the proof that a rerun adds nothing.
--    numTargetRowsDeleted is 0 on every build: an upsert never deletes.
-- ------------------------------------------------------------
DESCRIBE HISTORY olist.analytics.fact_orders LIMIT 5;

DESCRIBE HISTORY olist.analytics.fact_order_items LIMIT 5;

DESCRIBE HISTORY olist.analytics.silver_orders LIMIT 5;
