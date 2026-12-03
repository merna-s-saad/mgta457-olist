# Contribution log

MGTA 457, Olist delivery promise. One row per component: who built it and who reviewed it. AI help is logged separately in `docs/ai_usage.md`. The names below follow the split the team agreed on; each of us checks our own rows before the final export, and each of us submits a peer evaluation separately. Team: AJ (Abdullah Aljarallah), Ruby, Merna Saad. In git, AJ commits as `rsm-aaljarallah` and Merna as `rsm-msaad` or `merna-s-saad`; Merna's commits came in from her fork `merna-s-saad/mgta457-olist` with their history kept. Ruby's work happened in Databricks, in our documents and in team meetings rather than in git.

| Area | Component | Where | Built by | Reviewed by |
| --- | --- | --- | --- | --- |
| Pipeline | Bronze load, 13 files as received | sql 00, 01 | AJ | Merna |
| Pipeline | Silver: 31 rules, quarantine, MERGE | sql 03 | AJ | Merna |
| Pipeline | Gold star schema, keys, MERGE | sql 04 | AJ | Merna |
| Pipeline | Metric view | sql 05 | AJ | Merna |
| Pipeline | Dashboard views | sql 07 | AJ | Ruby |
| Pipeline | Weekly job, failure email, alert | jobs/, sql 09 | AJ | Merna |
| Pipeline | MERGE replay: updates, late records | sql 10 | AJ | ______________ |
| Pipeline | Full rebuild in a second workspace, compared table by table (all 21 match); upsert and staging gate prototype (kept in Merna's fork, not in the team pipeline) | Merna's fork | Merna | AJ |
| Data quality | Bronze profile | sql 02 | AJ | Merna |
| Data quality | Data quality log: grain, rules | docs/ | AJ | Merna |
| Data quality | 26 checks, gate, design numbers | sql 06 | AJ (checks 1 to 25), Merna (check 26, schema drift) | Merna (1 to 25), AJ (26) |
| Data quality | Robustness checks, hand-read reviews | sql 08 | AJ | Merna |
| Data quality | Data and metric dictionaries | docs/ | AJ | Ruby, Merna |
| Data quality | Course coverage check against the rubric and class slides | course notes | Merna | AJ |
| Dashboard | Design document, sketches, user flow | docs/ | AJ | Ruby |
| Dashboard | Design review: chart choices against ONS and Few, layout, labels | docs/references/ | Ruby | AJ |
| Dashboard | Dashboard 1: what broken promises cost | dashboards/ | AJ; Merna (chart titles and colours) | Ruby |
| Dashboard | Dashboard 2: routes, items, trust page | dashboards/ | AJ | Ruby |
| Dashboard | Dashboard 3: where local sellers help | dashboards/ | AJ | Ruby |
| Dashboard | Filters, parameter, tooltips | dashboards/ | AJ | ______________ |
| Dashboard | Demo-day fallback snapshot | tools/ | AJ | ______________ |
| Dashboard | Tableau Public version and build guide | tableau_data/ | Merna | ______________ |
| AI | Ask Olist Genie space, benchmarks | genie/ | AJ | Ruby |
| AI | Review topics read by ai_classify | sql 11 | AJ | ______________ |
| Talk | Business insight and recommendations, one per reader | docs/ | Ruby | AJ, Merna |
| Talk | Walkthrough plan, rehearsal, Q&A prep | docs/walkthrough_plan.md | Merna, Ruby | AJ |
| Talk | Presentation and live demo | deliverables/ | AJ, Ruby, Merna | Team |
| Docs | Final documentation, lineage | docs/ | AJ | Ruby, Merna |
| Docs | Repo navigation map | CODEMAP.md | Merna | Ruby |
| Docs | Project story page (merna.org/projects/olist) | outside the repo | Merna | Ruby |
| Docs | This contribution log | docs/ | Merna | AJ, Ruby |
