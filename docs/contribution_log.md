# Contribution log

Who built and who reviewed each part of the project. Dates come from git history on `rsm-aaljarallah/mgta457-olist` and `merna-s-saad/mgta457-olist`, and from `docs/ai_usage.md`. Team: AJ (Abdullah Aljarallah), Ruby, Merna Saad.

**Draft.** Lines marked *to confirm* need the team to fill in or check before we submit. Work that happened outside git (meetings, reviews, Databricks UI edits) is listed from what we know so far.

## By area

| Area | Built by | Reviewed by | Dates | Evidence |
| --- | --- | --- | --- | --- |
| Choosing the business question | Team | Team | Nov 19 | `docs/design_doc.md`, `docs/ai_usage.md` (Nov 19 row) |
| Sources, hashes, Bronze load and profiling (`sql/00` to `02`) | AJ | *to confirm* | Nov 17 to 24 | `docs/sources.md`, commit `a823519` |
| Design document and sketches | AJ | *to confirm* | Nov 19 to 24 | `deliverables/olist_design_document.docx`, commit `4ffc56f` |
| Silver, quarantine, Gold star schema, metric view (`sql/03` to `05`) | AJ | *to confirm* | Nov 24 | commit `a823519` |
| 24 pipeline checks and robustness view (`sql/06`, `08`) | AJ | *to confirm* | Nov 24 to 26 | commits `bd6d294`, `8e72561` |
| Three dashboards and deploy tools | AJ | Merna (Dashboard 1) | Nov 24 to 26 | `dashboards/`, commits `a823519`, `8e72561` |
| Declared keys, weekly gated job, alert | AJ | *to confirm* | Nov 26 | `jobs/`, commits `8e72561`, `1377965` |
| Genie space Ask Olist (AI bonus) | AJ | *to confirm* | Nov 26 | `genie/`, commit `1377965` |
| Final documentation, deck, submission tool | AJ | *to confirm* | Nov 24 to 26 | `deliverables/`, commits `4ffc56f`, `87f67ad`, `3dce9a2` |
| Course coverage check against rubric and class slides | Merna | *to confirm* | Nov 28 | project notes, gap list (MERGE, staging, live demo, backup, log) |
| Dashboard 1 polish: Customer Insights, Item Performance with hidden filter, Trend Line | Merna | *to confirm* | Nov 28 to 29 | Dashboard "What broken promises cost (Merna edit)" in Databricks |
| MERGE upserts on Silver and Gold (aggregates kept as full rebuild) | Merna | *to confirm* | Nov 29 | branch `merge-upserts` on Merna's fork, not pushed yet |
| Schema evolution guard (check 26), NULL route key fix, dev test harness, `CODEMAP.md` | Merna | *to confirm* | Nov 29 | branch `merge-upserts`, not pushed yet |
| Second workspace rebuild to verify the pipeline end to end | Merna | *to confirm* | Nov 29 | Merna's own Databricks workspace |
| Project story page and 13 slide visual story | Merna | *to confirm* | Nov 28 to 29 | https://merna.org/projects/olist/ |
| Walkthrough plan and this log | Merna | *to confirm* | Nov 29 | `docs/walkthrough_plan.md`, `docs/contribution_log.md` |
| Ruby's parts | Ruby | *to confirm* | *to confirm* | *to confirm* (for example: walkthrough sections, reviews, testing) |

## Git history

All commits on `main` so far are by AJ. Merna's work is on a local branch and will show up here once pushed.

| Date | Commit | Author | What it did |
| --- | --- | --- | --- |
| Nov 24 | `a823519` | AJ | Data pipeline and dashboards |
| Nov 24 | `4ffc56f` | AJ | Documentation, presentation, corrected design document |
| Nov 24 | `bd6d294` | AJ | Audit fixes; design references |
| Nov 26 | `8e72561` | AJ | Declared keys, gated rebuild job, dashboard design pass |
| Nov 26 | `1377965` | AJ | Review text flags, Genie space, weekly schedule, alert |
| Nov 26 | `87f67ad` | AJ | Fact check fixes, star schema screenshot, alert edge case |
| Nov 26 | `3dce9a2` | AJ | Submission bundle tool and checklist |
| Nov 29 | *to add* | Merna | MERGE upserts and follow ups (branch `merge-upserts`) |

## Still to do before Dec 3

* Each of us fills in our *to confirm* lines and the "Who reviewed it" column in `docs/ai_usage.md`
* Ruby fills in the Ruby row
* Each of us submits a peer evaluation (it sets our score multiplier)
