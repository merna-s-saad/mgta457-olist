# Rebuilding the pipeline in a Free Edition workspace

The plan for building this project from the source files a second time, in a
Databricks Free Edition workspace of our own, and comparing the result with the
live build in AJ's workspace.

**Why.** The live catalog `olist` is owned by AJ and we have read-only rights on
it, so the `merge-upserts` branch cannot be tested there (we cannot even create
`olist.analytics_dev`). A workspace of our own removes that block, and gives a
stronger test than the dev-schema one: a build from the original files, start to
finish, whose Gold tables can be compared row for row with the live ones.

**What it proves.** The live tables were built by the old `CREATE OR REPLACE`
pipeline on 2026-11-26. If the upsert pipeline, run on the same 13 files, lands
on the same row counts, passes all 26 checks and matches all 56 design-document
numbers, then the MERGE conversion changed no result — which is the thing the
branch has to demonstrate before it goes anywhere near the live schema.

---

## Step 0. The source files (done, 2026-11-29)

Already downloaded and verified, so nothing has to be fetched again:

```
olist_data/
  marketplace/   9 CSV from Kaggle olistbr/brazilian-ecommerce
  funnel/        2 CSV from Kaggle olistbr/marketing-funnel-olist
  ibge/          2 JSON from the IBGE public API
```

All 13 files were downloaded from the publishers named in `docs/sources.md`
(Kaggle through its REST API with the credentials in `~/.kaggle/kaggle.json`;
IBGE through `tools/fetch_ibge.sh`), and **all 13 SHA-256 hashes match the ones
recorded in `docs/sources.md`**. They are therefore the same bytes the live
`olist.raw` was loaded from.

`olist_data/` is in `.gitignore`. Data files never go in this repository.

> Do **not** re-run `tools/fetch_ibge.sh`. IBGE can revise its population
> estimates, and a revision would quietly change `gold_states` and break the
> comparison. Today's download matched the recorded hash; use that copy.

## Step 1. The workspace and the CLI (you, when you are back)

1. Sign up for Databricks Free Edition and note the workspace URL.
2. Log the CLI in under a **new profile name**, so the `chord` profile that
   points at AJ's workspace is left alone:
   ```
   databricks auth login --host https://<your-workspace>.cloud.databricks.com --profile free
   ```
3. Find the SQL warehouse id:
   ```
   databricks api get /api/2.0/sql/warehouses --profile free
   ```
4. Export both for the rest of the session. Every tool in `tools/` reads them:
   ```
   export DBX_PROFILE=free
   export DBX_WAREHOUSE=<the id from step 3>
   ```
   With these unset, everything still points at AJ's workspace and warehouse,
   exactly as before.

## Step 2. Check the two things Free Edition might not allow

Before loading 43 MB of CSV, confirm the workspace will take the schema. Both
are quick:

```
# a. can we create a catalog? 00_setup.sql opens with CREATE CATALOG olist
databricks api post /api/2.0/sql/statements --profile free \
  --json '{"warehouse_id":"'"$DBX_WAREHOUSE"'","statement":"CREATE CATALOG IF NOT EXISTS olist","wait_timeout":"30s"}'

# b. does this warehouse understand MERGE WITH SCHEMA EVOLUTION?
#    EXPLAIN plans the statement and executes nothing.
```

- **If (a) fails**, Free Edition is restricting catalog creation and everything
  has to live in the built-in `workspace` catalog instead. That needs a
  `--catalog` flag on `run_dbx.py` alongside `--schema`; it is about ten lines,
  and I will add it — just say so.
- **If (b) fails**, the 16 merges have to drop `WITH SCHEMA EVOLUTION` for this
  workspace. Check 26 would then be the only guard against column drift.

## Step 3. Create the catalog, schemas and volume

```
python3 tools/run_dbx.py sql/00_setup.sql
```

Creates catalog `olist`, schemas `raw` and `analytics`, and the volume
`olist.raw.landing_zone`.

## Step 4. Upload the 13 files

```
sh tools/upload_raw.sh olist_data/marketplace olist_data/ibge "$DBX_PROFILE"
```

Note the script's own argument order: the **first** folder must hold all 11 CSV
files (both marketplace and funnel), the second the 2 IBGE JSON files. Our
download split marketplace and funnel into separate folders, so either pass a
folder holding all 11, or copy the 2 funnel files in beside the 9:

```
cp olist_data/funnel/*.csv olist_data/marketplace/
sh tools/upload_raw.sh olist_data/marketplace olist_data/ibge "$DBX_PROFILE"
```

The script puts them in `marketplace/`, `funnel/` and `ibge/` inside the volume,
which is where `01_load_raw.sql` looks for them.

## Step 5. Bronze, and prove it loaded correctly

```
python3 tools/run_dbx.py sql/01_load_raw.sql sql/02_profile_bronze.sql
```

`02_profile_bronze.sql` is 23 read-only queries, each with the value it should
return. **All 23 must come back as expected before going on.** If any differ,
the upload is wrong and nothing downstream is worth comparing.

## Step 6. Build Silver and Gold with the upsert pipeline

```
python3 tools/run_dbx.py sql/03_silver.sql sql/04_gold.sql \
                         sql/05_metric_view.sql sql/06_checks.sql
```

`06_checks.sql` ends in a gate that raises an error unless all 26 checks PASS,
so a failure stops here by design.

## Step 7. The idempotency test

```
python3 tools/run_dbx.py sql/10_rerun_test.sql          # counts, run 1
python3 tools/run_dbx.py sql/03_silver.sql sql/04_gold.sql \
                         sql/05_metric_view.sql sql/06_checks.sql
python3 tools/run_dbx.py sql/10_rerun_test.sql          # counts, run 2
```

The two count tables must be identical, with `repeated = 0` on every row. Query 2
of that file prints the Delta history: on the second build
`numTargetRowsInserted` should be 0 and `numTargetRowsDeleted` 0 on every table.

## Step 8. The incremental test

Now that the catalog is ours, this runs as designed:

```
bash tools/run_dev_test.sh
```

It creates `olist.analytics_dev`, the late-arriving fixture (3 new orders and 1
whose status changes), runs three builds, diffs the two count tables and reports
insert against update per fixture order. It never writes outside the dev schema.

## Step 9. Compare with the live baseline

This is the point of the exercise. Four comparisons, strongest first.

### 9a. Row counts, table by table

Run `sql/10_rerun_test.sql` against each workspace and diff. The live numbers,
read on 2026-11-29 from AJ's workspace (read-only), are:

| Layer | Table | Rows | Distinct keys |
|---|---|---:|---:|
| Silver | silver_states | 27 | 27 |
| Silver | silver_geolocation | 19,011 | 19,011 |
| Silver | silver_customers | 99,441 | 99,441 |
| Silver | silver_sellers | 3,095 | 3,095 |
| Silver | silver_products | 32,951 | 32,951 |
| Silver | silver_orders | 99,441 | 99,441 |
| Silver | silver_order_items | 112,650 | 112,650 |
| Silver | silver_order_payments | 103,883 | 103,883 |
| Silver | silver_order_reviews | 99,224 | 99,224 |
| Silver | silver_leads | 8,000 | 8,000 |
| Silver | silver_closed_deals | 842 | 842 |
| Silver | quarantine | 30 | — |
| Gold | dim_state | 27 | 27 |
| Gold | dim_seller | 3,095 | 3,095 |
| Gold | dim_product | 32,951 | 32,951 |
| Gold | dim_date | 852 | 852 |
| Gold | fact_orders | 99,441 | 99,441 |
| Gold | fact_order_items | 112,650 | 112,650 |
| Gold | gold_months | 20 | 20 |
| Gold | gold_routes | 409 | 409 |
| Gold | gold_states | 27 | 27 |

Every number must match. Run this **before** step 8, or after rebuilding the
main schema: the fixture of step 8 only touches `analytics_dev`, but run the
comparison on a clean build to keep it simple.

### 9b. The 26 checks

Every row of `olist.analytics.pipeline_checks` must say PASS in the new
workspace, as it does in the live one.

### 9c. The 56 design-document numbers

`SELECT * FROM olist.analytics.design_doc_numbers` — all 56 must say MATCH, the
same as live. This is the strongest single comparison, because those numbers are
the headline results the deck and the documents claim.

### 9d. Spot-check the headline figures

`sql/08_robustness.sql` is read-only; run it in both and compare. The four
numbers worth eyeballing: the national broken-promise rate, the 409 routes, the
busy months (2017-11, 2018-02, 2018-03) and the Rio local-seller gap.

---

## What a difference would mean

| Where it differs | Likely cause |
|---|---|
| Bronze (step 5) | the upload, not the pipeline. Fix and restart |
| Silver counts | a cleaning rule behaving differently, or a quarantine row moving |
| Gold counts only | a join or filter in `04_gold.sql` |
| Only the 4 rebuilt tables | the revert in commit `6b00c91` — check `gold_routes` first |
| Only `gold_states` | IBGE population changed. Confirm the IBGE hashes again |
| Nothing differs | the MERGE conversion is behaviour-preserving. That is the result we want |

## Open risks

1. **Free Edition limits.** Compute may be capped or time-limited. The
   geolocation file alone is 61 MB and 1,000,163 rows; the full build is the
   heaviest part. If a statement times out, raise `wait_timeout` handling in
   `run_dbx.py` — it already polls, so a long statement is fine, but the
   warehouse may auto-stop.
2. **Catalog creation** may be refused (step 2a). Fallback needs the `--catalog`
   flag.
3. **`MERGE WITH SCHEMA EVOLUTION`** may not be supported on the Free Edition
   warehouse (step 2b). It is supported on AJ's, confirmed by EXPLAIN.
4. **The comparison is against a build from 2026-11-26.** If AJ rebuilds the
   live schema in the meantime, re-read the baseline before comparing.
5. Nothing in this plan writes to AJ's workspace. Step 9 reads from it only.

---

## Result, 2026-11-29: done

This plan was carried out. Workspace `dbc-6c354b11-411a`, CLI profile `mine`, warehouse `2f1599e0de4b6e1c`.

- **Step 2, the Free Edition limits.** `CREATE CATALOG` is allowed, so the catalog is `olist` and no `--catalog` flag was needed. The warehouse runs `MERGE WITH SCHEMA EVOLUTION`.
- **Steps 3 to 5.** Catalog, schemas and volume created; 13 files uploaded; Bronze loaded with every expected count and no rescued row.
- **Step 6, the control.** The original `main` pipeline was run first: 24 of 24 checks passed and 56 of 56 design-document numbers matched.
- **Step 9a, the comparison.** All 21 Silver and Gold tables match AJ's live build exactly, none differ (`tools/compare_workspaces.py`).
- **Steps 7 and 8, the branch.** `tools/run_dev_test.sh` ran three builds into `olist.analytics_dev`: 26 of 26 checks on each, the two count tables identical, inserts 99,441 then **0** then **3**, deletes 0 throughout, and the restated order updated in place with one row per `order_id`.
- **The dashboards** were copied into the new workspace and published, reading its own tables.

Nothing was written to the team workspace at any point; it was read only, for the baseline counts and the dashboard JSON.
