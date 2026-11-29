-- ============================================================
-- MGTA 457 | Olist marketplace project
-- File:     12_dev_incremental_report.sql
-- Owner:    Merna
-- Purpose:  What the incremental build did to the late-arriving rows
--           of 11_dev_fixture.sql: whether each one was inserted or
--           updated, whether the changed order carries its new status,
--           and whether any order_id landed twice. Read-only.
-- Run:      DEV ONLY, after the build that was given the fixture:
--
--             python3 tools/run_dbx.py --schema analytics_dev \
--               sql/12_dev_incremental_report.sql
--
--           tools/run_dev_test.sh runs it in the right place. Nothing
--           here writes, so no --sub is needed: it reads the tables
--           the build already wrote.
-- AI use:   Drafted with Claude (Anthropic), 2026-11-29, with
--           sql/11_dev_fixture.sql (see docs/ai_usage.md).
--           Reviewed and understood by: TODO name
-- ============================================================

-- ------------------------------------------------------------
-- 1. One row per fixture order: what was expected, what Silver and
--    Gold now hold, and how many rows carry that order_id. rows_in_
--    silver and rows_in_gold must both be 1. A MERGE on the wrong key,
--    or one that inserted where it should have matched, shows up here
--    as a 2 before check 25 ever counts it.
-- ------------------------------------------------------------
SELECT
  e.order_id,
  e.kind,
  e.status_before,
  e.status_after                                   AS status_expected,
  s.order_status                                   AS status_in_silver,
  (SELECT COUNT(*) FROM olist.analytics.silver_orders x
    WHERE x.order_id = e.order_id)                 AS rows_in_silver,
  (SELECT COUNT(*) FROM olist.analytics.fact_orders x
    WHERE x.order_id = e.order_id)                 AS rows_in_gold,
  f.is_judged,
  f.is_broken,
  f.delivered_date,
  f.promised_date
FROM olist.analytics.dev_fixture_expectations AS e
LEFT JOIN olist.analytics.silver_orders AS s ON s.order_id = e.order_id
LEFT JOIN olist.analytics.fact_orders   AS f ON f.order_id = e.order_id
ORDER BY e.kind, e.order_id;

-- ------------------------------------------------------------
-- 2. What the last write to each upserted table actually did. Delta
--    records it per version: on the build that carried the fixture,
--    silver_orders and fact_orders should show 3 inserted and a number
--    of updates, and numTargetRowsDeleted 0 everywhere, because an
--    upsert never deletes.
--
--    The update counts are large by design, not only 1: every MERGE in
--    03 and 04 is WHEN MATCHED THEN UPDATE SET * with no condition, so
--    every row that matches is rewritten whether its values changed or
--    not. The inserted count is the number that answers "how many rows
--    were new", and on a rerun over unchanged raw data it is 0.
-- ------------------------------------------------------------
DESCRIBE HISTORY olist.analytics.silver_orders LIMIT 4;

DESCRIBE HISTORY olist.analytics.fact_orders LIMIT 4;

-- ------------------------------------------------------------
-- 3. The gate, in the style of 06_checks.sql section 4. It stops the
--    run if the fixture did not do what the incremental test claims:
--    an order_id landed twice, the changed order did not take its new
--    status, or one of the new orders never arrived in Gold.
-- ------------------------------------------------------------
WITH v AS (
  SELECT
    e.order_id,
    e.kind,
    e.status_after,
    s.order_status AS status_in_silver,
    (SELECT COUNT(*) FROM olist.analytics.silver_orders x WHERE x.order_id = e.order_id) AS n_silver,
    (SELECT COUNT(*) FROM olist.analytics.fact_orders   x WHERE x.order_id = e.order_id) AS n_gold
  FROM olist.analytics.dev_fixture_expectations AS e
  LEFT JOIN olist.analytics.silver_orders AS s ON s.order_id = e.order_id
)
SELECT CASE
         WHEN dupes = 0 AND missing = 0 AND wrong_status = 0
           THEN concat('incremental build correct: ', n, ' fixture orders, one row each, statuses as expected')
         ELSE raise_error(concat(
              'the incremental build is wrong: ', dupes, ' order_id in more than one row, ',
              missing, ' missing from Silver or Gold, ', wrong_status, ' with a status that did not update'))
       END AS incremental
FROM (SELECT COUNT(*)                                             AS n,
             COUNT_IF(n_silver > 1 OR n_gold > 1)                 AS dupes,
             COUNT_IF(n_silver = 0 OR n_gold = 0)                 AS missing,
             COUNT_IF(status_in_silver <> status_after)           AS wrong_status
      FROM v);
