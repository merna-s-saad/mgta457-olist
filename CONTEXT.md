# CONTEXT.md — MGTA 457 Olist project

updated-at: 45f8ead (2026-11-29)

## What this folder is

`/Users/mernasalama/Desktop/Test 1/MSBA_classes/MGTA_457` **is itself the git repo**. On
2026-11-28 the folder was empty and `https://github.com/merna-s-saad/mgta457-olist` was
cloned directly into it (`git clone <url> .`), not into a subfolder.

- Remote `origin`: `https://github.com/merna-s-saad/mgta457-olist` — Merna's own fork
  (`merna-s-saad`, `mesaad@ucsd.edu`). **This is now the final submission repo.**
- Remote `aj`: `https://github.com/rsm-aaljarallah/mgta457-olist` — teammate AJ's repo.
  **Never fetched, never pushed to. Standing rule: never push to `aj`.**
- Current branch: **`main`**, in sync with `origin/main` at `45f8ead`.
- `merge-upserts` is merged into `main` (merge commit `2752fa9`). `backup/pre-merge-test`
  and `refs/backups/pre-merge-test-worktree` are safety snapshots from 2026-11-28.

## Project goal

A Databricks lakehouse over the Olist Brazilian marketplace data plus IBGE state
population. Bronze (`olist.raw`) → Silver → Gold → metric view → three dashboards, a
Genie space, a scheduled job and an alert. **The business question is the delivery
promise:** how often Olist misses the date it promised the customer, where, and what it
costs. Headline: **8.6% of judged orders break their promise.**

## The two Databricks workspaces — this matters constantly

| | Team workspace | Merna's own |
|---|---|---|
| CLI profile | `chord` | `mine` |
| Host | `dbc-958dee0f-3eb8` | `dbc-6c354b11-411a` |
| Warehouse | `667de8a20d9687ca` | `2f1599e0de4b6e1c` |
| Catalog owner | AJ (`aaljarallah@ucsd.edu`) | Merna |
| Merna's rights | **SELECT / USE_CATALOG / USE_SCHEMA — read only** | owner |

**Standing rule: `chord` is read-only. Never write to AJ's workspace.** Merna cannot
create a schema there — that is what forced the Free Edition rebuild.

On 2026-11-29 the whole pipeline was rebuilt from the 13 source files in Merna's
workspace. The original `main` pipeline there matched AJ's live build on **all 21 Silver
and Gold tables, 0 differences**, 24/24 checks, 56/56 design-document numbers. That is
the control that lets any later difference be attributed to the branch, not the data.

### Picking a workspace

`DBX_PROFILE` and `DBX_WAREHOUSE` select it. **Neither has a default anywhere** (commit
`e00b16b`) — a default would point a fresh clone at whoever the repo was set up for, and
a build writes tables. Every tool stops with instructions if they are unset.

## Architecture: the staging gate

A build **never** writes to `olist.analytics` directly.

1. `tools/publish_gate.sh` builds 03, 04, 05 into **`olist.analytics_staging`** — the
   persistent MERGE target, so incremental loads still work.
2. Runs all **26 checks** of 06 there. Its gate raises an error unless every check PASSes.
3. Only on a full pass, `sql/13_publish.sql` copies the 21 tables into `olist.analytics`
   with **`CREATE OR REPLACE TABLE … DEEP CLONE`**, re-declares the 15 foreign keys, and
   proves the result. Then 05, 07 and 06 rebuild the views over the published tables.

**Why DEEP CLONE and not MERGE:** a MERGE cannot delete, so a row staging no longer held
would survive in analytics — the gate would publish a state the checks never saw. A
shallow clone was rejected: it copies only metadata, leaving analytics reading staging's
data files. **Tested fact: a deep clone carries the primary key (renamed to the target)
but drops all foreign keys.** Hence the re-declaration step.

The scheduled Monday job mirrors the gate as tasks (`jobs/olist_rebuild.json`); a
Databricks SQL task cannot run a bash script, so `deploy_job.py` uploads staging-rewritten
copies of 03–06 via the same `run_dbx.rewrite` the gate uses. `depends_on` is the gate.

## How Silver and Gold load

**16 tables upserted** (all 11 Silver + `dim_state`, `dim_seller`, `dim_product`,
`fact_orders`, `fact_order_items`), each as three statements: a `src_<table>` view holding
the SELECT once, `CREATE TABLE IF NOT EXISTS … WHERE false`, then
`MERGE WITH SCHEMA EVOLUTION INTO … ON <natural key>`.

`WITH SCHEMA EVOLUTION` is required: `CREATE TABLE IF NOT EXISTS` never alters an existing
table, so adding a column to a SELECT would fail the next build outright. **Check 26**
catches the reverse — a column dropped from a SELECT that evolution leaves behind.

**5 tables rebuilt** with `CREATE OR REPLACE TABLE`: `gold_months`, `gold_routes`,
`gold_states`, `dim_date` (every row is recalculated over the whole fact table anyway, and
an upsert would let a vanished month/route/state linger), plus `quarantine` (no key).

**An upsert never deletes.** Changing a rule leaves old rows behind; 03 and 04 each carry
a `DROP TABLE` reset list for the upserted tables only.

### Verified results (2026-11-29, Merna's workspace)

- Idempotency: two identical builds, all 21 tables identical, 0 repeated keys.
  Delta inserts **99,441 → 0 → 3** (third build carried the fixture), **0 deletes** ever.
- Incremental: order `002f19a65a2ddd70a090297872e6d64e` arrived again as `delivered`
  instead of `shipped` — **updated in place, one row per `order_id`**, promise flipped
  from broken to kept. 3 new orders inserted.
- Six of 56 design-doc numbers differ after the fixture build. **Correct, not a fault:**
  judged orders 95,901 → 95,904 (+3), never-delivered 1,094 → 1,096 (+3 new − 1 delivered).
- Staging gate: pass → published; deliberate duplicate key → **4 checks failed (11, 13,
  14, 25), gate exited 1, analytics unchanged by row count AND Delta version**; reset →
  passed again.

## Repo layout

`sql/00`–`09` the pipeline · `10_rerun_test` · `11_dev_fixture` · `12_dev_incremental_report`
· `13_publish`. `tools/` run_dbx, test_run_dbx (38 offline checks), publish_gate.sh,
run_dev_test.sh, compare_workspaces.py, deploy_* , build_data_dictionary, draw_*.
`dashboards/` three `.lvdash.json` + builder. `docs/` the written record.
`CODEMAP.md` is the navigation map — **read it before exploring.**

## `tools/run_dbx.py` — the one tool everything goes through

Flags: `--schema NAME` (rewrites `olist.analytics` → `olist.NAME`, **and** the two
`table_schema = 'analytics'` string literals in 04 and 06 — miss those and check 14 counts
the live schema's keys and passes for the wrong reason), `--sub OLD=NEW`, `--dry-run`.

**Passing `--schema` arms a write guard**: any statement writing outside that schema is
refused before it is sent. It is armed even when `--schema analytics` is given, which is
how the publish step writes to analytics while still being unable to touch raw or staging.
A file whose name contains "dev" cannot run without `--schema`.

**Gotcha: a statement ends at a line whose code ends in `;`.** No SQL string in this repo
may end a line with `;` or the splitter breaks.

## Conventions

- Every SQL file has a header: File / Owner / Purpose / Run / AI use / Reviewed by.
  **Owner: Merna** on the files this work changed (03, 04, 06, 10, 11, 12, 13).
- **`docs/ai_usage.md` gets one row per working session.** Required by the course.
- No data files, no credentials in git. `.gitignore` covers `olist_data/`,
  `.dev_test_out/`, `tableau_data/*.xlsx`.
- Python is ruff-clean; a hook lints changed files and **blocks**. The repo's own style
  uses compact one-liners (E701/E702/E741 are tolerated — `run_dbx.py` has 12).
- Commits: conventional prefixes, **no Claude attribution anywhere**. Merge commits only,
  never squash or rebase on `main`. Push to `origin` only.

## Dashboards and the Tableau rebuild

Three Lakeview dashboards, published in both workspaces. Merna's copies are in
`dashboards/dash_ids_mine.json` (AJ's in `dash_ids.json` — a non-default profile gets its
own id file so the team's dashboards cannot be touched). The JSON names tables as
`olist.analytics.<view>`, so the same catalog/schema names mean **only the warehouse id
decides which workspace a dashboard reads**.

**Colour rule:** grey `#919191` kept/neutral · red `#FF3621` broken · blue `#3A7DC9` the
point of the chart · amber `#FFAB00` Northeast · dark grey `#5F6368` second neutral.

### Tableau Public rebuild — BUILT AND PUBLISHED (2026-11-29)

Live: **https://public.tableau.com/app/profile/merna.saad/viz/OlistDeliveryPromises/OlistDeliveryPromises**
Built by Claude driving Chrome directly (the `claude-in-chrome` MCP tools), in Merna's
"School" Chrome profile, after she signed in herself. Claude never touched a password field.

**Data files** (all gitignored under `tableau_data/*.xlsx`):

| File | Size | Holds |
|---|---|---|
| `olist_tableau.xlsx` | 13 MB | the full export: 26 chart sheets + `index` + `combined_orders` |
| `olist_tableau_web.xlsx` | 8.17 MB | the one actually uploaded — slimmed to clear Tableau Public's **10 MB** cap by dropping `order_id`, `purchase_date`, `seller_state`, `seller_region`, `days_vs_promise` |
| `olist_tableau_d3.xlsx` | 7 KB | `d3_states_scatter` (27 rows) and `d3_shares_by_state` (27 rows) |

`combined_orders` is 99,441 rows at **order grain** — order grain because rates and medians
cannot be recomputed from pre-aggregated rows, and the shared filter depends on it.

**Workbook:** three data sources (`combined_orders`, `d3_states_scatter`,
`d3_shares_by_state` — the two d3 sheets share no key with the orders, so each was uploaded
as its own source rather than related). Twelve worksheets, all on one dashboard sized
**fixed 1200 × 4600**, tiled, in reading order. Filters **Category** and **Customer State**,
both *Multiple Values (dropdown)*, both set to **Apply to Worksheets → All Using This Data
Source**. Section markers live in the **titles of the first chart of each section**
(`2 · When and where promises break: …`, `3 · Which states drive it: …`) rather than in Text
objects — see the gotchas below for why.

**Web-authoring gotchas, all of them learned the hard way** (and written into
`tableau_data/BUILD_GUIDE.md`):

- **Two measures on one chart:** `Measure Values` → Rows, **`Measure Names` → Columns**
  (it will *not* drop on Colour), then right-click the Measure Names pill → Edit Filter →
  clear search → click **(All)** to untick → type a search term → **(All in Search)** → OK.
  Clicking individual checkboxes selects the row instead of ticking it.
- **Edit Colors has no hex box** in the browser — only palette swatches. So the published
  colours are Tableau 10's blue/orange/red/grey, not the exact `#3A7DC9 / #FFAB00 /
  #FF3621 / #919191` of the Databricks version. The *roles* are kept identical.
  To assign: click the item's **label text**, wait a beat, then **double-click** the swatch.
  Firing both clicks in one batch silently does nothing.
- **Resizing a tiled dashboard object:** select it first, then drag the small grey **grip**
  in the middle of its bottom border. Dragging the border line does nothing; dragging the
  grip on an unselected object re-opens its editor and can wipe the text.
- `Is Low Review` / `Is Broken` are numeric (`#`), not boolean — `SUM(IF [Is Low Review]
  THEN 1 ELSE 0 END)` is invalid; use `SUM([Is Low Review])`.
- A fresh worksheet puts the Marks **Text** box at y≈356, not 384; a drag to the wrong spot
  fails silently.

## Bugs found and fixed (do not re-introduce)

1. **`pipeline_checks` went stale in analytics.** The gate cloned the 21 tables but never
   ran 06 against the target, and `pipeline_checks` / `silver_rule_counts` are views 06
   creates — analytics kept main's 24 checks while staging had 26, and the "Can we trust
   it" page read the old list. Fixed by running 06 against the target after publish
   (`fd3b0b1`); it also turns the gate's promise into a proof.
2. **NULL merge key would re-insert for ever.** `gold_routes.route` is
   `concat(seller_state, ' > ', customer_state)` and `concat` returns NULL if either side
   is; route is the PK with `SET NOT NULL`, so one such order fails the whole build.
   Now filtered out. 0 such orders today across 94,684 judged single-seller orders.
3. **Check 14 skips NULL `seller_state`**, so it would not have caught (2). Check 25 would.
4. **`deploy_dashboards.py` keyed its id file on `profile == "chord"`** — now on the
   profile name itself.
5. **Free Edition has no user home folder** until first browser login; `lakeview create`
   fails with "Path doesn't exist". `deploy_dashboards.py` now mkdirs it.

## Open loose ends

- **Counter titles clip on the published dashboard.** The four big-number counters at the
  top are narrow worksheets, so their titles wrap and cut mid-word
  (`Avera / reviev / promi / kept`). The numbers are correct; only the labels are ugly.
  This predates the Tableau session's layout work. Fix by shortening those worksheet names.
- Embed the Tableau viz on the site, add a "Tableau dashboard" button to the Project hub,
  deploy to merna.org and Vercel. **`scratchpad/build_vercel_olist.py` does not exist** on
  this machine; it will have to be written or located.
- `Reviewed and understood by: TODO name` and the `TODO` reviewer columns in
  `docs/ai_usage.md` are still unfilled — a course requirement.
- A leftover `analytics_dev.tmp_clone_test` was dropped on 2026-11-29.

## Working preferences (Merna)

- Away often; wants work carried end to end autonomously, with a short report after.
- **Asks before**: anything costing money, any write outside the named test schema, any
  push. Approval is per-task, not standing.
- Wants to be told plainly when something cannot be done, rather than worked around.
- Live coaching: one step at a time, short, numbered out of a total.
