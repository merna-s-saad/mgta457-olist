# CONTEXT.md — MGTA 457 Olist project

updated-at: 3dce9a2 (plus uncommitted work on branch `merge-upserts`, 2026-11-28)

## What this folder is

`/Users/mernasalama/Desktop/Test 1/MSBA_classes/MGTA_457` **is itself the git repo**. On
2026-11-28 the folder was empty and `https://github.com/merna-s-saad/mgta457-olist` was
cloned directly into it (`git clone <url> .`), not into a `mgta457-olist/` subfolder.

- Remote `origin` (fetch + push): `https://github.com/merna-s-saad/mgta457-olist` — the
  user's own account (`merna-s-saad`, email `mesaad@ucsd.edu`).
- Remote `aj`: `https://github.com/rsm-aaljarallah/mgta457-olist` — teammate AJ's repo,
  added 2026-11-28. Never fetched or pushed to yet.
- Branches: `main` at `3dce9a2`; working branch **`merge-upserts`** (created 2026-11-28,
  no commits yet — the MERGE work below is uncommitted in the working tree).
- Remote branches on origin: `audit-fixes`, `enhancements`, `extra-credit`,
  `final-submission`, `submission-check`.

## Project goal

Team project for **MGTA 457 Business Intelligence Systems, Fall 2026** (team: AJ, Ruby,
Merna). Subject: the Olist Brazilian marketplace, specifically **broken delivery promises** —
what they cost, where they break, and where local sellers would help. The README declared
the project ready to submit as of 2026-11-26.

## Architecture (Databricks lakehouse)

Unity Catalog catalog `olist`, two schemas:

- `olist.raw` — Bronze. 13 source files as delivered, every column text, never edited.
  Volume `olist.raw.landing_zone` holds the downloads, one folder per source.
- `olist.analytics` — Silver, Gold, metric view, checks, dashboard views.
  - Silver (`sql/03_silver.sql`): 11 `silver_*` tables, `quarantine`, `stg_*` typing views.
  - Gold (`sql/04_gold.sql`): `fact_orders`, `fact_order_items`, `dim_date`, `dim_state`,
    `dim_seller`, `dim_product`, `gold_months`, `gold_routes`, `gold_states`; 9 PKs and
    15 FKs declared in Unity Catalog (informational — UC does not enforce them).
  - Metric view (`sql/05_metric_view.sql`): `delivery_metrics`.
  - Dashboard views (`sql/07_dashboard_views.sql`): `route_list`, `state_view`,
    `region_fairness`, `deliveries_per_month`, `quarantine_summary`.
  - Checks (`sql/06_checks.sql`): `pipeline_checks`, `silver_rule_counts`,
    `design_doc_numbers`. The file ends with a gate that raises an error unless every
    check says PASS.

Scheduled: job "Olist rebuild: Silver to dashboards" (SQL 03→07 then dashboard refresh,
Mondays 06:00 Pacific); alert "Olist: Sao Paulo > Rio de Janeiro breaks twice the national
rate" (Mondays 07:00); Genie space "Ask Olist: delivery promises".

## In-flight work: incremental loads (branch `merge-upserts`, 2026-11-28)

Requested: the rubric's top pipeline score needs incremental loads via MERGE instead of
full rebuilds, plus proof a rerun adds no duplicates. **Written but never executed — there
is no Databricks access from this machine, so no statement has been run and no check
result or row count is confirmed.**

The pattern, applied to all 20 Silver and Gold tables:

1. `CREATE OR REPLACE VIEW src_<table>` — holds the table's SELECT, unchanged from the
   rebuild version, written once.
2. `CREATE TABLE IF NOT EXISTS <table> ... AS SELECT * FROM src_<table> WHERE false` —
   first build only, creates the table empty with the view's columns.
3. `MERGE INTO <table> USING src_<table> ON <natural key> WHEN MATCHED THEN UPDATE SET *
   WHEN NOT MATCHED THEN INSERT *`.

Standing decisions behind it:

- **`src_` views, not physical staging tables** — avoids doubling storage. Temp views were
  rejected because `tools/run_dbx.py` sends each statement as its own API call, so a
  session-scoped view would not survive to the MERGE.
- **`quarantine` is still `CREATE OR REPLACE`** — it has no natural key on purpose (rule 10
  sets aside several rows sharing `order_id + order_item_id`), and checks 1–4 compare it
  against the raw tables, so it must show exactly what today's rules set aside.
- **Upsert only, no `WHEN NOT MATCHED BY SOURCE THEN DELETE`** — a delete clause would wipe
  history once the source becomes genuinely incremental. Safe because `olist.raw` is
  append-only and the rules are deterministic, so no row moves from Silver to quarantine
  between builds.
- **Consequence, accepted:** change a cleaning rule and stale rows linger. Checks 1–4, 10
  and 11 fail loudly when that happens. `DROP TABLE` reset lines are in a comment block at
  the top of `03_silver.sql` and `04_gold.sql`.
- **Section 10 of `04_gold.sql` is now idempotent** — tables are no longer replaced, so
  their keys survive and `ADD CONSTRAINT` would fail the second run. The 15 FKs are dropped
  with `IF EXISTS`, then the 9 PKs, then all are re-declared. Explicit drops were chosen
  over `DROP CONSTRAINT ... CASCADE` to avoid a syntax gamble that could not be tested.
- **Plain `=` in the MERGE `ON`, not null-safe `<=>`** — `<=>` would collapse every NULL-key
  row into one and error. A NULL key part instead shows up as a repeated key in check 25.
- **New check 25**: fails if any of the 20 Silver/Gold tables has rows ≠ distinct keys.
  Total is now 25 checks, not 24.
- **New `sql/10_rerun_test.sql`**: read-only (like 02 and 08). Row and key counts for all 20
  tables, plus `DESCRIBE HISTORY` on the fact tables so MERGE metrics
  (`numTargetRowsInserted` = 0 on a clean rerun) are visible.
- **`src_` views excluded from `tools/build_data_dictionary.py`** so the data dictionary and
  the final `.docx` do not gain 20 duplicate sections.

Open loose ends on this branch:

- Nothing has been run. The README's "Rows after" column and the "all 25 checks pass"
  claim are deliberately left blank/unstated until someone runs it.
- `docs/project_overview.md` ("All 24 pipeline checks pass") and `docs/design_doc.md`
  ("all 24 pipeline checks pass") were **left untouched on purpose** — updating the number
  would assert a pass that has not been verified. Update both once the build has run, then
  re-export the two `.docx` files.
- Nothing is committed. The user asked not to push; they did not ask for a commit either.

## Folder structure

| Path | Holds |
| --- | --- |
| `README.md` | The authoritative project doc — status, deliverables, run order, audit notes, and the new "Incremental loads and the rerun test, 2026-11-28" section. |
| `sql/` | 11 numbered files, `00_setup.sql` → `10_rerun_test.sql`. 02, 08, 09 and 10 are read-only; 03–07 are the build and run as the weekly job. |
| `docs/` | Markdown sources for the Word docs, `docs/img/` (screenshots, sketches, the generated `lineage.png`), `docs/references/`. |
| `dashboards/` | Three `*.lvdash.json` AI/BI dashboards, `build_dashboards.py`, `dash_ids.json`. |
| `deliverables/` | Built `.docx` ×2 and `.pptx`. **Generated — never hand-edit.** |
| `tools/` | Build/deploy scripts: `run_dbx.py`, `export_word.py`, `draw_sketches.py`, `draw_lineage.py`, `build_data_dictionary.py`, `deploy_job.py`, `deploy_dashboards.py`, `deploy_genie.py`, `upload_raw.sh`, `fetch_ibge.sh`, `make_submission.py`, `deck/`. |
| `genie/`, `jobs/` | Genie spec + id; job, alert and job-id JSON. |

## Conventions and gotchas

- **Data files never go in the repo.** `.gitignore` blocks `*.csv`, `*.zip`, `olist_data/`,
  `.env`, `.databrickscfg`, `.DS_Store`, `__pycache__/`, `.venv/`, `node_modules/`.
- **Office files are build outputs.** Edit the markdown/scripts, then re-export using the
  commands in the README's "Documents and how they are built" table.
- **Every SQL file keeps its header**, including the `AI use:` line, and
  `docs/ai_usage.md` gets a row for every AI-assisted change. This is a hard repo rule.
- `tools/run_dbx.py` splits a file at any line whose code ends in `;`, so **no SQL string in
  this project may end a line with `;`**. It sends each statement separately, and only
  prints results for statements starting with SELECT/SHOW/DESCRIBE/WITH.
- Databricks CLI profile is `chord`; warehouse id is hard-coded in `run_dbx.py`.
- Deck build needs `NODE_PATH` (folder with `pptxgenjs`) and `OLIST_THEME_SCRIPT` (a theme
  helper living outside this repo).
- **A lint hook runs ruff on every edited Python file and blocks on any error, including
  pre-existing ones.** Editing `tools/build_data_dictionary.py` on 2026-11-28 forced three
  unrelated fixes (unused `noqa`, unparenthesised implicit string concat, `open()` without
  a context manager); editing `tools/draw_lineage.py` forced an import-sort fix. Expect the
  same when touching any other script.
- `tools/draw_lineage.py` regenerates `docs/img/lineage.png` offline with Pillow and macOS
  Arial; it was regenerated on 2026-11-28 and renders identically.
- Row counts the build produces (from `draw_lineage.py`, used in the README rerun table):
  silver_orders 99,441 · silver_order_items 112,650 · silver_order_payments 103,883 ·
  silver_order_reviews 99,224 · silver_customers 99,441 · silver_sellers 3,095 ·
  silver_products 32,951 · silver_geolocation 19,011 · silver_leads 8,000 ·
  silver_closed_deals 842 · silver_states 27 · quarantine 30 · dim_date 852 ·
  gold_routes 409 · gold_months 20 · gold_states 27.

## Session log

- **2026-11-28** — Cloned the repo into this folder; confirmed `origin` is the user's own
  fork. Added remote `aj`. Created branch `merge-upserts` and implemented the MERGE
  incremental-load conversion described above (design approved by the user before any code
  was written). Nothing committed, nothing pushed, nothing run against Databricks.
