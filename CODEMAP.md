# CODEMAP

Navigation map for the Olist MGTA 457 project. Read this before opening files.

built-at: 7b6124d (2026-11-29)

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
| Run SQL against the warehouse | `tools/run_dbx.py` |
| Test the MERGE upserts safely | `tools/run_dev_test.sh` → `sql/11_dev_fixture.sql` |
| Understand the data model | `docs/design_doc.md`, `docs/data_dictionary.md` |
| See the whole pipeline in order | `README.md`, "How to run it" |
| Know what changed and why | `docs/ai_usage.md` (one row per working session) |

## The pipeline, in run order

| File | Lines | What it does |
|---|---:|---|
| `sql/00_setup.sql` | 33 | Catalog `olist`, schemas `raw` and `analytics`, the landing volume |
| `sql/01_load_raw.sql` | 117 | Bronze. 13 source files → `olist.raw.*`, every column text. `CREATE OR REPLACE` by design |
| `sql/02_profile_bronze.sql` | 349 | Read-only. 23 profiling queries with expected values |
| `sql/03_silver.sql` | 639 | Silver. 31 cleaning rules, 11 tables, 1 quarantine |
| `sql/04_gold.sql` | 774 | Gold. 2 facts, 4 dimensions, 3 rule tables; section 10 declares 9 PK + 15 FK |
| `sql/05_metric_view.sql` | 238 | `delivery_metrics`, the measures the dashboards call |
| `sql/06_checks.sql` | 806 | 26 pipeline checks, rule counts, 56 design-doc numbers, and the gate |
| `sql/07_dashboard_views.sql` | 108 | Five display views so dashboards do no arithmetic |
| `sql/08_robustness.sql` | 159 | Read-only. Sensitivity adjustments, not claimed in the deck |
| `sql/09_alert_sp_rj.sql` | 47 | The São Paulo → Rio alert query |

### Dev-only (never run against `olist.analytics`)

| File | Lines | What it does |
|---|---:|---|
| `sql/10_rerun_test.sql` | 117 | Read-only. Row and key counts of all 20 upserted tables + Delta history |
| `sql/11_dev_fixture.sql` | 157 | Late-arriving rows: 3 new orders, 1 changed status, in a dev staging table |
| `sql/12_dev_incremental_report.sql` | 93 | Insert-vs-update per fixture order; errors on a duplicate `order_id` |

`run_dbx.py` refuses any file whose name contains "dev" unless `--schema` is given.

## How the Silver/Gold build works now (the `merge-upserts` branch)

**16 tables are upserted** — all 11 Silver, plus `dim_state`, `dim_seller`,
`dim_product`, `fact_orders`, `fact_order_items` — with three statements each:

```
CREATE OR REPLACE VIEW  olist.analytics.src_<table>   -- the SELECT, held once
CREATE TABLE IF NOT EXISTS olist.analytics.<table>    -- first build only, empty
AS SELECT * FROM src_<table> WHERE false
MERGE WITH SCHEMA EVOLUTION INTO <table>              -- every build
  USING src_<table> ON <natural key>
  WHEN MATCHED THEN UPDATE SET * WHEN NOT MATCHED THEN INSERT *
```

`WITH SCHEMA EVOLUTION` is required: `CREATE TABLE IF NOT EXISTS` never alters an
existing table, so adding a column to a SELECT would otherwise fail the next build.
Check 26 catches the reverse — a column dropped from a SELECT that evolution left
behind in the table.

**5 tables are rebuilt** with `CREATE OR REPLACE TABLE`: `gold_months`,
`gold_routes`, `gold_states`, `dim_date` (every row is recalculated over the whole
fact table on each build anyway, and an upsert would let a vanished month/route/
state linger), plus `quarantine` (no key of its own).

An upsert **never deletes**, so changing a rule or definition leaves rows written
under the old one behind; `03_silver.sql` and `04_gold.sql` each carry a
`DROP TABLE` reset list for the upserted tables only.

## Tooling

| File | Lines | What it does |
|---|---:|---|
| `tools/run_dbx.py` | 168 | Sends SQL statement by statement. Flags: `--schema`, `--sub OLD=NEW`, `--dry-run`. Guard refuses writes outside the named schema |
| `tools/test_run_dbx.py` | 159 | Offline checks of the rewriting and the guard. `python3 tools/test_run_dbx.py` |
| `tools/run_dev_test.sh` | 95 | Whole dev test: fixture → 3 builds → counts → diff |
| `tools/build_data_dictionary.py` | 320 | Generates `docs/data_dictionary.md` from the live catalog |
| `tools/deploy_job.py` / `deploy_dashboards.py` / `deploy_genie.py` | ~100 ea | Push job, dashboards, Genie space |
| `tools/draw_lineage.py` / `draw_sketches.py` | ~160 | Generate `docs/img/*.png` |
| `tools/export_word.py` / `deck/` / `make_submission.py` | ~280 | Deliverables |
| `dashboards/build_dashboards.py` | 445 | Generates the three `.lvdash.json` files |

`run_dbx.py` hardcodes `WH = "667de8a20d9687ca"` and `PROFILE = "chord"`. Both are
workspace-specific; change them there, not per file.

## Boundaries, conventions and gotchas

- **A statement ends at a line whose code ends in `;`.** No SQL string in this
  repo may end a line with `;` or `run_dbx.py` will split it wrongly.
- **Every SQL file carries a header block**: File / Owner / Purpose / Run / AI use
  / Reviewed and understood by. Keep it, and keep the AI use line.
- **`docs/ai_usage.md` gets one row per working session.** Required by the course.
- **No data files and no credentials in git** — see `.gitignore`. `.dev_test_out/`
  (warehouse rows from dev runs) is ignored.
- **Python is ruff-clean**; a hook lints changed files and blocks on failure.
- Checks are the contract: `06_checks.sql` ends in a gate that raises an error if
  any check is not PASS, and the rebuild job refreshes dashboards only after it.
- Genie reads 4 named tables (`delivery_metrics`, `gold_months`, `gold_states`,
  `route_list`), not the whole schema, so new `src_` views are not exposed to it.

## Docs

`CONTEXT.md` (how the project works now) · `README.md` (how to run it) ·
`docs/design_doc.md` (the question and the model) · `docs/data_dictionary.md`
(generated) · `docs/lineage.md` · `docs/metric_dictionary.md` ·
`docs/data_quality_log.md` (the 31 rules) · `docs/sources.md` (file hashes) ·
`docs/ai_usage.md` (AI log).
