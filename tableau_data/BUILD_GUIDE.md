# Rebuilding the Olist dashboard in Tableau Public

Click-by-click, written for someone who has never opened Tableau. Everything here
happens in a web browser. You do not need Tableau Desktop.

**Before you start, read this once.** Tableau Public is *public*. Anything you save
there can be seen and downloaded by anyone with the link. The data in
`olist_tableau.xlsx` is from a public Kaggle dataset, so that is fine here — but
never put private data in Tableau Public.

**What you are building:** one dashboard called **Olist Delivery Promises**, with
three sections that match our three Databricks dashboards:

| Section | Matches | Question it answers |
|---|---|---|
| 1. What broken promises cost | `olist_1_what_broken_promises_cost` | What does a missed delivery promise cost us in reviews? |
| 2. Where promises break | `olist_2_where_promises_break` | Which routes, regions and months break promises? |
| 3. Where local sellers would help | `olist_3_where_local_sellers_would_help` | Where would recruiting local sellers help most? |

**Time:** about 90 minutes for the core charts, longer if you add every extra.

---

## The colours we use

Our dashboard uses one colour rule. Keep it, so the Tableau version reads the same.

| Colour | Hex | Means |
|---|---|---|
| Grey | `#919191` | A promise **kept**, or a neutral bar |
| Red | `#FF3621` | A promise **broken** |
| Blue | `#3A7DC9` | The thing we want you to look at (Rio, carrier time, funnel recruits) |
| Amber | `#FFAB00` | The Northeast |
| Dark grey | `#5F6368` | A second neutral bar |

You type these codes in later. There is a step for it.

---

## Part A — Open Tableau Public and load the data

1. Go to **https://public.tableau.com** in Chrome.
2. Click **Sign In** (top right) and sign in. If you have no account, click
   **Sign Up** — it is free. You need an account to save anything.
3. In the **top navigation bar**, next to **Learn**, click **Create**.
4. Choose **Web Authoring**.
5. A screen appears asking for data. Click **Upload from computer**.
6. Choose the file **`tableau_data/olist_tableau.xlsx`** from this project folder.
7. Wait. The file has 99,441 rows in one sheet, so the upload takes a minute or two.
8. You now see the **Data Source** page. On the left is a list of sheets from the
   Excel file: `index`, `d1_broken_rate`, `d2_routes`, `combined_orders`, and so on.

### What the sheets are

- **`combined_orders`** — one row per order, 99,441 rows. **This is the important
  one.** Every chart that needs to react to a filter is built from it.
- **`d1_…`, `d2_…`, `d3_…`** — one sheet per chart, holding exactly the numbers
  that chart shows in Databricks. Use these for tables and for the state-level
  charts, which are already summarised and cannot be rebuilt from orders.
- **`index`** — a contents page: which sheet feeds which chart. Open it in Excel
  if you lose your place.

9. Drag **`combined_orders`** from the left list onto the big canvas in the middle.
10. At the bottom left, click the tab called **Sheet 1**. You are now in the place
    where you build a chart. Tableau calls each chart a **worksheet**.
11. **A "Creating Extract…" box appears and sits there for about a minute.** That is
    normal: Tableau Public always copies the data into its own store, and
    `combined_orders` is 99,441 rows. Wait for it. Nothing is wrong.

> **If the upload fails** because the file is too big: open the xlsx in Excel,
> delete the `combined_orders` sheet, save as `olist_tableau_small.xlsx`, and
> upload that. You then lose the cross-chart filter and must build every chart
> from its own `d1_/d2_/d3_` sheet. Everything else in this guide still works.

---

## Part B — Make the calculated fields

A *calculated field* is a formula. Our Databricks metric view computes rates and
medians for us; Tableau has to be told how. Do this once and every chart can use them.

For **each** row in the table below:

1. In the left panel, find **Data**. Click the small **▾** next to the data source
   name → **Create Calculated Field…**
2. Type the **Name** exactly as written.
3. Delete anything in the formula box and type the **Formula** exactly as written.
4. You should see a green **The calculation is valid** message at the bottom left.
   If you see red, check for a missing bracket.
5. Click **OK**.

| Name | Formula |
|---|---|
| `Judged orders` | `SUM(IF [Is Judged] THEN 1 ELSE 0 END)` |
| `Broken orders` | `SUM([Is Broken])` |
| `Broken-promise rate` | `[Broken orders] / [Judged orders]` |
| `Broken rate if 3 days later` | `SUM([Is Broken If 3 Days Later]) / [Judged orders]` |
| `Avg score kept` | `AVG(IF [Promise Outcome] = 'Kept' THEN [Review Score] END)` |
| `Avg score broken` | `AVG(IF [Promise Outcome] = 'Broken' THEN [Review Score] END)` |
| `Median days to deliver` | `MEDIAN([Delivery Days])` |
| `Avg days to carrier` | `AVG([Days To Carrier])` |
| `Avg days carrier to customer` | `AVG([Days Carrier To Customer])` |
| `Low reviews` | `SUM([Is Low Review])` |
| `Low reviews after broken promise` | `SUM(IF [Promise Outcome] = 'Broken' THEN [Is Low Review] ELSE 0 END)` |
| `Share of low reviews after a broken promise` | `[Low reviews after broken promise] / [Low reviews]` |

> **Watch the little icon next to each field.** `T|F` means true/false and works in
> `IF [Field] THEN …`. `#` means a number. `Is Judged` is `T|F`, but `Is Broken` and
> `Is Low Review` are `#` (they hold 1 or 0), so they must be summed directly —
> `IF [Is Low Review] THEN` is invalid and Tableau turns the whole formula red.
>
> Tableau renames columns when it loads them: `is_judged` becomes `Is Judged`,
> `days_to_carrier` becomes `Days To Carrier`. That is why the formulas use
> capitals and spaces. If a field name in a formula turns red, click the little
> arrow to the right of the formula box to see the real list of field names and
> pick from it.

### Changing how a field is aggregated

Dropping a number on Rows gives you `SUM(…)`. To change it, **right-click** the green
pill → **Measure** → **Average** (or Median). Left-clicking the pill's small arrow
often just selects it; the right-click menu is the reliable one.

### Format the rate as a percentage

6. In the left panel, right-click **`Broken-promise rate`** → **Default
   Properties** → **Number Format…**
7. Choose **Percentage**, set **Decimal places** to **1**, click **OK**.
8. Do the same for **`Broken rate if 3 days later`** and
   **`Share of low reviews after a broken promise`**.

---

## Part C — Section 1: What broken promises cost

### C1. The headline number (a "counter")

1. At the bottom, click the **New Worksheet** icon (a small bar chart with a `+`).
2. Right-click its tab → **Rename** → type `1 Broken promise rate` → Enter.
3. From the left panel, drag **`Broken-promise rate`** onto the box marked **Text**
   in the **Marks** card (middle left of the screen).
4. In the **Marks** card, change the dropdown that says *Automatic* to **Text**.
5. The big number appears. Click **Format** (top menu) → **Font** → set size to
   **28pt** so it reads as a headline.
6. **The quick way to set the title:** a worksheet's title is its name, so instead of
   editing the title, just double-click the worksheet tab at the bottom and rename it
   to **`Orders with a broken promise`**. The title follows. Do this for every chart
   and you never touch Edit Title at all.

You should see **8.6%**. If you see something far from that, your formula is wrong
— check `Judged orders` and `Broken orders`.

### C2. Review score by days before or after the promised day (bar chart)

> **Simpler than the dual-axis recipe below, and what was actually built:** put
> **`Promise Bucket Label`** on Columns, **`Review Score`** on Rows (right-click →
> Measure → Average), **`Promise Outcome`** on **Color**, and drag `Promise Outcome`
> to **Filters** as well, unticking **Not judged**. Each bucket is either kept or
> broken, so you get one grey or red bar per bucket — the same picture, far fewer
> steps. To set the exact colours: **Color** → **Edit Colors…** → **double-click** the
> swatch beside a value → type the hex (`#FF3621` for Broken, `#919191` for Kept).


1. New worksheet. Rename it `1 Score by bucket`.
2. Drag **`Promise Bucket Label`** to **Columns** (the shelf across the top).
3. Drag **`Avg score kept`** to **Rows**.
4. Drag **`Avg score broken`** to **Rows** as well, so it sits to the right of the
   first one.
5. On the second pill in Rows, click its **▾** → **Dual Axis**. Then right-click
   the right-hand axis → **Synchronize Axis**.
6. In the **Marks** card you now have two sub-cards. For each one, set the dropdown
   to **Bar**.
7. Colour them: click **Color** in the first sub-card → **More Colors…** → type
   `919191` in the hex box → OK. In the second sub-card do the same with `FF3621`.
8. Right-click the **left axis** → **Edit Axis…** → set **Title** to
   **`Average review score`**. Close.
9. Right-click the **bottom axis** → **Edit Axis…** → set **Title** to
   **`Delivered, compared with the promised day`**. Close.
10. Edit the worksheet title to:
    **`Review score by days before or after the promised day`**
    and on a second line, 10pt grey:
    **`The score holds while orders arrive early, then falls right after the promised day.`**

The labels on the bottom read `1. 15+ days early`, `2. 8-14 days early`, and so on.
The numbers in front are there so the axis sorts early-to-late. Leave them.

### C3. On time vs late, same delivery time (side-by-side bars)

Same steps as C2, with these differences:

- Columns: **`Delivery Time Band`**
- Rows: **`Avg score kept`**, then **`Avg score broken`**
- Instead of Dual Axis, drag **`Measure Names`** onto **Color** in the Marks card,
  which gives you two bars side by side.
- Colours: click **Color** → **Edit Colors…** → click `Avg score kept` → assign
  `919191`; click `Avg score broken` → assign `FF3621`.
- Bottom axis title: **`Days from purchase to delivery`**
- Left axis title: **`Average review score`**
- Worksheet title: **`On time vs late, same delivery time`**

### C4. The other counters in section 1 (optional but quick)

Repeat C1 for each row below — new worksheet, drag the field to **Text**, set the
mark to **Text**, set the title.

| Worksheet name | Field to drag | Title to type |
|---|---|---|
| `1 Low reviews` | `Share of low reviews after a broken promise` | `1-2 star reviews that follow a broken promise` |
| `1 Score kept` | `Avg score kept` | `Average review, promise kept` |
| `1 Score broken` | `Avg score broken` | `Average review, promise broken` |

---

## Part D — Section 2: Where promises break

### D1. Broken-promise rate by month and area (line chart)

1. New worksheet. Rename `2 Rate by month and area`.
2. Drag **`Purchase Month`** to **Columns**.
3. Click the pill's **▾** → choose **Month, Year** (the one that shows
   `May 2017`, not just `May`), so every month gets its own point.
4. Drag **`Broken-promise rate`** to **Rows**.
5. Drag **`Customer Area`** to **Color** in the Marks card.
6. Set the Marks dropdown to **Line**.
7. Click **Color** → **Edit Colors…** and assign:
   - `Rio de Janeiro` → `3A7DC9` (blue)
   - `Northeast` → `FFAB00` (amber)
   - everything else → shades of grey, so the two above stand out.
8. Bottom axis title: **`Purchase month`**. Left axis title: **`Broken-promise rate`**.
9. Title: **`Broken-promise rate by month and area`**, second line 10pt grey:
   **`Busy months: Nov 2017, Feb 2018 and Mar 2018. August 2018 is a partial month.`**

### Putting two measures on one chart — the recipe that works

D2 and D3 each show **two measures side by side**. In web authoring, dragging the
second measure onto the axis of the first does nothing, and dropping it on the pill
*replaces* it. Use this instead — it is the only route that worked:

1. Drag **`Measure Values`** to **Rows**. Tableau brings in *every* measure.
2. Drag **`Measure Names`** to **Columns** — **not** to Colour. (Measure Names will
   not land on Colour from the data pane; put it on Columns and colour follows.)
3. Right-click the **`Measure Names`** pill on Columns → **Edit Filter…**
4. Clear the search box, click **(All)** once to untick everything, then type a word
   that matches only the measures you want and click **(All in Search)** → **OK**.
   Clicking the individual checkboxes selects the row instead of ticking it; the
   search box plus **(All in Search)** is the reliable way.

### D2. Now vs a promise 3 days later (grouped bars)

- Rows: **`Measure Values`**, filtered via Measure Names to **`Broken-promise rate`**
  and **`Broken rate if 3 days later`**
- Columns: **`Customer Region`**, then **`Measure Names`**
- Colours: `Broken-promise rate` → red, `Broken rate if 3 days later` → grey
- Title: **`Now vs a promise 3 days later, by region`**

Northeast comes out highest on both bars.

### D3. Where the days go (grouped bars)

1. New worksheet. Rename `2 Where the days go`.
2. Columns: **`Promise Outcome`**, then **`Measure Names`**.
3. Rows: **`Measure Values`**, filtered to **`Avg days to carrier`** and
   **`Avg days carrier to customer`**.
4. Put **`Promise Outcome`** on **Filters** and untick **`Not judged`** — otherwise a
   third, meaningless column appears.
5. Colours: `Avg days to carrier` → `919191`, `Avg days carrier to customer` → `3A7DC9`.
6. Title: **`Where the days go: purchase to carrier, carrier to customer`**.

Check the numbers against Databricks: broken = 6.0 days to carrier and 27.9 days
carrier-to-customer; kept = 3.0 and 8.0.

### D4. Routes to fix first (a table — uses its own sheet)

This one is *not* built from `combined_orders`. It is already ranked.

1. In the left panel, click the **Data Source** tab at the bottom.
2. Drag the sheet **`d2_routes`** onto the canvas, next to `combined_orders`.
   When Tableau asks how to relate them, click **Cancel / Create new data source**
   so it stays separate — these two do not join.
   *(If web authoring will not let you add a second table, upload the xlsx a second
   time and pick only `d2_routes`. Two data sources in one workbook is normal.)*
3. New worksheet. Rename `2 Routes to fix first`.
4. With `d2_routes` selected as the data source, drag these to **Rows**, in order:
   `Excess Rank`, `Route`, `Orders`, `Broken Pct`, `Margin Pts`, `Excess Broken`,
   `Fix Type`, `First Step`.
5. Set the Marks dropdown to **Text**. You now have a table.
6. Sort by `Excess Rank` ascending: click the small sort icon on that column.
7. Title: **`Routes to fix first`**, second line 10pt grey:
   **`Ranked by excess broken promises. Under 100 orders gets no fix type.`**

### D5. Pipeline checks (a table — proves the data is sound)

Same as D4 but with the **`d2_checks`** sheet, columns `Check No`, `Check Name`,
`Result`, `Detail`. Title: **`Pipeline checks`**, second line:
**`Every row should say PASS.`** There are 26 rows and all say PASS.

---

## Part E — Section 3: Where local sellers would help

### E1. Local vs Sao Paulo sellers: broken-promise rate

1. New worksheet, using **`combined_orders`**. Rename `3 Rate local vs SP`.
2. Columns: **`Seller Location`**. Rows: **`Broken-promise rate`**.
3. Marks: **Bar**. Drag **`Seller Location`** to **Color**.
4. Click **Color** → **Edit Colors…** and assign
   `Same state as customer` → `3A7DC9` (blue — this is the point of the chart),
   the rest → `919191`.
5. Left axis title: **`Broken-promise rate`**. Bottom axis title: **`Seller`**.
6. Title: **`Local vs Sao Paulo sellers: broken-promise rate`**.

### E2. Local vs Sao Paulo sellers: median days to deliver

Same as E1, but Rows is **`Median days to deliver`**, the left axis title is
**`Median days from purchase to delivery`**, and the title is
**`Local vs Sao Paulo sellers: median days to deliver`**.

### E3. States scatter (uses its own sheet)

The two `d3_` sheets live in their own small file, **`olist_tableau_d3.xlsx`**, so
you are not re-uploading the big workbook. Add each one as its **own data source**:
**Data** → **New Data Source** → **Files** → **Upload from computer** → pick the file,
then drag just the one sheet onto the canvas. Do this twice, once per sheet —
do not try to relate them to `combined_orders`, they share no key.

1. Add **`d3_states_scatter`** as a data source.
2. New worksheet. Rename `3 States scatter`.
3. Columns: **`Orders Per 100K`**. Rows: **`Broken Pct`**.
   You get **one** mark at this point; that is expected.
4. Drag **`State Name`** to **Detail** — now there are 27 marks.
5. Marks dropdown → **Circle** (Automatic draws hollow rings).
6. Drag **`Highlight`** to **Color**. Assign `Rio de Janeiro` → blue,
   `Other states` → grey.
7. Drag the **`State Name`** pill from **Detail** onto **Label** so each dot is named.
   (Dragging the field a second time from the data pane does not work; move the pill.)
8. Title: **`3 · Which states drive it: orders per 100,000 residents vs broken-promise rate`**.

Rio de Janeiro sits alone top-right: high volume *and* a high break rate.

### E4. Share of orders, sellers and funnel recruits, by state

1. Add **`d3_shares_by_state`** as its own data source (same upload trick as E3).
2. New worksheet. Columns: **`Measure Names`**, then **`Measure Values`**.
   Rows: **`State`**.
3. Drag the stray **`d3_shares_by_state (Count)`** pill off the **Measure Values**
   card so only the three percentages remain.
4. Drag **`Measure Names`** to **Color** as well, so the three panes are colour-coded:
   `Pct Of Orders` → blue, `Pct Of Sellers` → amber, `Pct Of Funnel Recruits` → grey.
5. Sort the states: right-click the **`State`** pill → **Sort…** → Sort By **Field**,
   Descending, Field Name **`Pct Of Orders`**, Aggregation **Sum**.
6. Title: **`Share of orders, sellers and funnel recruits, by state`**.

São Paulo should lead all three, and its seller share (~60%) should be clearly
larger than its order share (~42%) — that gap is the point of the chart.

### A note on colours in web authoring

**Color → Edit Colors…** in the browser has **no hex box** — only the palette
swatches. Assign a colour by clicking the item's **label text** in the left list,
waiting a beat, then **double-clicking** the swatch. Clicking the row (rather than
the label) or firing both clicks at once silently does nothing. The Tableau 10
palette's blue, orange, red and grey are close enough to our
`3A7DC9 / FFAB00 / FF3621 / 919191` scheme; keep the *roles* consistent
(grey = neutral, red = broken, blue = the point of the chart) even though the exact
hex values differ from the Databricks version.

---

## Part F — The filter

This is the step that makes it feel like our dashboard. One filter, driving every
chart built from `combined_orders`.

1. Open any worksheet that uses `combined_orders` (say `1 Broken promise rate`).
2. Drag **`Customer Region`** from the left panel onto the **Filters** shelf.
3. In the box that appears, tick **All**, then click **OK**.
4. Right-click the `Customer Region` pill on the Filters shelf → **Show Filter**.
   A list appears on the right.
5. Right-click that pill again → **Apply to Worksheets** → **All Using This Data
   Source**. **This is the important click.** Without it the filter only changes
   one chart.
6. Repeat steps 2–5 for **`Category`** (our "Product category" filter) and, if you
   want the third one, **`Customer State`**.

> The charts built from `d2_routes`, `d2_checks` and `d3_states_scatter` will
> **not** react to this filter, because they come from different sheets that are
> already summarised. That matches our Databricks dashboard, where the routes table
> and the state scatter also ignore most filters. It is not a mistake.

---

## Part G — Build the dashboard

1. At the bottom of the screen, click the **New Dashboard** icon (next to the new
   worksheet icon — it looks like a grid).
2. Right-click its tab → **Rename** → type **`Olist Delivery Promises`** → Enter.
3. On the left, under **Size**, choose **Fixed size** → **Custom** and set
   **1200 × 4600**. Leave it on *Automatic* and every object stretches to whatever
   window the viewer has, which makes a twelve-chart stack unreadable.
4. Drag each worksheet from the left list onto the canvas **in reading order**.
   To add one *below* everything already there, scroll the canvas to the bottom and
   drop it on the lower edge of the last chart.

   **Section 1 — What broken promises cost**
   counters, then `Review score by days before or after the promised day`

   **Section 2 — When and where promises break**
   `2 · When and where promises break: rate by month and area`,
   `Now vs a promise 3 days later, by region`,
   `Where the days go: purchase to carrier, carrier to customer`

   **Section 3 — Which states drive it**
   `3 · Which states drive it: …`, `Share of orders, sellers and funnel recruits, by state`

5. **Section headers.** A Text object *works*, but a tiled text object claims a huge
   share of the canvas and shrinking it is fiddly (see the resize note below). The
   simpler, sturdier route — and what the published version does — is to put the
   section number in the **title of the first chart of each section**: double-click
   the worksheet's tab, type `2 · When and where promises break: …`, Enter.
6. **Resizing a tiled object**: select it first, then drag the small grey **grip** in
   the middle of its bottom border. Dragging the border line itself does nothing, and
   dragging the grip without selecting the object first re-opens its editor instead.
   Expect this to take a couple of tries.
7. Put the filters where people will see them. Click any chart on the dashboard,
   then the small **▾** in its top-right corner → **Filters** → tick **Category** and
   **Customer State**.
8. For each filter card, click its **▾** → **Apply to Worksheets** → **All Using
   This Data Source**, so it still drives everything after being moved, and set it to
   **Multiple Values (dropdown)** — the default list shows all 75 categories and eats
   the whole right-hand column.
9. Tidy up: hide any legend you do not need by clicking its **▾** → **Hide Card**.

> **Known rough edge.** The four big-number counters at the top are narrow
> worksheets, so their titles wrap and clip (`Avera / reviev / promi / kept`). The
> numbers themselves are correct. Shorten those worksheet names if it bothers you.

---

## Part H — Save it publicly

1. Top menu: **File** → **Save As…**
2. Name it **`Olist Delivery Promises`**.
3. Click **Save**. On Tableau Public, saving *is* publishing — the workbook is now
   live on your profile.
4. Wait for the save to finish, then look at the browser address bar. The link
   looks like:
   `https://public.tableau.com/app/profile/<your-name>/viz/OlistDeliveryPromises/Dashboard1`
5. Copy that link. That is the URL to share or embed.

### Make sure it is actually visible

6. Go to **https://public.tableau.com** → your **profile picture** → **My Profile**.
7. Find the workbook. If a small **lock/hidden** icon shows, click the **…** menu on
   the thumbnail and turn **Show on profile** on. A workbook can be saved but hidden,
   and a hidden one still has a working link but will not appear on your profile.

---

## If something looks wrong

| What you see | What it usually means |
|---|---|
| Broken rate is 0.086 not 8.6% | You skipped the percentage formatting in Part B step 6. |
| Broken rate is a huge number | You dragged `Is Broken` straight onto the chart instead of using `Broken-promise rate`. |
| A bar chart shows one giant bar | A dimension is missing from Columns. |
| The filter only changes one chart | You missed **Apply to Worksheets → All Using This Data Source** (Part F step 5). |
| Months are out of order or show as `May` | Change the date pill to **Month, Year**, not **Month** (Part D1 step 3). |
| A chart will not react to the filter | It is built from a `d1_/d2_/d3_` sheet, not from `combined_orders`. Expected — see the note in Part F. |
| Upload fails or the page hangs | The `combined_orders` sheet is large. See the fallback note at the end of Part A. |

---

## Where the numbers come from

Every sheet in `olist_tableau.xlsx` is the exact result of the query the matching
Databricks chart runs — read on 2026-11-29 from the workspace `dbc-6c354b11-411a`,
where the whole pipeline was rebuilt from the original source files and verified
against the team's live build (all 21 Silver and Gold tables match, and all 26
pipeline checks pass).

`combined_orders` is one row per order, straight from `olist.analytics.fact_orders`
with the region, area and seller-location columns the metric view defines. That is
why Tableau can recompute the rates and medians under any filter: averages of
averages would be wrong, so the orders had to come over one by one.

Open the **`index`** sheet in the workbook to see which sheet feeds which chart.
