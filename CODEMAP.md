# CODEMAP

Navigation map for the Olist MGTA 457 project. Read this before opening files.

Written 2026-11-29 by Merna in her fork; updated 2026-12-02 for the team repository.

## What this repo is

A Databricks lakehouse pipeline over the Olist Brazilian marketplace data, plus
the IBGE state population. Bronze (`olist.raw`) → Silver → Gold → metric view →
three dashboards, a Genie space, a scheduled job and an alert. The business
question is the delivery promise: how often Olist misses the date it promised
the customer, where, and what it costs.

Everything runs as SQL files sent through the Databricks CLI by `tools/run_dbx.py`.
There is no application to build and no server to start.

## Entry points

| I want to… | Start here |
|---|---|
| See the whole pipeline in order | `README.md`, "How to run it" |
| Run SQL against the warehouse | `tools/run_dbx.py` |
| See the MERGE at work on a later extract | `tools/replay_merge.py` → `sql/10_merge_replay.sql`, results in `docs/merge_replay.md` |
| Understand the data model | `docs/design_doc.md`, `docs/data_dictionary.md` |
| Check the project against the rubric | `docs/rubric_check.md` |
| Plan the live walkthrough | `docs/walkthrough_plan.md` |
| Rebuild the dashboards in Tableau | `tableau_data/BUILD_GUIDE.md` |
| Know what changed and why | `docs/ai_usage.md` (one row per working session) |
| Know who built and reviewed what | `docs/contribution_log.md` |

## The pipeline, in run order

| File | Lines | What it does |
|---|---:|---|
| `sql/00_setup.sql` | 33 | Catalog `olist`, schemas `raw` and `analytics`, the landing volume |
| `sql/01_load_raw.sql` | 117 | Bronze. 13 source files → `olist.raw.*`, every column text. `CREATE OR REPLACE` by design |
| `sql/02_profile_bronze.sql` | 349 | Read-only. 23 profiling queries with expected values |
| `sql/03_silver.sql` | 542 | Silver. 31 cleaning rules, 11 tables, 1 quarantine; the four order tables are kept up to date with MERGE |
| `sql/04_gold.sql` | 708 | Gold. 2 facts (MERGEd), 4 dimensions, 3 rule tables; declares 9 PK + 15 FK |
| `sql/05_metric_view.sql` | 238 | `delivery_metrics`, the measures the dashboards call |
| `sql/06_checks.sql` | ~840 | 26 pipeline checks, rule counts, design-doc numbers, and the gate |
| `sql/07_dashboard_views.sql` | 233 | Display views (incl. item performance and the days-later parameter) so dashboards do no arithmetic |
| `sql/08_robustness.sql` | 159 | Read-only. Sensitivity adjustments, not claimed in the deck |
| `sql/09_alert_sp_rj.sql` | 47 | The São Paulo → Rio alert query |
| `sql/10_merge_replay.sql` | 93 | Replays a later extract so the MERGE has updates and late records to apply |
| `sql/11_review_topics.sql` | 125 | Labels the 1-2 star reviews with `ai_classify` |

## How the MERGE works

Six tables are merged instead of rebuilt: `silver_orders`, `silver_order_items`,
`silver_order_payments`, `silver_order_reviews`, `fact_orders` and
`fact_order_items`. Each has a `stg_` view that types the rows, a
`CREATE TABLE IF NOT EXISTS` that makes the table empty the first time, and a
`MERGE INTO` with three branches:

```
WHEN MATCHED AND <something changed> THEN UPDATE SET *
WHEN NOT MATCHED                     THEN INSERT *
WHEN NOT MATCHED BY SOURCE           THEN DELETE
```

The last branch means the MERGE **does delete** a row that is no longer in the
source, so a merged table always ends up equal to a full rebuild. The other
tables are rebuilt with `CREATE OR REPLACE TABLE` on every run.

Two checks guard the merge:

- **Check 25**: each merged table equals a full rebuild, with no row missing,
  extra, out of date or repeated.
- **Check 26** (schema drift): each merged table holds exactly the columns of
  its staging view. The tables are made once and then only merged, so a column
  added to or dropped from a `stg_` SELECT is not carried into the table by
  itself; check 26 names every such column.

## Tooling

| File | What it does |
|---|---|
| `tools/run_dbx.py` | Sends SQL statement by statement through the Databricks CLI (profile `chord`) |
| `tools/replay_merge.py` | Runs the MERGE replay and writes `docs/merge_replay.md` |
| `tools/save_fallback.py` | Saves a demo-day snapshot of every dashboard widget outside the repo |
| `tools/build_data_dictionary.py` | Generates `docs/data_dictionary.md` from the live catalog |
| `tools/deploy_job.py` / `deploy_dashboards.py` / `deploy_genie.py` | Push job, dashboards, Genie space |
| `tools/draw_lineage.py` / `draw_sketches.py` | Generate `docs/img/*.png` |
| `tools/export_word.py` / `deck/` / `make_submission.py` | Deliverables |
| `dashboards/build_dashboards.py` | Generates the three `.lvdash.json` files |

## Boundaries, conventions and gotchas

- **A statement ends at a line whose code ends in `;`.** No SQL string in this
  repo may end a line with `;` or `run_dbx.py` will split it wrongly.
- **Every SQL file carries a header block**: File / Owner / Purpose / Run / AI use
  / Reviewed and understood by. Keep it, and keep the AI use line.
- **`docs/ai_usage.md` gets one row per working session.** Required by the course.
- **No data files and no credentials in git**, see `.gitignore`.
- Checks are the contract: `06_checks.sql` ends in a gate that raises an error if
  any check is not PASS, and the rebuild job refreshes dashboards only after it.

## Docs

`README.md` (how to run it) · `docs/design_doc.md` (the question and the model) ·
`docs/data_dictionary.md` (generated) · `docs/lineage.md` ·
`docs/metric_dictionary.md` · `docs/data_quality_log.md` (the 31 rules) ·
`docs/sources.md` (file hashes) · `docs/ai_usage.md` (AI log) ·
`docs/walkthrough_plan.md` · `docs/contribution_log.md`.
