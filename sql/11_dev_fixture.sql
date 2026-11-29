-- ============================================================
-- MGTA 457 | Olist marketplace project
-- File:     11_dev_fixture.sql
-- Owner:    Merna
-- Purpose:  The late-arriving rows the incremental test needs: three
--           orders that were not in the last build, and one order
--           already in it whose status changed. They go into a dev
--           staging table and are shown to the build through a view,
--           so olist.raw is read and never written.
-- Run:      DEV ONLY, and never with the --sub flag. run_dbx.py
--           refuses a file whose name holds "dev" unless --schema
--           names a schema, so this cannot reach olist.analytics by a
--           forgotten flag:
--
--             python3 tools/run_dbx.py --schema analytics_dev \
--                                      sql/11_dev_fixture.sql
--
--           The build that follows IS given the flag, so that its
--           reads of olist.raw.orders land on the view built here:
--
--             python3 tools/run_dbx.py --schema analytics_dev \
--               --sub olist.raw.orders=olist.analytics_dev.raw_orders_plus_late \
--               sql/03_silver.sql sql/04_gold.sql sql/05_metric_view.sql \
--               sql/06_checks.sql
--
--           Passing --sub to THIS file would point the view at itself.
--           tools/run_dev_test.sh runs both steps in the right order.
-- AI use:   Drafted with Claude (Anthropic), 2026-11-29, to test the
--           MERGE upserts of 03_silver.sql and 04_gold.sql
--           (see docs/ai_usage.md).
--           Reviewed and understood by: TODO name
-- ============================================================

-- The dev schema. Everything this file and the dev build write lives
-- here. olist.analytics is never touched.
CREATE SCHEMA IF NOT EXISTS olist.analytics
COMMENT 'Dev copy of the analytics schema, used to test the MERGE upserts. Not read by any dashboard, job or Genie space.';

-- ------------------------------------------------------------
-- 1. The staging table. Created from the Bronze table's own schema,
--    so the columns and their order match exactly and the view in
--    section 2 can UNION the two without naming a column.
-- ------------------------------------------------------------
CREATE OR REPLACE TABLE olist.analytics.stg_late_orders
COMMENT 'Dev fixture. Late-arriving order rows in the shape of olist.raw.orders: three new orders and one whose status changed.'
AS SELECT * FROM olist.raw.orders WHERE false;

-- Three orders that arrived after the last build. Each one copies a
-- real row so its customer_id is a customer that exists (fact_orders
-- inner joins silver_customers), then overrides everything that makes
-- it a new, still undelivered order. They are bought inside the full
-- month window and promised before it ends, so they are judged and
-- counted by gold_months without tripping check 21, which fails on a
-- judged order promised after 2018-08-31.
--
-- They have no item lines on purpose: items join LEFT into fact_orders,
-- so the orders still land there with item_count 0, and the fixture
-- stays as small as it can be.
INSERT INTO olist.analytics.stg_late_orders BY NAME
SELECT
  t.* EXCEPT (n, order_id, order_status, order_purchase_timestamp, order_approved_at,
              order_delivered_carrier_date, order_delivered_customer_date,
              order_estimated_delivery_date, _source_file),
  concat('devtest-new-', lpad(CAST(t.n AS STRING), 2, '0'))  AS order_id,
  'shipped'                                                  AS order_status,
  '2018-08-10 09:00:00'                                      AS order_purchase_timestamp,
  '2018-08-10 09:20:00'                                      AS order_approved_at,
  '2018-08-12 14:00:00'                                      AS order_delivered_carrier_date,
  CAST(NULL AS STRING)                                       AS order_delivered_customer_date,
  '2018-08-28 00:00:00'                                      AS order_estimated_delivery_date,
  'dev fixture: sql/11_dev_fixture.sql'                      AS _source_file
FROM (SELECT *, ROW_NUMBER() OVER (ORDER BY order_id) AS n
      FROM olist.raw.orders
      WHERE order_status = 'delivered'
        AND order_purchase_timestamp < '2018-08-01') AS t
WHERE t.n <= 3;

-- One order already in the last build, whose delivery has now been
-- recorded: it was shipped and undelivered, so the build before this
-- one counted it as broken (is_broken is 1 when a judged order has no
-- delivery date). It is now delivered three days after the carrier
-- took it, and still inside the promise, so the upsert has to turn it
-- from broken to kept. Keeping its order_id is the point: the MERGE
-- must update this row, not insert a second one.
--
-- The row is chosen by rule rather than written out, so it is a real
-- order of this warehouse and the file needs no id hard-coded in it.
-- ORDER BY order_id makes the choice the same on every run.
INSERT INTO olist.analytics.stg_late_orders BY NAME
SELECT
  t.* EXCEPT (order_status, order_delivered_customer_date, _source_file),
  'delivered'                                                        AS order_status,
  date_format(try_to_timestamp(t.order_delivered_carrier_date) + INTERVAL 3 DAYS,
              'yyyy-MM-dd HH:mm:ss')                                 AS order_delivered_customer_date,
  'dev fixture: sql/11_dev_fixture.sql'                              AS _source_file
FROM (SELECT * FROM olist.raw.orders
      WHERE order_status = 'shipped'
        AND order_delivered_carrier_date IS NOT NULL
        AND try_to_timestamp(order_purchase_timestamp) >= TIMESTAMP '2017-01-01'
        AND try_to_timestamp(order_purchase_timestamp) <  TIMESTAMP '2018-09-01'
        -- delivered inside the promise, so the change is visible as a
        -- broken promise turning into a kept one
        AND try_to_timestamp(order_delivered_carrier_date) + INTERVAL 3 DAYS
            <= try_to_timestamp(order_estimated_delivery_date)
      ORDER BY order_id
      LIMIT 1) AS t;

-- ------------------------------------------------------------
-- 2. What the build reads instead of olist.raw.orders. An order the
--    fixture restates is taken from Bronze and given by the fixture,
--    so the view holds one row per order_id and the duplicate that
--    check 25 looks for cannot come from here.
-- ------------------------------------------------------------
CREATE OR REPLACE VIEW olist.analytics.raw_orders_plus_late
COMMENT 'Dev fixture. olist.raw.orders with the late-arriving rows of stg_late_orders applied: new orders added, restated orders replaced.'
AS
SELECT * FROM olist.raw.orders
WHERE order_id NOT IN (SELECT order_id FROM olist.analytics.stg_late_orders)
UNION ALL
SELECT * FROM olist.analytics.stg_late_orders;

-- ------------------------------------------------------------
-- 3. What the fixture expects, written down before the build runs, so
--    the report after it can be checked against something rather than
--    read off the same query that produced it.
-- ------------------------------------------------------------
CREATE OR REPLACE TABLE olist.analytics.dev_fixture_expectations
COMMENT 'Dev fixture. One row per fixture order: whether it is new or restated, and its status before and after.'
AS
SELECT
  s.order_id,
  CASE WHEN r.order_id IS NULL THEN 'new (expect an insert)'
       ELSE 'already built (expect an update)' END AS kind,
  r.order_status                                   AS status_before,
  s.order_status                                   AS status_after,
  r.order_delivered_customer_date                  AS delivered_before,
  s.order_delivered_customer_date                  AS delivered_after
FROM olist.analytics.stg_late_orders AS s
LEFT JOIN olist.raw.orders AS r ON r.order_id = s.order_id;

SELECT * FROM olist.analytics.dev_fixture_expectations ORDER BY kind, order_id;

-- ------------------------------------------------------------
-- 4. The gate, in the style of 06_checks.sql section 4. The second
--    insert picks its row by rule, so it could match nothing if this
--    warehouse holds no shipped order that fits. The run stops here
--    rather than reporting an incremental test that silently tested
--    three inserts and no update.
-- ------------------------------------------------------------
SELECT CASE
         WHEN n_new = 3 AND n_changed = 1
           THEN concat('fixture ready: ', n_new, ' new orders and ', n_changed, ' changed status')
         ELSE raise_error(concat('the fixture holds ', n_new, ' new orders and ', n_changed,
              ' changed, expected 3 and 1: the incremental test would not test what it claims'))
       END AS fixture
FROM (SELECT COUNT_IF(kind LIKE 'new%') AS n_new, COUNT_IF(kind LIKE 'already%') AS n_changed
      FROM olist.analytics.dev_fixture_expectations);
