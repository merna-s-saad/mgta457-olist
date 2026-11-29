"""Run a .sql file on the Databricks warehouse, one statement at a time, and print results.

    python3 tools/run_dbx.py sql/03_silver.sql sql/04_gold.sql ...

It sends each statement through the Databricks CLI (`databricks api`, the profile in
DBX_PROFILE) to the warehouse in DBX_WAREHOUSE, and prints the rows of every SELECT. It stops at the
first statement that fails. A statement ends at a line whose code ends in ";", so
no SQL string in this project may end a line with ";".

Adapted from the Chord project's helper on 2026-11-24, so the scripts in this
repository run from a fresh clone (see docs/ai_usage.md). Which workspace they run
against is never stored here: it comes from DBX_PROFILE and DBX_WAREHOUSE, and
there is no default, so a fresh clone cannot build into someone else's catalog.

Revised with Claude, 2026-11-29, so the MERGE upserts of 03_silver.sql and
04_gold.sql can be tested in a schema of their own without editing a table name by
hand (see docs/ai_usage.md):

    --schema NAME   send every statement against olist.NAME instead of
                    olist.analytics. This rewrites the 482 `olist.analytics.<object>`
                    references AND the two `table_schema = 'analytics'` string
                    literals in 04_gold.sql and 06_checks.sql. Those two matter:
                    they read the catalog's declared keys, so without rewriting
                    them check 14 would count the live schema's constraints while
                    every other check read the dev schema, and pass for the wrong
                    reason.
    --sub OLD=NEW   replace OLD with NEW in every statement. Repeatable. Used to
                    feed a dev run its fixture, for example
                    --sub olist.raw.orders=olist.analytics_dev.raw_orders_plus_late
                    so the late-arriving rows of sql/11_dev_fixture.sql are picked
                    up without writing anything into Bronze.
    --dry-run       print the first line of each rewritten statement and send
                    nothing. Checks the rewriting and the guard offline.

With no flag the behaviour is exactly what it was: olist.analytics, no rewriting,
no guard.

The guard: as soon as --schema is given, a statement that would WRITE anywhere
but that schema is refused before it is sent, and the run stops. That holds even
when --schema names analytics itself, which is how the publish step of the
staging gate writes to analytics while still being unable to touch raw or the
staging schema. Reads are never refused, because every build has to read
olist.raw. This is what keeps a run off the tables it has no business writing.
"""
import json
import os
import re
import subprocess
import sys
import time

# Which workspace to run against. Both come from the environment and neither has
# a default, on purpose: a default would send a build at whoever's workspace the
# repository happened to be set up for, and a build writes tables. Nothing here
# runs until both are set.
#
#   export DBX_PROFILE=<your Databricks CLI profile>
#   export DBX_WAREHOUSE=<your SQL warehouse id>
WH = os.environ.get("DBX_WAREHOUSE", "")
PROFILE = os.environ.get("DBX_PROFILE", "")

SETUP = """Set the workspace first:

    export DBX_PROFILE=<your Databricks CLI profile>
    export DBX_WAREHOUSE=<your SQL warehouse id>

List your profiles with   databricks auth profiles
and your warehouses with  databricks api get /api/2.0/sql/warehouses --profile <profile>

Neither has a default on purpose. A default would point every script in this
repository at one person's workspace, and a build writes tables there."""


def need(name, value):
    """Stop with instructions rather than run against someone else's workspace."""
    if not value:
        sys.exit(f"{name} is not set.\n\n{SETUP}")

# olist.analytics as a whole word, so a schema already named analytics_dev is left
# alone and the rewriting is safe to apply twice.
SCHEMA_REF = re.compile(r"\bolist\.analytics\b")
SCHEMA_LIT = re.compile(r"(table_schema\s*=\s*)'analytics'", re.IGNORECASE)

# The statement verbs that write. The captured group is what they write to.
WRITE = re.compile(
    r"^\s*(?:CREATE\s+(?:OR\s+REPLACE\s+)?(?:TEMPORARY\s+)?"
    r"(?:TABLE|VIEW|MATERIALIZED\s+VIEW|METRIC\s+VIEW|SCHEMA|CATALOG|VOLUME|FUNCTION)"
    r"|MERGE\s+INTO|INSERT\s+(?:INTO|OVERWRITE)|UPDATE|DELETE\s+FROM"
    r"|ALTER\s+(?:TABLE|VIEW|SCHEMA)|DROP\s+(?:TABLE|VIEW|SCHEMA)|TRUNCATE\s+TABLE)"
    r"\s+(?:IF\s+(?:NOT\s+)?EXISTS\s+)?([A-Za-z0-9_.`]+)", re.IGNORECASE)

def api(method, path, body=None):
    need("DBX_PROFILE", PROFILE)
    cmd = ["databricks", "api", method, path, "--profile", PROFILE]
    if body is not None: cmd += ["--json", json.dumps(body)]
    r = subprocess.run(cmd, capture_output=True, text=True, check=False)
    if r.returncode != 0: raise RuntimeError(r.stderr.strip() or r.stdout.strip())
    return json.loads(r.stdout)

def split(sql):
    out, cur, in_yaml = [], [], False
    for line in sql.splitlines():
        cur.append(line)
        if line.count("$$") % 2 == 1: in_yaml = not in_yaml
        code = line.split("--")[0].rstrip() if not in_yaml else line.rstrip()
        if code.endswith(";") and not in_yaml:
            out.append("\n".join(cur)); cur = []
    if any(l.strip() and not l.strip().startswith("--") for l in cur): out.append("\n".join(cur))
    return out

def first_code_line(st):
    for l in st.splitlines():
        if l.strip() and not l.strip().startswith("--"): return l.strip()[:90]
    return ""

def rewrite(st, schema="analytics", subs=()):
    """The statement as it should be sent: schema redirected, substitutions applied."""
    if schema != "analytics":
        st = SCHEMA_REF.sub(f"olist.{schema}", st)
        st = SCHEMA_LIT.sub(lambda m: m.group(1) + f"'{schema}'", st)
    for old, new in subs: st = st.replace(old, new)
    return st

def code_only(st):
    """The statement without its comment lines, so the verb can be read off the front."""
    return "\n".join(s for l in st.splitlines() if (s := l.split("--")[0]).strip())

def refuse(st, schema):
    """Why this statement must not be sent, or None if it is safe. Reads are safe."""
    m = WRITE.match(code_only(st))
    if not m: return None
    target = m.group(1).replace("`", "")
    parts = target.split(".")
    if len(parts) < 2: return None                      # unqualified or the catalog itself
    if parts[0].lower() != "olist": return f"writes outside the olist catalog, to {target}"
    if parts[1].lower() != schema.lower():
        return f"writes to olist.{parts[1]}, and only olist.{schema} may be written"
    return None

def run(st):
    need("DBX_WAREHOUSE", WH)
    r = api("post", "/api/2.0/sql/statements", {"warehouse_id": WH, "statement": st.rstrip().rstrip(";"), "wait_timeout": "50s"})
    while r["status"]["state"] in ("PENDING", "RUNNING"):
        time.sleep(3); r = api("get", f"/api/2.0/sql/statements/{r['statement_id']}")
    return r

def show(r, limit=60):
    cols = [c["name"] for c in r.get("manifest", {}).get("schema", {}).get("columns", [])]
    rows = r.get("result", {}).get("data_array", []) or []
    if not cols: return
    w = [min(60, max(len(str(c)), *(len(str(x[i])) for x in rows[:limit]))) if rows else len(c) for i, c in enumerate(cols)]
    print("   " + " | ".join(str(c)[:60].ljust(w[i]) for i, c in enumerate(cols)))
    for x in rows[:limit]: print("   " + " | ".join(str(v)[:60].ljust(w[i]) for i, v in enumerate(x)))
    if len(rows) > limit: print(f"   ... {len(rows)} rows")

def parse_args(argv):
    """(schema, substitutions, paths, dry run, guard on).

    The guard is on whenever --schema was given, even when it names analytics
    itself: the publish step of the staging gate writes to analytics on purpose,
    and still must not be able to write to raw or to the staging schema.
    """
    schema, subs, paths, dry, guard = "analytics", [], [], False, False
    i = 0
    while i < len(argv):
        a = argv[i]
        if a == "--schema": i += 1; schema = argv[i]; guard = True
        elif a == "--sub":
            i += 1; old, _, new = argv[i].partition("=")
            if not old or not new: sys.exit(f"--sub wants OLD=NEW, got {argv[i]!r}")
            subs.append((old, new))
        elif a == "--dry-run": dry = True
        elif a.startswith("--"): sys.exit(f"unknown flag {a}")
        else: paths.append(a)
        i += 1
    # A file written for a dev schema must never be sent to the live one by a
    # forgotten flag, so the name itself is the last catch.
    if not guard:
        for p in paths:
            if "dev" in p.rsplit("/", 1)[-1]:
                sys.exit(f"{p} is a dev-only file: pass --schema to say where it should go")
    return schema, subs, paths, dry, guard

if __name__ == "__main__":
    schema, subs, paths, dry, guard = parse_args(sys.argv[1:])
    if guard:
        print(f"-- target: olist.{schema}; a write to anywhere else is refused")
    for old, new in subs: print(f"-- substitution: {old} -> {new}")
    ok = True
    for path in paths:
        print(f"=== {path.split('/')[-1]}")
        with open(path) as fh: sql = fh.read()
        for i, st in enumerate(split(sql), 1):
            st = rewrite(st, schema, subs)
            if guard and (why := refuse(st, schema)):
                print(f"[{i}] REFUSED: {first_code_line(st)}"); print("   ", why); ok = False; break
            if dry:
                print(f"[{i}] DRY RUN: {first_code_line(st)}"); continue
            r = run(st); state = r["status"]["state"]
            print(f"[{i}] {state}: {first_code_line(st)}")
            if state != "SUCCEEDED":
                print("   ERROR:", r["status"].get("error", {}).get("message", "")[:1500]); ok = False; break
            if re.match(r"\s*(SELECT|SHOW|DESCRIBE|WITH)", first_code_line(st), re.IGNORECASE): show(r)
        if not ok: break
    sys.exit(0 if ok else 1)
