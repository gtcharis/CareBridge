# CareBridge HIS — MySQL migration package

## Package contents
- `001_initial_schema.sql` — ordered initial schema migration (68 InnoDB tables).
- `002_synthetic_network_seed.sql` — repeatable synthetic organisation/facility/department seed.
- `REVIEW_AND_RUNBOOK.md` — review findings, execution and rollback guidance.
- `CareBridge_Database_Design_Specification_v1.0.md` — approved design baseline supplied for this package.

## Target
- MySQL 8.0, InnoDB, database `carebridge_legacy`.
- Intended for the existing local Docker MySQL instance, exposed on `127.0.0.1:3307`.
- The package does not alter Docker volumes, containers, or native Windows MySQL.

## Important
This is an initial implementation package for a synthetic demo, not a production clinical database. Do not load real patient data. The SQL creates schema objects and a minimal synthetic network; it does not create a login account or set a password.

## Before execution
1. Confirm the Docker MySQL container is healthy.
2. Take a logical backup of `carebridge_legacy` if it already contains anything important.
3. Confirm the target database is the Docker instance on port 3307, not native MySQL on 3306.
4. Review `REVIEW_AND_RUNBOOK.md`.
5. Execute the schema migration, then the seed script.
6. Run the post-migration checks in the runbook.

## PowerShell execution
From the CareBridge project directory:

```powershell
docker exec -i carebridge-mysql mysql -uroot -p carebridge_legacy < .\database\migrations\001_initial_schema.sql
```

For PowerShell, shell redirection with `<` is not supported in all versions. Use:

```powershell
Get-Content .\database\migrations\001_initial_schema.sql -Raw |
  docker exec -i carebridge-mysql mysql -uroot -p
```

The interactive password prompt may not work reliably when piping. Recommended robust approach:

```powershell
cmd /c "docker exec -i carebridge-mysql mysql -uroot -p carebridge_legacy < database\migrations\001_initial_schema.sql"
```

This prompts for the MySQL root password. Do not put passwords directly in command history.

## Existing database caution
The migration uses `CREATE TABLE` statements without `IF NOT EXISTS` for the application tables. It is intended for a clean `carebridge_legacy` schema. If tables already exist, stop and inspect them; do not drop or overwrite them automatically.
