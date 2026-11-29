"""Compare the row and key counts of every Silver and Gold table between two workspaces.

    python3 tools/compare_workspaces.py --a chord:667de8a20d9687ca --b mine:2f1599e0de4b6e1c

Each side is <profile>:<warehouse id>. The counts come from query 1 of
sql/10_rerun_test.sql, so both sides are measured by the same SQL and there is
one definition of "the count", not two.

Both sides are read with SELECT only. Nothing here writes, so it is safe to point
it at a workspace where we have read-only rights.

AI use: drafted with Claude (Anthropic), 2026-11-29, to compare the rebuild in
our own workspace with the team's live build (see docs/ai_usage.md).
Reviewed and understood by: TODO name
"""
import os
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import run_dbx

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))


def side(arg):
    profile, _, wh = arg.partition(":")
    if not profile or not wh:
        sys.exit(f"expected <profile>:<warehouse id>, got {arg!r}")
    return profile, wh


def counts(profile, wh, sql):
    """{table_name: (rows, keys)} read from one workspace."""
    run_dbx.PROFILE, run_dbx.WH = profile, wh
    r = run_dbx.run(sql)
    if r["status"]["state"] != "SUCCEEDED":
        sys.exit(f"{profile}: {r['status'].get('error', {}).get('message', '')[:400]}")
    out = {}
    for row in r.get("result", {}).get("data_array", []) or []:
        _layer, name, rows, keys = row[0], row[1], row[2], row[3]
        out[name] = (rows, keys)
    return out


args = sys.argv[1:]
a_arg = b_arg = None
for flag in ("--a", "--b"):
    if flag in args:
        i = args.index(flag)
        if flag == "--a": a_arg = args[i + 1]
        else: b_arg = args[i + 1]
if not a_arg or not b_arg:
    sys.exit(__doc__)

a_profile, a_wh = side(a_arg)
b_profile, b_wh = side(b_arg)

with open(os.path.join(ROOT, "sql", "10_rerun_test.sql")) as fh:
    query = run_dbx.split(fh.read())[0]

print(f"A = {a_profile} ({a_wh})")
print(f"B = {b_profile} ({b_wh})\n")
a = counts(a_profile, a_wh, query)
b = counts(b_profile, b_wh, query)

names = sorted(set(a) | set(b))
width = max(len(n) for n in names)
same = diff = 0
print(f"{'table':{width}}  {'A rows':>10} {'B rows':>10}   {'A keys':>10} {'B keys':>10}  verdict")
for n in names:
    ar, ak = a.get(n, ("-", "-"))
    br, bk = b.get(n, ("-", "-"))
    match = (str(ar), str(ak)) == (str(br), str(bk))
    same += match
    diff += not match
    print(f"{n:{width}}  {ar!s:>10} {br!s:>10}   {ak!s:>10} {bk!s:>10}  "
          f"{'match' if match else 'DIFFERS'}")
print(f"\n{same} tables match, {diff} differ")
sys.exit(1 if diff else 0)
