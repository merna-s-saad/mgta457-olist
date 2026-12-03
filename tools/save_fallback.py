"""Save the demo-day fallback: every dashboard widget's data as CSV, and one offline page to show them.

    python3 tools/save_fallback.py [output folder]      (default: ../olist_fallback)

Why: the three dashboards query the SQL warehouse live, so a slow or stopped
warehouse on demo day would leave them loading. This saves a snapshot that needs
no warehouse and no network: open <output>/index.html in any browser. It shows
the dashboard screenshots of docs/img and, under each, the table behind every
widget, with the time the snapshot was taken.

How: the tool reads each file in dashboards/ and asks Databricks the question each
widget asks when no filter is set. A widget on the metric view becomes
SELECT <its dimensions and measures> FROM delivery_metrics GROUP BY <its
dimensions>; a widget on a view runs its dataset's SQL (a parameter takes its
default, 3 days). Each answer is also saved as <output>/<dashboard>/<widget>.csv.
The folder is kept outside the repository, because it holds data.

AI use: drafted with Claude (Anthropic), 2026-12-02 (see docs/ai_usage.md).
"""
import csv
import datetime
import html
import json
import os
import re
import shutil
import sys

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
sys.path.insert(0, os.path.join(ROOT, "tools"))
import run_dbx  # noqa: E402

OUT = os.path.abspath(sys.argv[1] if len(sys.argv) > 1 else os.path.join(ROOT, "..", "olist_fallback"))
DASHBOARDS = [
    ("olist_1_what_broken_promises_cost.lvdash.json", "Olist 1 - What broken promises cost",
     ["dash_1_cost.png", "dash_1_words.png", "dash_1_ai.png"]),
    ("olist_2_where_promises_break.lvdash.json", "Olist 2 - Where promises break",
     ["dash_2_routes.png", "dash_2_charts.png", "dash_2_items.png", "dash_2_trust_checks.png",
      "dash_2_trust_window.png"]),
    ("olist_3_where_local_sellers_would_help.lvdash.json", "Olist 3 - Where local sellers would help",
     ["dash_3_local_rio.png", "dash_3_shares.png"]),
]


def fetch(sql):
    """Run one SELECT and return (columns, rows), following every chunk of a long answer."""
    r = run_dbx.run(sql)
    if r["status"]["state"] != "SUCCEEDED":
        raise RuntimeError(r["status"].get("error", {}).get("message", "")[:500] + "\n" + sql)
    cols = [c["name"] for c in r["manifest"]["schema"]["columns"]]
    rows = list(r.get("result", {}).get("data_array") or [])
    nxt = r.get("result", {}).get("next_chunk_internal_link")
    while nxt:
        chunk = run_dbx.api("get", nxt)
        rows += chunk.get("data_array") or []
        nxt = chunk.get("next_chunk_internal_link")
    return cols, rows


def widget_sql(widget, datasets):
    q = widget["queries"][0]["query"]
    ds = datasets[q["datasetName"]]
    fields = q["fields"]
    select = ", ".join(f"{f['expression']} AS `{f['name']}`" for f in fields)
    if "asset_name" in ds:          # the metric view: group by every field that is not a measure
        dims = [f["expression"] for f in fields if not f["expression"].upper().startswith("MEASURE(")]
        return f"SELECT {select} FROM {ds['asset_name']}" + (f" GROUP BY {', '.join(dims)}" if dims else "")
    sql = " ".join(ds["queryLines"])
    for p in ds.get("parameters", []):  # a parameter takes its default value
        default = p["defaultSelection"]["values"]["values"][0]["value"]
        sql = re.sub(r":" + p["keyword"] + r"\b", default, sql)
    return f"SELECT {select} FROM ({sql})"


def title_of(widget):
    frame = widget.get("spec", {}).get("frame", {})
    return frame.get("title") or widget["name"]


os.makedirs(os.path.join(OUT, "img"), exist_ok=True)
taken = datetime.datetime.now().strftime("%Y-%m-%d %H:%M")
parts = [f"<!doctype html><html><head><meta charset='utf-8'><title>Olist fallback</title>"
         "<style>body{font-family:-apple-system,Segoe UI,Helvetica,Arial,sans-serif;margin:24px;color:#1b1f24}"
         "h1{font-size:24px}h2{font-size:20px;margin-top:40px;border-top:2px solid #ccc;padding-top:16px}"
         "h3{font-size:15px;margin:24px 0 6px}img{max-width:100%;border:1px solid #ccc;margin:8px 0}"
         "table{border-collapse:collapse;font-size:12px}td,th{border:1px solid #ddd;padding:3px 8px;text-align:left}"
         "th{background:#f3f3f3}.note{color:#555;font-size:13px}</style></head><body>",
         "<h1>Olist dashboards: offline fallback</h1>",
         f"<p class='note'>Snapshot of the published dashboards' data, taken {taken} from the Databricks SQL "
         "warehouse with no filter set. Use it only if the warehouse is slow or offline during the demo; the live "
         "dashboards are the source of truth.</p>"]
n_widgets = 0
for f, name, shots in DASHBOARDS:
    d = json.load(open(os.path.join(ROOT, "dashboards", f)))
    datasets = {ds["name"]: ds for ds in d["datasets"]}
    folder = os.path.join(OUT, f.replace(".lvdash.json", ""))
    os.makedirs(folder, exist_ok=True)
    parts.append(f"<h2>{html.escape(name)}</h2>")
    for s in shots:
        shutil.copy(os.path.join(ROOT, "docs", "img", s), os.path.join(OUT, "img", s))
        parts.append(f"<img src='img/{s}' alt='{html.escape(name)}'>")
    for page in d["pages"]:
        parts.append(f"<h3 style='font-size:17px'>Page: {html.escape(page['displayName'])}</h3>")
        for item in page["layout"]:
            w = item["widget"]
            kind = w.get("spec", {}).get("widgetType", "")
            if not w.get("queries") or kind.startswith("filter"):
                continue
            cols, rows = fetch(widget_sql(w, datasets))
            with open(os.path.join(folder, w["name"] + ".csv"), "w", newline="") as fh:
                wr = csv.writer(fh)
                wr.writerow(cols)
                wr.writerows(rows)
            n_widgets += 1
            parts.append(f"<h3>{html.escape(title_of(w))} <span class='note'>({kind}, {len(rows)} rows, "
                         f"{w['name']}.csv)</span></h3><table><tr>"
                         + "".join(f"<th>{html.escape(c)}</th>" for c in cols) + "</tr>")
            for row in rows[:40]:
                parts.append("<tr>" + "".join(f"<td>{html.escape('' if v is None else str(v))}</td>" for v in row)
                             + "</tr>")
            parts.append("</table>" + (f"<p class='note'>First 40 of {len(rows)} rows; all in the CSV.</p>"
                                       if len(rows) > 40 else ""))
parts.append("</body></html>")
open(os.path.join(OUT, "index.html"), "w").write("\n".join(parts))
print(f"saved {n_widgets} widgets and the screenshots to {OUT}; open index.html")
