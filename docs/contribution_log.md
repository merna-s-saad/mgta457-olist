# Contribution log

Who built and who reviewed each part of the project. Dates come from the git history of `merna-s-saad/mgta457-olist` (which includes every commit from `rsm-aaljarallah/mgta457-olist`) and from `docs/ai_usage.md`. Team: AJ (Abdullah Aljarallah), Ruby, Merna Saad. In git, AJ commits as `rsm-aaljarallah` and Merna as `rsm-msaad` or Merna Saad.

## By area

| Area | Built by | Reviewed by | Dates | Evidence |
| --- | --- | --- | --- | --- |
| Choosing the business question | Team | Team | Nov 19 | `docs/design_doc.md`, `docs/ai_usage.md` |
| Sources, hashes, Bronze load and profiling (`sql/00` to `02`) | AJ | Merna | Nov 17 to 24 | `docs/sources.md`, commit `a823519` |
| Design document, sketches and user flow | AJ | Ruby | Nov 19 to 24 | `deliverables/olist_design_document.docx`, commit `4ffc56f` |
| Silver, quarantine, Gold star schema, metric view (`sql/03` to `05`) | AJ | Merna | Nov 24 | commit `a823519` |
| Pipeline checks and robustness view (`sql/06`, `08`) | AJ | Merna | Nov 24 to 26 | commits `bd6d294`, `8e72561` |
| Three dashboards and deploy tools | AJ | Ruby | Nov 24 to 26 | `dashboards/`, commits `a823519`, `8e72561` |
| Dashboard design review: chart choices against ONS and Few, layout and labels | Ruby | AJ | Nov 24 to 26 | `docs/references/`, dashboard design pass in commit `8e72561` |
| Business insight and recommendations: the three actions, one per reader | Ruby | AJ, Merna | Nov 24 to 26 | `docs/presentation_outline.md` slide 12, `docs/project_overview.md` |
| Declared keys, weekly job, alert | AJ | Merna | Nov 26 | `jobs/`, commits `8e72561`, `1377965` |
| Genie space Ask Olist (AI bonus) | AJ | Ruby | Nov 26 | `genie/`, commit `1377965` |
| Final documentation, deck, submission tool | AJ | Ruby, Merna | Nov 24 to 26 | `deliverables/`, commits `4ffc56f`, `87f67ad`, `3dce9a2` |
| Course coverage check against the rubric and class slides | Merna | AJ | Nov 28 | gap list that led to the MERGE, staging gate, demo backup and this log |
| MERGE upserts on all 20 Silver and Gold tables, with the four recalculated Gold tables rebuilt | Merna | AJ | Nov 29 | commits `8099a6a`, `6b00c91` |
| Schema drift guard, duplicate key check, NULL route key fix | Merna | AJ | Nov 29 | commit `6b00c91`, `sql/06_checks.sql` |
| Rerun test and isolated dev test harness | Merna | AJ | Nov 29 | `sql/10_rerun_test.sql` to `12`, `tools/run_dev_test.sh`, commit `7b6124d` |
| Full rebuild in a second workspace, compared table by table with the team build (all 21 match) | Merna | AJ | Nov 29 | `docs/free_edition_rebuild_plan.md`, `tools/compare_workspaces.py`, commits `66d6c06`, `008bd7e`, `f80de2e` |
| Staging gate: build and check in staging, publish only if all 26 checks pass, scheduled job runs through it | Merna | AJ | Nov 29 | `sql/13_publish.sql`, `tools/publish_gate.sh`, commits `0709d4a`, `93b8b41`, `bb7a8b5`, `e00b16b` |
| Repo navigation map | Merna | Ruby | Nov 29 | `CODEMAP.md`, commit `0f2ccf4` |
| Dashboard 1 polish: Customer Insights, Item Performance with hidden filter, Trend Line | Merna | Ruby | Nov 28 to 29 | Dashboard "What broken promises cost" in Databricks |
| Project story page and visual story | Merna | Ruby | Nov 28 to 29 | https://merna.org/projects/olist/ |
| Walkthrough plan, rehearsal and Q&A prep | Merna, Ruby | AJ | Nov 29 to Dec 2 | `docs/walkthrough_plan.md` |
| This contribution log | Merna | AJ, Ruby | Nov 29 | `docs/contribution_log.md` |

## Git history

| Date | Commit | Author | What it did |
| --- | --- | --- | --- |
| Nov 24 | `a823519` | AJ | Data pipeline and dashboards |
| Nov 24 | `4ffc56f` | AJ | Documentation, presentation, corrected design document |
| Nov 24 | `bd6d294` | AJ | Audit fixes; design references |
| Nov 26 | `8e72561` | AJ | Declared keys, gated rebuild job, dashboard design pass |
| Nov 26 | `1377965` | AJ | Review text flags, Genie space, weekly schedule, alert |
| Nov 26 | `87f67ad` | AJ | Fact check fixes, star schema screenshot, alert edge case |
| Nov 26 | `3dce9a2` | AJ | Submission bundle tool and checklist |
| Nov 29 | `8099a6a` | Merna | Load Silver and Gold incrementally with MERGE upserts |
| Nov 29 | `7b6124d` | Merna | Run the upserts in an isolated schema, never touching analytics |
| Nov 29 | `0f2ccf4` | Merna | Add `CODEMAP.md`, the repo navigation map |
| Nov 29 | `6b00c91` | Merna | Rebuild the four recalculated Gold tables, guard schema drift |
| Nov 29 | `66d6c06` | Merna | Plan the second workspace rebuild, make the workspace selectable |
| Nov 29 | `106fb12` | Merna | Walkthrough plan and contribution log |
| Nov 29 | `008bd7e` | Merna | Deploy a dashboard copy to a second workspace and compare the two |
| Nov 29 | `f80de2e` | Merna | Record the rebuild, the baseline comparison and the upsert results |
| Nov 29 | `0709d4a` | Merna | Gate the publish on all 26 checks passing in a staging schema |
| Nov 29 | `93b8b41` | Merna | Log the staging gate and its three test runs |
| Nov 29 | `bb7a8b5` | Merna | Run the scheduled job through the staging gate |
| Nov 29 | `e00b16b` | Merna | No default workspace, so a fresh clone cannot build into another |

Ruby's work (dashboard design review, business insight, rehearsal) happened in Databricks, in our documents and in team meetings rather than in git.

Each of us also submits a peer evaluation in finals week.
