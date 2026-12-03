# How the project meets the rubric

Each line of the course rubric, at its top level, and where the project meets it. Everything named here is in this repository or in the `olist` catalog in Databricks, and can be shown live.

## 1. Data pipeline

| The rubric asks | Where |
| --- | --- |
| Bronze holds raw data as received | `olist.raw`: the 13 files loaded unchanged, every CSV column as text, hashes checked against Kaggle and IBGE (`sql/01_load_raw.sql`, `docs/sources.md`) |
| Silver cleans and conforms; Gold holds the tables the dashboards read | `sql/03_silver.sql` (31 rules, quarantine); `sql/04_gold.sql` (star schema: 2 facts, 4 dimensions, 3 rule tables), `sql/05_metric_view.sql`, `sql/07_dashboard_views.sql` |
| Runs end to end from a Databricks job, in SQL, with documented table names | Job "Olist rebuild: Silver to dashboards": files 03 to 07, a gate that stops on a failed check, then the refresh of the three dashboards; every Monday at 6:00. Table names: `docs/data_dictionary.md` |
| Updates and late-arriving records applied with MERGE, not full overwrites | The four Silver order tables and the two fact tables are MERGEd: update when a column changed, insert when new, delete when gone, nothing when unchanged |
| Rerunning updates rows without creating duplicates | `tools/replay_merge.py` (`docs/merge_replay.md`): from an extract of August 1, 2018 the MERGE inserts 6,532 orders and 9,000 reviews (2,494 late) and updates 2,023 orders; the result equals the full build and a second run changes 0 rows. Check 25 tests the equality on every build; each table's Delta history in Catalog Explorer shows every MERGE with its counts |

## 2. Data quality and business logic

| The rubric asks | Where |
| --- | --- |
| Nulls handled, and why | Unreadable values become empty with `TRY_CAST` and are set aside by a quarantine rule when they matter (rules 1, 2, 11, 14, 19); blanks become `unknown` (rules 23, 28) or stay flagged (rules 4, 26); reasons in `docs/data_quality_log.md` |
| Text standardized | Cities in lower case without accents (rule 21), state codes in upper case and statuses trimmed and in lower case in the staging views (`trim`, `upper`, `lower`, `translate`); zip prefixes kept as text (rule 20) |
| Correct data types | Timestamps, dates, `DECIMAL(10,2)` money, integers (rules 1, 3, 11); check 23 proves no readable value was lost in typing |
| Duplicates removed | 261,831 exact location copies (rule 25), repeated item lines (rule 10), one latest review per order (rule 18) |
| Business-rule filtering, each rule documented | Judged orders leave out canceled and unavailable orders, the 8 delivered without a date and orders outside the window; routes need one seller; the busy-month and fix-type rules (`sql/04_gold.sql` header, `docs/metric_dictionary.md`) |
| Row counts reconciled between layers, removed rows kept | Checks 1 to 5: every raw row lands in Silver or the quarantine table (3 of 415,201 set aside, plus 27 locations), with its reason and raw JSON; `silver_rule_counts` and the trust page show what each rule touched |

## 3. Dashboard build and connectivity

| The rubric asks | Where |
| --- | --- |
| Connects to Databricks | Three AI/BI dashboards on the SQL warehouse, reading the metric view and the views of `07_dashboard_views.sql` |
| Demo dashboards | The live demo uses the three "(Merna edit)" copies of the dashboards, in the same workspace; their names and links are in the README, "Demo dashboards". The three views below are shown together on "Olist 1 - What broken promises cost (Merna edit)", with the rubric's words in the chart titles. Those titles and the copies' colours were set in the Databricks editor, not in `dashboards/*.lvdash.json`, which build the originals |
| Trend line | Dashboard 1 (Merna edit), "Trend Line:" (broken rate by month). In the originals: Dashboard 2, "Broken-promise rate by month and area" (also "Deliveries recorded per month" on the trust page) |
| Item performance | Dashboard 1 (Merna edit), "Item Performance:" (broken rate by category). In the originals: Dashboard 2, page "Item performance": rate, margin, excess and review cost by product category |
| Customer insights | Dashboard 1 (Merna edit), "Customer Insights:" (score by days before or after the promised day). In the originals: Dashboard 1 (what broken promises do to reviews, and what the reviews say) and Dashboard 3 (states, demand per resident, local sellers) |
| Figures match the Gold tables | `design_doc_numbers`: all 59 printed results recomputed from Gold; checks 19 and 22 tie the metric view to Gold; `07_dashboard_views.sql` stops the job if the days-later view disagrees with the metric view |
| Live connection, when live beats an extract, a fallback | Live: every widget queries the warehouse; see "Live data, an extract, and the demo-day fallback" in the project overview. Fallback: `tools/save_fallback.py` saves every widget's data and the screenshots to `../olist_fallback/index.html` |

## 4. Design and interactivity

| The rubric asks | Where |
| --- | --- |
| A user-facing filter | Purchase month, customer region, seller state, customer state, product category |
| A silent developer filter | The analysis window and the judged-order rule inside the metric view, which no reader can remove; the item charts' dataset keeps the 15 largest categories |
| Clear titles and labels, polished layout | Every page opens with its reader and question; one colour rule on every page; a comparison next to every headline card |
| Tooltips rewritten as sentences | Routes, categories and regions: hover a name for one sentence written in SQL (the `summary` columns of `07_dashboard_views.sql`) |
| Filter actions linking views | Clicking a bar or a point filters the other widgets of its page that read the same data (for example a bar of "Review score by days before or after the promised day" filters the cards of Dashboard 1) |
| A parameter | "Days added" on Dashboard 2 (0 to 10, default 3) drives "Now vs a later promise" |

## 5. Business insight

| The rubric asks | Where |
| --- | --- |
| A stated business question, two or more findings, fitting chart types | The question opens the design document and every dashboard; findings: the bad-review share, Sao Paulo to Rio, the busy months, local sellers, products that do not matter; chart choices in "Why these charts" |
| A recommendation a manager can act on | A delay notice before the review survey; carrier review and busy-month capacity on the routes table ("First step"); a recruiting pilot in Rio |
| Limits and assumptions named, takeaways on the dashboards | "Read with care" notes, the window and margin notes, the sensitivity table in the metric dictionary, and a note on every chart |

## 6. Presentation and live demo

| The rubric asks | Where |
| --- | --- |
| Within 20 minutes, showing the data flow from tables to dashboard | 13 slides of about 14.75 minutes plus a live demo of about 4; slide 3 and, live, Catalog Explorer's lineage from `fact_orders` to the dashboards |
| Why Gold is shaped as it is (grain, pre-aggregation) | One row per order and per item; rates a filter must recalculate in the metric view, rules over many orders stored in three small Gold tables (slide 3, `docs/lineage.md`) |
| Likely business questions answered | The team's presentation prep sheet, and the Genie space live |

## 7 and 8. Individual Q&A, collaboration

Each of us prepares our own components and one teammate's, with practice questions by area in the presentation prep sheet. The one-page contribution log is `deliverables/olist_contribution_log.docx`; each of us fills in our names, commits our own reviews and submits a peer evaluation.

## Bonus

| Area | Where |
| --- | --- |
| Dashboard AI integration | The Ask Olist Genie space, linked to every dashboard, with our definitions as instructions; 11 of 11 benchmark questions right; spec and tests in `genie/` and `tools/deploy_genie.py`. Trade-offs in the project overview |
| Agent Bricks or similar | `ai_classify` labels 10,035 bad reviews (`sql/11_review_topics.sql`); it changes the reading of Dashboard 1 (an estimate instead of a floor, and a second problem on kept promises); tested against our hand reading, with its cost and limits in the project overview |
