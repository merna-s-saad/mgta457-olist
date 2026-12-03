# Lineage map

Every number on the dashboards comes from 13 source files through the SQL scripts 00 to 07 (and 11 for the AI labels), and every step is a table or view you can open in Catalog Explorer, whose Lineage tab draws the same links. Read the map from left to right.

![Lineage: sources, Bronze, Silver, Gold, metrics and checks, then the dashboards, the Genie space and the alert](img/lineage.png "width=6.5")

## Table by table

| Step | Script | Reads | Writes | Grain |
| --- | --- | --- | --- | --- |
| Setup | `00_setup.sql` | nothing | catalog `olist`, schemas `raw` and `analytics`, volume `landing_zone` | |
| Bronze | `01_load_raw.sql` | the 13 files in the volume | 13 tables in `olist.raw`, every CSV column as text | as delivered |
| Profile | `02_profile_bronze.sql` | `olist.raw` | nothing (read-only, 23 queries with expected values) | |
| Silver | `03_silver.sql` | `olist.raw` | `stg_` views (typing and the quarantine rules), 11 `silver_` tables (the other rules; the four order tables kept up to date with MERGE), `quarantine` | one row per source key |
| Gold | `04_gold.sql` | Silver | `fact_orders` (with two flags read from the review text) and `fact_order_items`, MERGEd from the staging views `stg_fact_orders` and `stg_fact_order_items`; `dim_date`, `dim_state`, `dim_seller`, `dim_product`, `gold_months`, `gold_routes`, `gold_states`, and their primary and foreign keys | order; item line; day; state; seller; product; month; route; state |
| Metrics | `05_metric_view.sql` | `fact_orders`, joined to `dim_state` twice (customer and seller) and to `dim_date` | `delivery_metrics` | formulas, not rows |
| Checks | `06_checks.sql` | raw, Silver, Gold, metric view | `pipeline_checks`, `silver_rule_counts`, `design_doc_numbers` | one row per check, rule or number |
| Dashboard views | `07_dashboard_views.sql` | Gold, the metric view and the quarantine | `route_list`, `state_view`, `region_fairness`, `category_view`, `promise_shift`, `deliveries_per_month`, `quarantine_summary`; a last statement stops the job if `promise_shift` disagrees with the metric view | route; state; region; category; region and days added; month; reason |
| Dashboards | `dashboards/build_dashboards.py` | the metric view, the 07 views, the check views `pipeline_checks` and `silver_rule_counts`, and `review_topic_share` | three published AI/BI dashboards, each linked to the Genie space | |
| Robustness | `08_robustness.sql` | Gold, and the review text in Silver | nothing (read-only: 2 queries with expected values, and 2 samples of reviews to read by hand) | |
| MERGE replay | `10_merge_replay.sql`, run by `tools/replay_merge.py` | the four Silver order tables | takes them back to an extract of August 1, 2018, runs `03_silver.sql` twice and compares each table with its own earlier version; writes `docs/merge_replay.md` | |
| Review topics | `11_review_topics.sql` | `fact_orders`, the review text in Silver | `review_topics` (one label per 1-2 star review with text, from `ai_classify`), `review_topic_share` | review |
| Rebuild job | `jobs/olist_rebuild.json`, deployed by `tools/deploy_job.py` | the SQL files 03 to 07 | runs them in order, then refreshes the three dashboards; every Monday at 6:00 Pacific time | |
| Alert | `09_alert_sp_rj.sql` and `jobs/alert_sp_rj.json`, deployed by `tools/deploy_job.py` | the metric view and `gold_months` | an email to the owner when Sao Paulo to Rio breaks at least twice the national rate in the latest month; every Monday at 7:00 | one row |
| Genie space | `genie/ask_olist.json`, deployed by `tools/deploy_genie.py` | the metric view, `route_list`, `gold_states`, `gold_months` | answers to questions in plain English, with the SQL Genie ran | |

The dashboards read only the metric view, the views of `07_dashboard_views.sql`, two check views from `06_checks.sql` and `review_topic_share`. They do no calculation: every rate a filter changes is a measure in `delivery_metrics`, and every rule (busy months, fix type, per-resident measures) is a column in Gold. On every build, check 22 compares the judged and broken orders behind each stored month, route and state rate, and each route's busy-month split, with the metric view. The Genie space and the alert read the same metric view, so a rate they report has the definition the dashboards use.

## Why Gold has this shape

The grain follows the questions. A promise is made and judged once per order, so `fact_orders` has one row per order, with everything a filter or a chart needs about it already joined in at that grain (route, latest review, flags), so no dashboard ever joins two grains and repeats an order. Sellers and products belong to item lines, so they live in `fact_order_items`. The dimensions carry what readers filter by: date, state with its region and population, seller, product. What is not stored is just as deliberate: a rate cannot be summed after it is computed, so every rate a filter must change is a formula in the metric view, recalculated for each filter. Only results that compare a group with all orders are pre-aggregated into small Gold tables: the busy months (each month against the median month), the routes (each route against the national rate, with its fix type) and the states (per resident). They must not move with a filter, they are cheap to rebuild, and check 22 ties them back to the metric view on every build. The views of `07_dashboard_views.sql` only pick, rename and round.

## The star schema, declared

The Gold tables declare their keys in Unity Catalog: 9 primary keys and 15 foreign keys (`04_gold.sql`, section 10). Catalog Explorer draws the star from them; below, the item fact points to the order fact and to the product, seller, state and date dimensions. Unity Catalog does not enforce declared keys, so check 14 tests them on every build.

![The star schema as Catalog Explorer draws it from the declared keys](img/star_schema.png "width=4.2")

## The rebuild job

The job `Olist rebuild: Silver to dashboards` runs the SQL files 03 to 07 in order on the SQL warehouse, then refreshes the three published dashboards. Files 03 and 04 MERGE the order tables, so a run on unchanged data changes no row: on 2026-12-02 the job ran twice in a row, and each table's history in Catalog Explorer shows both MERGEs with 0 rows inserted, updated or deleted. The last statement of `06_checks.sql` is a gate: it fails when any pipeline check is not PASS, and a failed task stops the tasks after it, so the dashboard views and the refresh never run on a build that failed a check. The gate does not undo the tables already rebuilt. The job runs every Monday at 6:00 Pacific time, so new data would reach the dashboards without anyone starting it, and emails its owner when a task fails; run it by hand after a change to the SQL.

![A run of the rebuild job: every task succeeded](img/job_run.png "width=6.5")

An hour later, at 7:00, a Databricks SQL alert runs `09_alert_sp_rj.sql`. It divides Sao Paulo to Rio's broken-promise rate in the latest month by the national rate in that month, and emails the owner when the result is 2 or more, the yardstick of the busy-month rule. Under 100 judged orders on the route it returns no row, which the alert reads as OK. On past months it would have fired for orders bought from November 2017 to March 2018 (2.2 to 3.6 times the national rate); for August 2018 it reads 0.87.

## Tracing one number back

The headline 8.6% on Dashboard 1, the share of judged orders whose promise broke:

1. The card asks the metric view for `MEASURE(broken_rate)`, defined as `SUM(is_broken) / SUM(is_judged)` over `fact_orders`.
2. In `fact_orders`, `is_judged` is true for 95,901 orders: bought from January 2017, promised by August 31, 2018, not canceled or unavailable, and not one of the 8 delivered orders without a delivery date. `is_broken` is 1 for 8,227 of them: delivered on a later calendar day than promised, or not delivered.
3. `fact_orders` takes the order, its dates and its status from `silver_orders`, where `stg_orders` read the five dates as timestamps and the promised date as a day (rule 3), and flagged the 8 orders (rule 4).
4. `silver_orders` comes from `olist.raw.orders`, the file `olist_orders_dataset.csv` exactly as downloaded from Kaggle (SHA-256 in `docs/sources.md`).

Check 19 of `pipeline_checks` confirms the metric view and `fact_orders` agree (95,901 judged, 8,227 broken), and `design_doc_numbers` confirms the 8.6% printed in the design document.
