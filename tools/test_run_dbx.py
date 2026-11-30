"""Check the schema rewriting and the write guard of run_dbx.py, offline.

    python3 tools/test_run_dbx.py

Nothing here touches the warehouse: it rewrites statements in memory and asks the
guard what it would refuse. The last check is the one that matters most. It reads
the real sql/03, 04, 06 and 10, rewrites every statement for olist.analytics_dev,
and asserts two things: that no reference to olist.analytics survived, and that
every statement that writes, writes into analytics_dev. That is the promise the
dev run rests on, tested without a Databricks profile.

The repository carries no test framework, so this is a plain script: it prints one
line per check and exits non-zero on the first failure.

AI use: drafted with Claude (Anthropic), 2026-11-29, with the --schema flag of
run_dbx.py (see docs/ai_usage.md).
Reviewed and understood by: AJ, Ruby, Merna
"""
import os
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import run_dbx

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
DEV = "analytics_dev"
passed = failed = 0


def check(name, got, want):
    global passed, failed
    if got == want:
        passed += 1; print(f"  ok   {name}")
    else:
        failed += 1; print(f"  FAIL {name}\n       got:  {got!r}\n       want: {want!r}")


# ---------------------------------------------------------------
# 1. Rewriting
# ---------------------------------------------------------------
print("rewriting")
check("table reference moves to the dev schema",
      run_dbx.rewrite("SELECT * FROM olist.analytics.fact_orders;", DEV),
      "SELECT * FROM olist.analytics_dev.fact_orders;")

check("Bronze is left alone, because the dev build reads it",
      run_dbx.rewrite("SELECT * FROM olist.raw.orders;", DEV),
      "SELECT * FROM olist.raw.orders;")

# The trap: these two literals pick the schema whose declared keys check 14 counts.
check("the table_schema literal moves too",
      run_dbx.rewrite("FROM olist.information_schema.table_constraints WHERE table_schema = 'analytics'", DEV),
      "FROM olist.information_schema.table_constraints WHERE table_schema = 'analytics_dev'")

check("information_schema itself is not renamed",
      "olist.information_schema" in run_dbx.rewrite(
          "SELECT * FROM olist.information_schema.columns;", DEV),
      True)

# \b after "analytics" does not match before "_", so a second pass is a no-op.
once = run_dbx.rewrite("SELECT * FROM olist.analytics.dim_state;", DEV)
check("rewriting twice changes nothing more", run_dbx.rewrite(once, DEV), once)

check("no flag means no rewriting",
      run_dbx.rewrite("SELECT * FROM olist.analytics.dim_state;"),
      "SELECT * FROM olist.analytics.dim_state;")

check("a substitution is applied",
      run_dbx.rewrite("FROM olist.raw.orders AS o", DEV,
                      [("olist.raw.orders", f"olist.{DEV}.raw_orders_plus_late")]),
      f"FROM olist.{DEV}.raw_orders_plus_late AS o")

# ---------------------------------------------------------------
# 2. The guard
# ---------------------------------------------------------------
print("the guard")
check("a merge into the live schema is refused",
      run_dbx.refuse("MERGE INTO olist.analytics.silver_orders AS t", DEV) is not None, True)

check("a merge into the dev schema is allowed",
      run_dbx.refuse(f"MERGE INTO olist.{DEV}.silver_orders AS t", DEV), None)

check("a rebuild of Bronze is refused",
      run_dbx.refuse("CREATE OR REPLACE TABLE olist.raw.orders", DEV) is not None, True)

check("reading Bronze is allowed",
      run_dbx.refuse("SELECT COUNT(*) FROM olist.raw.orders;", DEV), None)

check("a key dropped in the live schema is refused",
      run_dbx.refuse("ALTER TABLE olist.analytics.fact_orders DROP CONSTRAINT IF EXISTS fact_orders_pk;", DEV)
      is not None, True)

check("a key dropped in the dev schema is allowed",
      run_dbx.refuse(f"ALTER TABLE olist.{DEV}.fact_orders DROP CONSTRAINT IF EXISTS fact_orders_pk;", DEV), None)

check("CREATE TABLE IF NOT EXISTS in the dev schema is allowed",
      run_dbx.refuse(f"CREATE TABLE IF NOT EXISTS olist.{DEV}.silver_states", DEV), None)

check("creating the dev schema is allowed",
      run_dbx.refuse(f"CREATE SCHEMA IF NOT EXISTS olist.{DEV}", DEV), None)

check("creating the live schema is refused",
      run_dbx.refuse("CREATE SCHEMA IF NOT EXISTS olist.analytics", DEV) is not None, True)

check("a comment above the verb does not hide it",
      run_dbx.refuse("-- rebuild the table\n-- a second comment line\n"
                     "CREATE OR REPLACE TABLE olist.analytics.quarantine", DEV) is not None, True)

check("a write to another catalog is refused",
      run_dbx.refuse("INSERT INTO hive_metastore.default.t VALUES (1);", DEV) is not None, True)

check("DESCRIBE HISTORY is a read",
      run_dbx.refuse(f"DESCRIBE HISTORY olist.{DEV}.fact_orders LIMIT 5;", DEV), None)

# ---------------------------------------------------------------
# 3. Argument handling
# ---------------------------------------------------------------
print("arguments")
check("flags and paths are told apart",
      run_dbx.parse_args(["--schema", DEV, "sql/03_silver.sql", "--sub", "a=b", "sql/04_gold.sql"]),
      (DEV, [("a", "b")], ["sql/03_silver.sql", "sql/04_gold.sql"], False, True))

check("--dry-run is read",
      run_dbx.parse_args(["--dry-run", "sql/03_silver.sql"])[3], True)

check("the default is the live schema, no substitution and no guard",
      run_dbx.parse_args(["sql/03_silver.sql"]), ("analytics", [], ["sql/03_silver.sql"], False, False))

# The publish step of the staging gate writes to analytics on purpose, so the
# guard has to be on even there: it is --schema that arms it, not the name.
check("--schema analytics arms the guard too",
      run_dbx.parse_args(["--schema", "analytics", "sql/13_publish.sql"])[4], True)

check("publishing into analytics is allowed",
      run_dbx.refuse("CREATE OR REPLACE TABLE olist.analytics.fact_orders "
                     "DEEP CLONE olist.analytics_staging.fact_orders;", "analytics"), None)

check("the publish step may not write back to staging",
      run_dbx.refuse("CREATE OR REPLACE TABLE olist.analytics_staging.fact_orders "
                     "DEEP CLONE olist.analytics.fact_orders;", "analytics") is not None, True)

check("the publish step may not write to raw",
      run_dbx.refuse("CREATE OR REPLACE TABLE olist.raw.orders AS SELECT 1;", "analytics")
      is not None, True)

# ---------------------------------------------------------------
# 4. The real files, end to end
# ---------------------------------------------------------------
print("the real files rewritten for the dev schema")
SUB = [("olist.raw.orders", f"olist.{DEV}.raw_orders_plus_late")]
# The fixture builds the view the others read, so it is the one file run without
# the substitution: with it, the view would be defined in terms of itself. This
# list is the real command line of tools/run_dev_test.sh, file for file.
FILES = [("sql/03_silver.sql", SUB), ("sql/04_gold.sql", SUB),
         ("sql/05_metric_view.sql", SUB), ("sql/06_checks.sql", SUB),
         ("sql/10_rerun_test.sql", SUB), ("sql/11_dev_fixture.sql", [])]

for rel, sub in FILES:
    path = os.path.join(ROOT, rel)
    if not os.path.exists(path):
        failed += 1; print(f"  FAIL {rel} is missing"); continue
    with open(path) as fh:
        statements = run_dbx.split(fh.read())
    leaked, unguarded = [], []
    for st in statements:
        out = run_dbx.rewrite(st, DEV, sub)
        body = run_dbx.code_only(out)
        if "olist.analytics." in body or "'analytics'" in body:
            leaked.append(run_dbx.first_code_line(out))
        if (why := run_dbx.refuse(out, DEV)):
            unguarded.append(f"{run_dbx.first_code_line(out)} -- {why}")
    check(f"{rel}: no reference to the live schema survives", leaked, [])
    check(f"{rel}: every write lands in {DEV}", unguarded, [])

print(f"\n{passed} passed, {failed} failed")
sys.exit(1 if failed else 0)
