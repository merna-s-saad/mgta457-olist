# Project overview

## The question and the answer

Olist lets small Brazilian shops sell on the big marketplaces, and its carriers deliver the orders. Every customer sees a promised delivery date at checkout. We asked where Olist breaks that promise, what a broken promise costs, and what Olist should fix first.

- **What it costs.** 8.6% of the orders we judge broke their promise, but they make up 36.7% of the orders in the window with a 1 or 2 star review, canceled ones included. Of the late parcels with a review, 70.1% were reviewed before they arrived, at 1.65 stars against 3.72 after. In their own words, 66.4% of the 1-2 star reviews with text on broken promises say the parcel was late or missing, against 19.1% on kept ones; read by a language model, the share on broken promises is 86.0%, and on kept promises 57.9% of the bad reviews are about a damaged, defective or wrong product instead.
- **Where it happens.** One route, Sao Paulo to Rio de Janeiro, has 678 more broken promises than the national rate predicts, more than the next nine routes together (637). The Northeast breaks promises in ordinary months too; three busy months hold 22.1% of orders but 42.9% of broken promises. The product does not explain it: each of the 15 largest categories breaks between 7.3% and 10.3% of its promises.
- **What to fix first.** Promising three days later only brings the rate from 8.6% to 6.6%, and 72.2% of the late parcels from one seller reached the carrier on time (92.3% of the on-time ones did), so most of the fix is on the routes and the carriers. Rio buys 56.4 orders per 100,000 residents against 71.7 in Sao Paulo, but has a quarter of its sellers per resident; its local sellers broke 7.7% of promises against 17.1% for Sao Paulo sellers, which supports a measured recruiting pilot in Rio.

## What we deliver

| Deliverable | Where |
| --- | --- |
| Dashboard design document (5 pages, sketches, user flow) | `deliverables/olist_design_document.docx`, source `docs/design_doc.md` |
| Databricks lakehouse: curated Unity Catalog tables | catalog `olist`: `raw` (Bronze), `analytics` (Silver, Gold, metric view, checks) |
| SQL workflow (the transformation layer) | `sql/00_setup.sql` to `sql/07_dashboard_views.sql`; files 03 to 07 also run as one Databricks job that stops if a check fails. Files 03 and 04 apply changes with MERGE; `sql/10_merge_replay.sql` and `tools/replay_merge.py` show it on a replayed later extract |
| Three dashboards, 5 pages, 30 visuals | Databricks AI/BI (accepted by the professor in place of Power BI); files in `dashboards/` |
| Ask Olist, a Genie space for questions in plain English | Databricks, linked to every dashboard; spec in `genie/ask_olist.json`, 11 of 11 benchmark questions correct on the latest run |
| What the bad reviews are about, read by a language model | `sql/11_review_topics.sql`, Databricks AI Functions (`ai_classify`) |
| A demo-day fallback | `tools/save_fallback.py` writes every widget's data and the screenshots to `../olist_fallback/` |
| Contribution log (one page) | `deliverables/olist_contribution_log.docx` |
| A weekly rebuild and an alert on Sao Paulo to Rio | Databricks job and SQL alert; settings in `jobs/`, the alert's query in `sql/09_alert_sp_rj.sql` |
| Final documentation (this document) | `deliverables/olist_final_documentation.docx` |
| Presentation | `deliverables/olist_presentation.pptx` |
| Code | GitHub `rsm-aaljarallah/mgta457-olist` (private; access on request) |

## The three dashboards

Each dashboard has one reader, in the order of the story: what it costs, where it happens, what to change.

**Dashboard 1, What broken promises cost**, for the Head of Customer Experience: three headline cards, each next to its comparison, then the review score by days early or late, and on-time against late orders delivered in the same week. On every page gray is context, red sets broken promises against kept or later ones, and blue marks what a chart's note talks about.

![Dashboard 1: What broken promises cost](img/dash_1_cost.png "width=6.3")

Below the charts, two cards say what the 1-2 star reviews complain about, with the Portuguese words the count looks for and how often they are right.

![Dashboard 1: what the 1-2 star reviews say](img/dash_1_words.png "width=6.3")

A last chart shows the same reviews read by a language model (Databricks `ai_classify`), whose labels are stored in a table so the dashboard never calls the model. On broken promises 86% are about a late or missing parcel; on kept promises 58% are about a damaged, defective or wrong product, a second problem for the sellers and the product team.

![Dashboard 1: what the 1-2 star reviews are about, read by AI](img/dash_1_ai.png "width=6.3")

**Dashboard 2, Where promises break**, for the Head of Logistics: the routes to fix first with their fix type (hover a route for its story in one sentence), the monthly rate by area, the "promise later" test with a drop-down for the days added, and where the days go.

![Dashboard 2: routes to fix first](img/dash_2_routes.png "width=6.3")

![Dashboard 2: why there are two kinds of fix](img/dash_2_charts.png "width=6.3")

Its second page, **Item performance**, asks whether some products break more promises. They do not: the 15 largest categories, 78.9% of judged orders, break between 7.3% and 10.3% of their promises, and a broken promise costs between 1.86 and 2.31 stars in each. Only health beauty, watches gifts and baby stay above the national rate once their margin is taken off, by 0.1 to 0.6 points, so the fix stays on the routes. A table below the charts lists all 75 categories.

![Dashboard 2, page 2: item performance](img/dash_2_items.png "width=6.3")

Its third page, **Can we trust it**, shows all 26 pipeline checks, what each Silver rule did, the rows set aside, why the analysis stops in August 2018, and the fairness check by region.

![Dashboard 2, page 3: Can we trust it](img/dash_2_trust_checks.png "width=6.3")

![Dashboard 2, page 3: the data window and fairness by region](img/dash_2_trust_window.png "width=6.3")

**Dashboard 3, Where local sellers would help**, for the Head of Seller Acquisition, here filtered to Rio de Janeiro customers.

![Dashboard 3: states, and local against Sao Paulo sellers for Rio](img/dash_3_local_rio.png "width=6.3")

![Dashboard 3: where the funnel recruits](img/dash_3_shares.png "width=6.3")

**Ask Olist**, a Genie space, takes the questions the dashboards do not chart. Genie writes the SQL against the metric view, the route list and two small Gold tables, runs it, and shows the SQL with the answer. Its instructions hold our definitions (judged, broken, route, busy month), and six example questions carry SQL we trust. We test it with benchmark questions whose answers we know: the first run missed 1 of 10 (a rate written as a percentage); after one fix to its instructions it got 10 of 10, then 11 of 11 with one more question. Below, it compares Rio with Sao Paulo.

![Ask Olist: Genie compares Rio de Janeiro with Sao Paulo](img/genie_answer.png "width=6.3")

## How readers interact

Readers filter by purchase month, customer region, seller state, customer state and product category. Two filters are ours and hidden from them: the analysis window and the judged-order rule live inside the metric view, so no reader can count an order we do not judge, and the item charts' dataset keeps the 15 largest categories. A parameter, "Days added", sets how many days later the promise would be (0 to 10). Hovering over a route, a category or a region shows one sentence written in SQL; clicking a bar filters the other widgets on its page; and every dashboard opens the Ask Olist Genie space for the questions it does not chart.

## Live data, an extract, and the demo-day fallback

The dashboards are connected live: each widget sends its query to the SQL warehouse, through the metric view, when the page opens or a filter changes. Live is the right choice here for three reasons. A rate has to be recalculated for every combination of filters, which an extract could only do by shipping every order or every combination in advance. The data is rebuilt every week behind a gate, so the dashboards should show the last checked build rather than a copy someone forgot to refresh. And Unity Catalog keeps one set of permissions and one definition of each metric for the dashboards, Genie and the alert. An extract would be better without a warehouse or a network, for readers outside the workspace, or for a fixed snapshot such as the numbers of a printed report. A published dashboard already shows the results of its last refresh, which covers a short outage. For demo day we also keep a snapshot: `tools/save_fallback.py` asks the warehouse each widget's question with no filter set and saves the answers as CSV files, next to the screenshots, in `../olist_fallback/index.html`, which opens without a network. The snapshot says when it was taken; the live dashboards stay the source of truth.

## AI in the project: what it adds and what it costs

**Ask Olist (Genie).** It answers the questions a manager asks after reading a chart, such as how Rio compares with Sao Paulo in a given month, without an analyst writing SQL, and it reads the same metric view as the dashboards, so its definitions are ours. Accuracy: we test it with benchmark questions whose answers we know; the first run missed 1 of 10 (a rate written as a percentage), one fix to its instructions brought it to 10 of 10, and it now answers 11 of 11. It can still misread a question, so it always shows the SQL it ran, and the benchmarks run again after any change (`python3 tools/deploy_genie.py --eval`). Cost: every question runs a query on the SQL warehouse, so it costs warehouse time like a dashboard query; on our Free Edition workspace it costs nothing. Alternatives: more charts answer only the questions we foresaw; an analyst answers anything but slowly; pasting the data into a general chatbot would lose our definitions and Unity Catalog's permissions.

**Review topics (`ai_classify`).** The Portuguese word list behind Dashboard 1's cards is exact, free and easy to audit, but it finds only the words we thought of, so its 66.4% for broken promises is a floor. The model reads the meaning: it gives an estimate (86.0%) and names what the other bad reviews are about. Accuracy: of the 3,647 reviews the word list flags, the model calls 3,409 (93.5%) late or missing; of the 6,388 it does not flag, it still finds 1,869. On the two samples we read by hand it finds 94 delivery complaints where we found 95, and 16 where we found 18. Two runs on the same 100 reviews gave 93 and 94, so the labels are estimates, and Databricks may change the model behind the function. Cost: one model call per review, about 8 minutes for the 10,035 reviews on our warehouse; the labels are stored, and a rerun sends only new reviews to the model, so the dashboards never pay for it again. Alternatives: the word list alone (free but a floor), reading every review (accurate but slow), or a custom classifier trained on our own labels (better control, more work).

## How to run it

1. In Databricks, run `sql/00_setup.sql`, upload the files (`tools/fetch_ibge.sh`, then `tools/upload_raw.sh`), and run `sql/01_load_raw.sql`.
2. Run `sql/02_profile_bronze.sql` (read-only; every query lists the value it should return).
3. Run `sql/03_silver.sql` to `sql/07_dashboard_views.sql` in order, or run them as the Databricks job with `python3 tools/deploy_job.py --run`. The same command sets the job to run every Monday and creates the alert on Sao Paulo to Rio.
4. Check `olist.analytics.pipeline_checks`: every row must say PASS before a dashboard is refreshed. The last statement of `06_checks.sql` fails when one does not, so the job stops before the dashboard views and the refresh, and emails its owner.
5. Build and publish the dashboards: `python3 dashboards/build_dashboards.py`, then `python3 tools/deploy_dashboards.py`. A teammate can instead import the three `.lvdash.json` files.
6. Create the Genie space and test it: `python3 tools/deploy_genie.py --eval` asks it every benchmark question and prints whether each answer matched.
7. Show the MERGE at work: `python3 tools/replay_merge.py` replays a later extract and writes `docs/merge_replay.md`.
8. Label the bad reviews once with `sql/11_review_topics.sql`, and save the demo-day snapshot with `python3 tools/save_fallback.py`.

## Result of the last build

All 26 pipeline checks pass. 3 of 415,201 order, item, payment and review rows were set aside (0.001%), plus 27 location points outside Brazil. All 59 results printed in the design document are recomputed from Gold by `design_doc_numbers` and match. The Gold tables declare 9 primary and 15 foreign keys, and every foreign key finds its row (check 14). An audit on 2026-11-24 rebuilt every order from the source files independently and found the same numbers; the metric dictionary shows how the answer holds up under other definitions. On 2026-11-26 the Genie space answered all 11 of its benchmark questions correctly on its latest run, and the alert, made to evaluate on the spot, read OK on its real rule, triggered on a lowered one, and read OK on a route with no orders. On 2026-12-02 the six merged tables, rebuilt from empty, reproduced every row of the earlier build; the MERGE replay passed (see its section); and the job ran twice in a row, the second time changing no row.

## The rest of this document

The rubric check maps every line of the course rubric to the place it is met. The lineage map traces every table from the source files to the dashboards, the Genie space and the alert, and shows the declared star schema and the rebuild job; the MERGE replay follows it. The metric dictionary defines every number. The data dictionary lists every column. The data quality log gives the grain of each table, what the profile found and the 31 rules with their reasons. The AI usage log records every AI-assisted change and who reviewed it.
