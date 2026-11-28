# Review and execution runbook

## 1. Schema package status

The original design was approved as the logical baseline. This package extracts its 68 table definitions and reorders them by foreign-key dependency so referenced tables are created before dependent tables. The original `queue_entries` / `encounters` ordering defect is therefore corrected in the executable migration.

This is an initial demo migration, not a claim that every design-review concern is fully solved. The following items remain explicit application/database hardening tasks and must be addressed before any real-world use:

1. **Cross-scope enforcement:** Several child tables reference parent rows by a single ID rather than carrying `organisation_id` / `facility_id` into a composite FK. Service-layer scope checks are mandatory for these paths. A later hardening migration should add composite keys where the child row has sufficient scope columns.
2. **Appointment cardinality:** The current model permits more than one encounter to reference an appointment. The application must enforce the chosen rule. For the demo, enforce at most one encounter per appointment unless a documented workflow requires otherwise.
3. **Catalogue snapshots:** Preserve the applied description, unit and price on order/invoice line items. The schema contains description/amount fields in some domains; confirm all relevant snapshots in service logic and test historical display.
4. **Inventory balance:** `stock_movements` is the ledger of record. Any cached batch balance is a projection and must be updated in the same transaction with row locking. Never independently edit a balance.
5. **Payment reversal:** Use `financial_adjustments` and reversal entries; do not delete payments or allocations. Enforce allocation totals and balance limits in transactional service logic.
6. **Patient merge:** Preserve the source patient and merge-history record. Repoint dependent references only in a controlled transaction and keep the original identifiers/audit trail.
7. **Session scope:** Validate `active_facility_id` against the user's current facility assignment on every facility-scoped request. Revoke sessions after access changes.
8. **Nullable department IDs:** Validate department/facility/organisation consistency in service logic whenever department is optional.
9. **Status transitions:** Application services must validate allowed state transitions; a status column alone is not workflow enforcement.
10. **Catalogue history:** `catalogue_change_history` uses a generic record reference and cannot provide a conventional FK to every catalogue table. Validate target type and ID in application logic.
11. **Privacy retention:** Define retention, archival and access-review rules before any real-data use. Demo is synthetic-only.
12. **User bootstrap:** Create the first administrator through a one-time bootstrap procedure that hashes a password using the application's chosen password-hashing library. Never insert plaintext or a made-up hash.

## 2. Decisions fixed for this demo migration

- One encounter per appointment is the default demo rule.
- Referral and transfer remain separate workflows.
- Patient number is network-wide.
- Facility and department assignments are distinct from role assignments.
- Cross-facility clinical history is shared only through authorised service-layer access.
- The seed script creates one demo organisation, one hospital, one clinic, one medical centre and starter departments.
- No user accounts, patient records, clinical records, payments or stock are seeded by this migration.

## 3. Execution order

1. Verify `carebridge-mysql` is healthy.
2. Confirm port 3307 maps to the container's 3306.
3. Backup existing target database if non-empty.
4. Run `001_initial_schema.sql`.
5. Run `002_synthetic_network_seed.sql`.
6. Verify table count and seed rows.
7. Capture migration output and database inventory for project evidence.

## 4. Suggested PowerShell commands

From `C:\Users\Administrator\Desktop\G.CHARIS\Projects\CareBridge`:

```powershell
docker ps --filter "name=carebridge-mysql"
docker inspect --format='{{.State.Health.Status}}' carebridge-mysql
```

Backup (writes a local SQL dump; use a secure destination and protect it):

```powershell
New-Item -ItemType Directory -Force .\database\backups | Out-Null
cmd /c "docker exec carebridge-mysql sh -c 'exec mysqldump -uroot -p carebridge_legacy' > database\backups\carebridge_legacy_pre_migration.sql"
```

Run migration (interactive password prompt):

```powershell
cmd /c "docker exec -i carebridge-mysql mysql -uroot -p < database\migrations\001_initial_schema.sql"
```

Run seed:

```powershell
cmd /c "docker exec -i carebridge-mysql mysql -uroot -p < database\seeds\002_synthetic_network_seed.sql"
```

Post-migration checks:

```powershell
docker exec -it carebridge-mysql mysql -uroot -p -e "USE carebridge_legacy; SELECT COUNT(*) AS table_count FROM information_schema.tables WHERE table_schema='carebridge_legacy' AND table_type='BASE TABLE';"
docker exec -it carebridge-mysql mysql -uroot -p -e "USE carebridge_legacy; SELECT organisation_code,name FROM organisations; SELECT facility_code,name,facility_type FROM facilities ORDER BY facility_code;"
```

Expected table count: **69** including `schema_migrations` (68 domain tables + migration ledger).

## 5. Rollback policy

The initial migration is additive and does not drop existing data. However, a full rollback of a partially applied schema is not automated because `DROP TABLE` rollback can destroy data and the migration may have been partially applied.

For a clean demo reset only:
1. Stop the application.
2. Take a backup if any data must be retained.
3. Explicitly confirm the target database.
4. Drop and recreate `carebridge_legacy` only after user approval.
5. Re-run migration and seed scripts.

Do not use `docker compose down -v` as a rollback method; it removes persistent volumes.

## 6. Known caveat: schema migration ledger

The migration ledger insert is at the end of the script. If the script fails part-way, inspect `information_schema` and resolve partial objects before retrying. Do not assume a failed script left the database untouched.
