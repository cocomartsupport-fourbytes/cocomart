# Backup and recovery guide

## Method and evidence

Run from the CocoMart PowerShell workspace:

```powershell
powershell.exe -NoProfile -ExecutionPolicy Bypass -File .\scripts\backup_hbase.ps1 -CloneCheck
```

The script snapshots seven `app_` HBase tables with a UTC timestamp, verifies each appears in `list_snapshots`, and optionally clones `app_notifications` into `pit_restore_test_<timestamp>`. It writes a manifest under ignored `scripts/.runtime/backups/`. On 5 December 2026 the script created seven `pit_app_*_20261205071551` snapshots and verified clone `pit_restore_test_20261205071551`. It did **not** overwrite any live table. The clone table is intentionally retained for review.

An additional synthetic recovery test ran `scripts/test_hbase_recovery.ps1`: it wrote `marker_20261205072812` to `pit_recovery_source_20261205072812`, snapshotted and cloned the table, then read the same marker from `pit_recovery_clone_20261205072812`. Both isolated test tables remain for inspection.

These native snapshots remain on the **same HBase storage**. They protect against some logical changes but are not a complete machine-failure backup. An administrator should export each snapshot to encrypted external or off-host storage with HBase `ExportSnapshot`, then verify the exported data and protect access. [Apache HBase snapshot documentation](https://hbase.apache.org/docs/operational-management/backup-and-snapshots/) explains `ExportSnapshot`, cloning and live restore requirements. Do not place exports, manifests with sensitive information, `.env`, or HBase files in public Git.

## Schedule, retention and responsibility

The project administrator should run and inspect the script daily during active testing, copy verified exports off-host, and retain daily sets for seven days plus weekly sets for four weeks, subject to team approval and available space. **No automated schedule or off-host export is configured yet.** A failed run needs immediate investigation. The ignored manifest is local evidence, not an independently protected backup log. Restrict the HBase shell, WSL account and destination directories to the administrator. Back up any future uploaded files separately; the current code does not store uploaded documents.

## Recovery procedure

1. Choose a verified timestamp and confirm every expected snapshot with `list_snapshots` and its manifest. Confirm the source HBase instance and table names.
2. For a safe test, `clone_snapshot 'pit_app_notifications_<timestamp>', 'pit_restore_test_<timestamp>'`. Inspect schema and representative rows in the clone. The 5 December app-table test confirmed the clone exists; a separate synthetic table clone verified an actual row value.
3. For lost data, first clone the relevant snapshot to a new isolated table and compare values. Decide how to merge missing rows through a reviewed migration.
4. A live `restore_snapshot` requires disabling the original table and replaces its state. It needs a separate maintenance plan and explicit approval. This project has **not** performed that operation.
5. After approved recovery, verify user counts, account statuses, listing/report references and API health before reopening access.

The current tested result is an isolated clone and synthetic row read, not tested off-host disaster recovery. Do not delete snapshot files directly; use HBase snapshot commands after retention approval.
