# Live walkthrough plan (Dec 3, 2026)

Our 20 minute live walkthrough, from the raw files in Databricks to the dashboards, then Q&A. The rubric (revised Nov 15) asks for a live walkthrough that finishes within 20 minutes, a clear business insight, and individual Q&A.

Speaking time: AJ 6.0, Ruby 6.5, Merna 6.0 minutes. We plan 18.5 minutes, which leaves a 1.5 minute cushion for a slow query or a question in the middle.

## Run of show

Every dashboard we open is the "(Merna edit)" copy in AJ's workspace: same data and charts as the originals, with pastel colours, and on Dashboard 1 the three views the rubric names. Their links are kept in one place, the README section "Demo dashboards".

| # | Clock | Who | What we show | Where | Min |
| ---: | --- | --- | --- | --- | ---: |
| 1 | 0:00 to 1:30 | AJ | The question: where Olist breaks its delivery promise, what it costs, what to fix first. Three datasets, 95,901 judged orders, 8.6% broken. | Slides 1 and 2 | 1.5 |
| 2 | 1:30 to 5:00 | Ruby | The pipeline, live. Catalog Explorer: `olist.raw` (13 files, all text), Silver plus the quarantine table with its reason column, Gold star schema. Then the four data traps (date with no time, wrong grain joins, duplicate reviews, the August 2018 cutoff). | Databricks: Catalog, `sql/03_silver.sql`, slide 4 | 3.5 |
| 3 | 5:00 to 6:30 | Merna | Making the pipeline safe to rerun. The MERGE on `fact_orders`: it updates changed rows, inserts new ones and deletes rows the source no longer has. The replay of a later extract (6,532 orders and 9,000 reviews inserted, 2,023 orders updated, a second run changes 0 rows). Check 25 (merged tables equal a full rebuild) and check 26 (no schema drift). `DESCRIBE HISTORY` on a Gold table to show Delta keeps every version. | SQL editor, `sql/04_gold.sql`, `docs/merge_replay.md` | 1.5 |
| 4 | 6:30 to 9:30 | Merna | Dashboard 1 (Merna edit), "What broken promises cost". KPIs (8.6% broken, 36.7% of 1 and 2 star reviews follow a broken promise, 4.29 vs 2.18 stars). Then the three views the rubric names: **Customer Insights** (score by days before or after the promised day), **Item Performance** (broken rate by category, with a hidden filter that drops null or unknown categories and those under 100 orders; say this out loud), **Trend Line** (broken rate by month, months with 500+ orders). Change one filter live. | Olist 1 (Merna edit) | 3.0 |
| 5 | 9:30 to 12:30 | AJ | Dashboard 2 (Merna edit), "Where promises break". Sao Paulo to Rio: 17.1% broken, 678 above expected, more than the next nine routes together (637). Busy months (Nov 2017, Feb and Mar 2018) and the two kinds of fix. Promising 3 days later only takes 8.6% to 6.6%. | Dashboard 2 | 3.0 |
| 6 | 12:30 to 14:00 | Merna | Dashboard 3 (Merna edit), "Where local sellers would help". Rio: high demand, 8.5 sellers per million vs 35, local orders break 7.7% vs 17.1% from Sao Paulo. | Dashboard 3 | 1.5 |
| 7 | 14:00 to 16:00 | Ruby | Can we trust it? The trust page: all 26 checks pass, 3 of 415 thousand rows set aside. Then the weekly job, where the checks gate the dashboard refresh (a failed check stops the run and emails us), and the Sao Paulo to Rio alert. | Olist 2 (Merna edit) page 3, Jobs | 2.0 |
| 8 | 16:00 to 17:00 | AJ | Ask Olist (Genie, our AI bonus). Ask one tested question live, "Compare Rio with Sao Paulo", and point at the SQL it ran. | Genie space | 1.0 |
| 9 | 17:00 to 18:00 | Ruby | What Olist should do next: one action each for Customer Experience (a delay notice before the review survey), Logistics (Sao Paulo to Rio carriers and busy season capacity), and Seller Acquisition (a Rio recruiting pilot). | Slide 12 | 1.0 |
| 10 | 18:00 to 18:30 | AJ | What the data cannot tell us (correlation, no carrier data, busy months found in the same data, the 2018 cutoff). Thank you, questions. | Slide 13 | 0.5 |

**Handoffs.** Each speaker ends with one line that names the next person and what they will show, so the room never waits in silence.

**If we run long.** Cut in this order: Dashboard 3 to one chart (saves 45 seconds), skip the alert in step 7 (30 seconds), skip `DESCRIBE HISTORY` in step 3 (30 seconds).

## Demo steps, in click order

Open every tab before we start, in this order, in one browser window:

1. The deck (`deliverables/olist_presentation.pptx`), on slide 1
2. Databricks Catalog Explorer on `olist.raw`
3. SQL editor with the `fact_orders` MERGE and `DESCRIBE HISTORY` queries already typed
4. Olist 1 (Merna edit), published view
5. Olist 2 (Merna edit), page 1
6. Olist 3 (Merna edit)
7. Olist 2 (Merna edit), page 3 (Can we trust it)
8. Jobs page for the weekly rebuild job
9. Ask Olist (Genie) with the question typed but not sent

Keep the screen zoomed so the back row can read it (about 125%).

## Demo backup checklist

**The day before (Dec 2)**

* [ ] Fresh screenshots of every dashboard page, saved to one folder and in the deck appendix
* [ ] Export each dashboard to PDF as a second backup
* [ ] Screenshot the MERGE replay result, `DESCRIBE HISTORY`, the checks table, the job run, and a Genie answer
* [ ] Sign in to the workspace we demo from on the presenting laptop and a second laptop
* [ ] Save the deck offline on two laptops and a USB stick
* [ ] Full timed run through with a stopwatch

**30 minutes before**

* [ ] Start the SQL warehouse and run one query on each dashboard so the cache is warm
* [ ] Open all nine tabs in order (list above)
* [ ] Phone hotspot ready in case campus wifi drops
* [ ] Notifications off, other apps closed

**If something breaks live**

* Slow query: keep talking over the screenshot, the live view will catch up
* Dashboard will not load: switch to the screenshot or PDF and keep the same script
* Genie gives a wrong answer: say so, and show the benchmark result (11 of 11) on the screenshot

## Q&A prep

Each of us gets one question on our own part and one on a teammate's, so everyone should be ready for all of these.

| Topic | Likely question | Short answer to start from |
| --- | --- | --- |
| Layers | Why Bronze, Silver, Gold? | Bronze is the raw copy we never touch, Silver is cleaned and trusted, Gold is shaped for the business. Logic lives in the lakehouse so every dashboard agrees. |
| Grain | What is the grain of `fact_orders`? | One row per order. Items are in `fact_order_items`, one row per item. Mixing them double counts money (items joined to payments add 4.6%). |
| MERGE | Why MERGE instead of CREATE OR REPLACE? | MERGE updates changed rows, adds new ones and deletes rows the source dropped (`WHEN NOT MATCHED BY SOURCE`), so a late row updates in place without a full rebuild and a rerun changes nothing (idempotent). The replay shows a second run changes 0 rows, and check 25 proves each merged table equals a full rebuild. |
| Schema drift | What does check 26 catch? | The merged tables are created once and then only merged, so a column added to or dropped from a staging SELECT would not reach the table by itself. Check 26 names any column that differs between a merged table and its staging view. |
| Quarantine | Why not just drop bad rows? | We keep them with a reason so we can count and explain them. Only 3 of 415 thousand rows, far below the 1% warning line. |
| Promise date | Why compare days, not timestamps? | The promised date has no time of day. Timestamps call 1,292 on time deliveries late. |
| Insight | Is a broken promise really the cause of bad reviews? | It is a correlation. Same week deliveries still score lower when late, so it points to the promise itself. The cheap test is a delay notice before the review survey. |
| Hidden filter | What does the hidden filter do? | It drops null or unknown categories and categories under 100 orders, so small samples do not top the chart. Viewers cannot change it. |
| Metric view | Where are the rates calculated? | In the metric view `delivery_metrics` and in Gold. The dashboards do no math. |
| Checks | How do you know the numbers are right? | 26 checks run on every build, and the job refreshes the dashboards only if every check passes. A view recomputes all 59 numbers in the design doc from Gold and all match. A full rebuild in a second workspace matched all 21 tables exactly. |
| Warehouse | How would you make a slow dashboard faster? | Fix the SQL first. A bigger warehouse speeds up one query, scaling out runs more queries at once. |
| Charts | Why this chart type? | Each chart follows the ONS guide and Few: bars to compare categories, lines for time. |
| AI | How did you use AI? | Every use is logged in `docs/ai_usage.md`, and Genie was tested against questions with known answers. |
