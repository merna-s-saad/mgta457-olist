"""Create or update the three Olist dashboards in Databricks from dashboards/*.lvdash.json, then publish them.

    python3 tools/deploy_dashboards.py [name part] [--profile chord]

The dashboard ids are kept in dashboards/dash_ids.json, so a second run updates
the same dashboards instead of making new ones. Run dashboards/build_dashboards.py
first, and sql/06_checks.sql: do not publish unless every pipeline check says PASS.

AI use: drafted with Claude (Anthropic), 2026-11-24, from the Chord project's
deploy script (see docs/ai_usage.md). Revised with Claude, 2026-11-29: the
warehouse comes from DBX_WAREHOUSE, and a profile other than the default keeps
its dashboard ids in a file of its own, so deploying a copy into a second
workspace cannot update (or forget) the dashboards of the first.

The dashboards name their tables as olist.analytics.<view>, so a workspace that
holds the same catalog and schema needs no edit: which workspace the dashboard
reads is decided by its warehouse id, not by the JSON.
"""
import json
import os
import subprocess
import sys

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
DASH = os.path.join(ROOT, "dashboards")
WAREHOUSE = os.environ.get("DBX_WAREHOUSE", "667de8a20d9687ca")
NAMES = {
    "olist_1_what_broken_promises_cost.lvdash.json": "Olist 1 - What broken promises cost",
    "olist_2_where_promises_break.lvdash.json": "Olist 2 - Where promises break",
    "olist_3_where_local_sellers_would_help.lvdash.json": "Olist 3 - Where local sellers would help",
}

args = sys.argv[1:]
profile = "chord"
if "--profile" in args:
    i = args.index("--profile"); profile = args[i + 1]; del args[i:i + 2]
only = args[0] if args else None

# One id file per workspace. The default profile keeps dash_ids.json, which is
# the team's; any other profile gets dash_ids_<profile>.json, so deploying a copy
# into a second workspace neither updates the first workspace's dashboards nor
# overwrites the record of them.
IDS = os.path.join(DASH, "dash_ids.json" if profile == "chord" else f"dash_ids_{profile}.json")
print(f"profile {profile}, warehouse {WAREHOUSE}, ids {os.path.basename(IDS)}")


def workspace_home(profile):
    """The signed-in user's home folder, created first if it is not there yet.

    A workspace that has never been opened in a browser has no home folder, and
    `lakeview create` then fails with "Path doesn't exist". mkdirs is harmless
    when the folder is already there.
    """
    r = subprocess.run(["databricks", "current-user", "me", "--profile", profile, "-o", "json"],
                       capture_output=True, text=True, check=False)
    if r.returncode:
        sys.exit("Cannot read the signed-in user: " + r.stderr[:300])
    home = "/Users/" + json.loads(r.stdout)["userName"]
    subprocess.run(["databricks", "workspace", "mkdirs", home, "--profile", profile],
                   capture_output=True, text=True, check=False)
    return home


def read_json(path):
    with open(path) as fh:
        return json.load(fh)


ids = read_json(IDS) if os.path.exists(IDS) else {}
ok = True
for f, name in NAMES.items():
    if only and only not in f:
        continue
    body = {"display_name": name, "warehouse_id": WAREHOUSE,
            "serialized_dashboard": json.dumps(read_json(os.path.join(DASH, f)))}
    if f in ids:
        cmd = ["databricks", "lakeview", "update", ids[f]]
    else:
        cmd = ["databricks", "lakeview", "create"]
        body["parent_path"] = workspace_home(profile)
    r = subprocess.run(cmd + ["--profile", profile, "--json", json.dumps(body), "-o", "json"],
                       capture_output=True, text=True, check=False)
    if r.returncode:
        print("ERROR", f, r.stderr[:800]); ok = False; continue
    ids[f] = json.loads(r.stdout)["dashboard_id"]
    p = subprocess.run(["databricks", "lakeview", "publish", ids[f], "--warehouse-id", WAREHOUSE,
                        "--embed-credentials", "--profile", profile],
                       capture_output=True, text=True, check=False)
    print(name, ids[f], "published" if p.returncode == 0 else "PUBLISH ERROR " + p.stderr[:400])
    ok = ok and p.returncode == 0
    with open(IDS, "w") as fh:
        json.dump(ids, fh, indent=2)
sys.exit(0 if ok else 1)
