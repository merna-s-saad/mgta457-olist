-- ============================================================
-- MGTA 457 | Olist marketplace project
-- File:     13_publish.sql
-- Owner:    Merna
-- Purpose:  Publish a build that passed every check. Copies each of
--           the 21 Silver and Gold tables from olist.analytics_staging
--           into olist.analytics, then declares the 15 foreign keys
--           again, then proves the result.
-- Run:      NEVER on its own. tools/publish_gate.sh runs it, and only
--           after 06_checks.sql has passed all 26 checks against the
--           staging schema. Run by hand it would publish whatever
--           staging happens to hold, checked or not:
--
--             bash tools/publish_gate.sh
--
--           It is sent with --schema analytics, which arms the guard in
--           run_dbx.py: this file may write to olist.analytics and to
--           nothing else, so a typo cannot reach raw or staging.
--
-- Why DEEP CLONE and not MERGE:
--   A MERGE from staging into analytics cannot delete. A row that
--   staging no longer holds would stay in analytics, so what the 26
--   checks passed on and what the dashboards read would drift apart,
--   and the gate would be publishing something it never checked.
--   DEEP CLONE makes the table in analytics exactly the table in
--   staging: same rows, nothing left over. It replaces one table at a
--   time, and on a later run Delta copies only the files that changed.
--   A SHALLOW CLONE would be faster still, but it only copies metadata
--   and leaves analytics reading staging's data files, so rebuilding
--   staging would pull the ground out from under the published tables.
--
--   The incremental load is not lost by this. Staging is the table the
--   MERGE upserts into and it persists between builds, so a late or
--   corrected row still updates in place there; the clone is only how
--   a checked build reaches the schema everything reads.
--
-- What a clone carries: the data and the primary key, which Delta
--   renames to the target. The foreign keys are NOT carried, which
--   section 2 below puts back. Tested on this warehouse before the
--   file was written.
-- AI use:   Drafted with Claude (Anthropic), 2026-11-29, with the
--           staging gate (see docs/ai_usage.md). Section 2 is
--           generated from section 10 of 04_gold.sql, so the two
--           cannot drift.
--           Reviewed and understood by: TODO name
-- ============================================================

-- ------------------------------------------------------------
-- 1. The tables. Every one is replaced, so a row that staging has
--    dropped does not survive in analytics. They are all cloned
--    before any key is declared in section 2: replacing a table
--    drops the foreign keys that point at it, so declaring them
--    earlier would undo half of them.
-- ------------------------------------------------------------
CREATE OR REPLACE TABLE olist.analytics.silver_states DEEP CLONE olist.analytics_staging.silver_states;
CREATE OR REPLACE TABLE olist.analytics.silver_geolocation DEEP CLONE olist.analytics_staging.silver_geolocation;
CREATE OR REPLACE TABLE olist.analytics.silver_customers DEEP CLONE olist.analytics_staging.silver_customers;
CREATE OR REPLACE TABLE olist.analytics.silver_sellers DEEP CLONE olist.analytics_staging.silver_sellers;
CREATE OR REPLACE TABLE olist.analytics.silver_products DEEP CLONE olist.analytics_staging.silver_products;
CREATE OR REPLACE TABLE olist.analytics.silver_orders DEEP CLONE olist.analytics_staging.silver_orders;
CREATE OR REPLACE TABLE olist.analytics.silver_order_items DEEP CLONE olist.analytics_staging.silver_order_items;
CREATE OR REPLACE TABLE olist.analytics.silver_order_payments DEEP CLONE olist.analytics_staging.silver_order_payments;
CREATE OR REPLACE TABLE olist.analytics.silver_order_reviews DEEP CLONE olist.analytics_staging.silver_order_reviews;
CREATE OR REPLACE TABLE olist.analytics.silver_leads DEEP CLONE olist.analytics_staging.silver_leads;
CREATE OR REPLACE TABLE olist.analytics.silver_closed_deals DEEP CLONE olist.analytics_staging.silver_closed_deals;
CREATE OR REPLACE TABLE olist.analytics.quarantine DEEP CLONE olist.analytics_staging.quarantine;
CREATE OR REPLACE TABLE olist.analytics.dim_state DEEP CLONE olist.analytics_staging.dim_state;
CREATE OR REPLACE TABLE olist.analytics.dim_seller DEEP CLONE olist.analytics_staging.dim_seller;
CREATE OR REPLACE TABLE olist.analytics.dim_product DEEP CLONE olist.analytics_staging.dim_product;
CREATE OR REPLACE TABLE olist.analytics.dim_date DEEP CLONE olist.analytics_staging.dim_date;
CREATE OR REPLACE TABLE olist.analytics.fact_orders DEEP CLONE olist.analytics_staging.fact_orders;
CREATE OR REPLACE TABLE olist.analytics.fact_order_items DEEP CLONE olist.analytics_staging.fact_order_items;
CREATE OR REPLACE TABLE olist.analytics.gold_months DEEP CLONE olist.analytics_staging.gold_months;
CREATE OR REPLACE TABLE olist.analytics.gold_routes DEEP CLONE olist.analytics_staging.gold_routes;
CREATE OR REPLACE TABLE olist.analytics.gold_states DEEP CLONE olist.analytics_staging.gold_states;

-- ------------------------------------------------------------
-- 2. The 15 foreign keys, which a clone does not carry. Dropped
--    first so a rerun does not fail on a key that is already there.
--    The primary keys need no statement: the clone brings each one
--    with it, under the target table's name.
-- ------------------------------------------------------------
ALTER TABLE olist.analytics.fact_orders DROP CONSTRAINT IF EXISTS fact_orders_customer_state_fk;
ALTER TABLE olist.analytics.fact_orders DROP CONSTRAINT IF EXISTS fact_orders_seller_state_fk;
ALTER TABLE olist.analytics.fact_orders DROP CONSTRAINT IF EXISTS fact_orders_seller_fk;
ALTER TABLE olist.analytics.fact_orders DROP CONSTRAINT IF EXISTS fact_orders_purchase_date_fk;
ALTER TABLE olist.analytics.fact_orders DROP CONSTRAINT IF EXISTS fact_orders_promised_date_fk;
ALTER TABLE olist.analytics.fact_orders DROP CONSTRAINT IF EXISTS fact_orders_delivered_date_fk;
ALTER TABLE olist.analytics.fact_order_items DROP CONSTRAINT IF EXISTS fact_order_items_order_fk;
ALTER TABLE olist.analytics.fact_order_items DROP CONSTRAINT IF EXISTS fact_order_items_product_fk;
ALTER TABLE olist.analytics.fact_order_items DROP CONSTRAINT IF EXISTS fact_order_items_seller_fk;
ALTER TABLE olist.analytics.fact_order_items DROP CONSTRAINT IF EXISTS fact_order_items_seller_state_fk;
ALTER TABLE olist.analytics.fact_order_items DROP CONSTRAINT IF EXISTS fact_order_items_customer_state_fk;
ALTER TABLE olist.analytics.fact_order_items DROP CONSTRAINT IF EXISTS fact_order_items_purchase_date_fk;
ALTER TABLE olist.analytics.gold_routes DROP CONSTRAINT IF EXISTS gold_routes_seller_state_fk;
ALTER TABLE olist.analytics.gold_routes DROP CONSTRAINT IF EXISTS gold_routes_customer_state_fk;
ALTER TABLE olist.analytics.gold_states DROP CONSTRAINT IF EXISTS gold_states_state_fk;

ALTER TABLE olist.analytics.fact_orders ADD CONSTRAINT fact_orders_customer_state_fk FOREIGN KEY (customer_state) REFERENCES olist.analytics.dim_state (state);
ALTER TABLE olist.analytics.fact_orders ADD CONSTRAINT fact_orders_seller_state_fk FOREIGN KEY (seller_state) REFERENCES olist.analytics.dim_state (state);
ALTER TABLE olist.analytics.fact_orders ADD CONSTRAINT fact_orders_seller_fk FOREIGN KEY (seller_id) REFERENCES olist.analytics.dim_seller (seller_id);
ALTER TABLE olist.analytics.fact_orders ADD CONSTRAINT fact_orders_purchase_date_fk FOREIGN KEY (purchase_date) REFERENCES olist.analytics.dim_date (date_key);
ALTER TABLE olist.analytics.fact_orders ADD CONSTRAINT fact_orders_promised_date_fk FOREIGN KEY (promised_date) REFERENCES olist.analytics.dim_date (date_key);
ALTER TABLE olist.analytics.fact_orders ADD CONSTRAINT fact_orders_delivered_date_fk FOREIGN KEY (delivered_date) REFERENCES olist.analytics.dim_date (date_key);
ALTER TABLE olist.analytics.fact_order_items ADD CONSTRAINT fact_order_items_order_fk FOREIGN KEY (order_id) REFERENCES olist.analytics.fact_orders (order_id);
ALTER TABLE olist.analytics.fact_order_items ADD CONSTRAINT fact_order_items_product_fk FOREIGN KEY (product_id) REFERENCES olist.analytics.dim_product (product_id);
ALTER TABLE olist.analytics.fact_order_items ADD CONSTRAINT fact_order_items_seller_fk FOREIGN KEY (seller_id) REFERENCES olist.analytics.dim_seller (seller_id);
ALTER TABLE olist.analytics.fact_order_items ADD CONSTRAINT fact_order_items_seller_state_fk FOREIGN KEY (seller_state) REFERENCES olist.analytics.dim_state (state);
ALTER TABLE olist.analytics.fact_order_items ADD CONSTRAINT fact_order_items_customer_state_fk FOREIGN KEY (customer_state) REFERENCES olist.analytics.dim_state (state);
ALTER TABLE olist.analytics.fact_order_items ADD CONSTRAINT fact_order_items_purchase_date_fk FOREIGN KEY (purchase_date) REFERENCES olist.analytics.dim_date (date_key);
ALTER TABLE olist.analytics.gold_routes ADD CONSTRAINT gold_routes_seller_state_fk FOREIGN KEY (seller_state) REFERENCES olist.analytics.dim_state (state);
ALTER TABLE olist.analytics.gold_routes ADD CONSTRAINT gold_routes_customer_state_fk FOREIGN KEY (customer_state) REFERENCES olist.analytics.dim_state (state);
ALTER TABLE olist.analytics.gold_states ADD CONSTRAINT gold_states_state_fk FOREIGN KEY (state) REFERENCES olist.analytics.dim_state (state);

-- ------------------------------------------------------------
-- 3. Prove the publish. Every table has to hold exactly what the
--    checked staging table holds, and the star schema has to be
--    declared again in full: 9 primary keys and 15 foreign keys.
--    Anything else stops the run, in the style of 06_checks.sql.
-- ------------------------------------------------------------
WITH counted AS (
  SELECT 'silver_orders' AS t, (SELECT COUNT(*) FROM olist.analytics.silver_orders) AS a,
         (SELECT COUNT(*) FROM olist.analytics_staging.silver_orders) AS b
  UNION ALL SELECT 'silver_order_items', (SELECT COUNT(*) FROM olist.analytics.silver_order_items),
         (SELECT COUNT(*) FROM olist.analytics_staging.silver_order_items)
  UNION ALL SELECT 'fact_orders', (SELECT COUNT(*) FROM olist.analytics.fact_orders),
         (SELECT COUNT(*) FROM olist.analytics_staging.fact_orders)
  UNION ALL SELECT 'fact_order_items', (SELECT COUNT(*) FROM olist.analytics.fact_order_items),
         (SELECT COUNT(*) FROM olist.analytics_staging.fact_order_items)
  UNION ALL SELECT 'gold_routes', (SELECT COUNT(*) FROM olist.analytics.gold_routes),
         (SELECT COUNT(*) FROM olist.analytics_staging.gold_routes)
  UNION ALL SELECT 'gold_states', (SELECT COUNT(*) FROM olist.analytics.gold_states),
         (SELECT COUNT(*) FROM olist.analytics_staging.gold_states)
  UNION ALL SELECT 'gold_months', (SELECT COUNT(*) FROM olist.analytics.gold_months),
         (SELECT COUNT(*) FROM olist.analytics_staging.gold_months)
  UNION ALL SELECT 'quarantine', (SELECT COUNT(*) FROM olist.analytics.quarantine),
         (SELECT COUNT(*) FROM olist.analytics_staging.quarantine)
),
k AS (
  SELECT COUNT_IF(constraint_type = 'PRIMARY KEY') AS pk,
         COUNT_IF(constraint_type = 'FOREIGN KEY') AS fk
  FROM olist.information_schema.table_constraints WHERE table_schema = 'analytics'
)
SELECT CASE
         WHEN bad = 0 AND pk = 9 AND fk = 15
           THEN concat('published: ', n, ' tables match staging, ', pk, ' primary and ', fk, ' foreign keys declared')
         ELSE raise_error(concat('the publish is not right: ', bad, ' of ', n,
              ' tables differ from staging, ', pk, ' primary and ', fk, ' foreign keys declared, expected 9 and 15'))
       END AS publish
FROM (SELECT COUNT(*) AS n, COUNT_IF(a <> b) AS bad FROM counted) CROSS JOIN k;
