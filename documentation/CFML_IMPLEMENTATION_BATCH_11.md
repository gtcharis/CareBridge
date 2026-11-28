# CareBridge HIS — CFML Implementation Batch 11: Reporting & Audit

## Scope
Adds read-only operational reporting and governance views on the existing MySQL schema. No SQL migration is required.

## Files
- `legacy/wwwroot/components/ReportingAuditService.cfc` — organisation/facility-scoped report queries and audit/access history retrieval.
- `legacy/wwwroot/reports.cfm` — operational summary, date filtering and network facility comparison.
- `legacy/wwwroot/audit.cfm` — system audit events and patient-record access history.
- `legacy/wwwroot/components/NavigationService.cfc` — permission-gated Reports and Audit navigation entries.

## Permissions
Uses existing permissions only: `REPORTS.FACILITY.VIEW`, `REPORTS.NETWORK.VIEW`, `AUDIT.LOGS.VIEW`, `AUDIT.ACCESS.VIEW`. No new permissions are seeded. Network report comparison is available only to a network administrator with `REPORTS.NETWORK.VIEW` in the network workspace. Facility-level reports require a selected facility and membership. Audit and patient-access registers use the relevant existing permission and active facility scope.

## Reports
- Patient registrations created in the selected period.
- Appointments, encounters and open encounters.
- Invoice count and total invoice value (all statuses).
- Recorded payment count and collected amount (status `RECORDED`).
- Referral and patient transfer counts.
- Network facility comparison for appointments, encounters, invoices and recorded collections.

## Audit
- Read-only system audit log with date, action and entity filters.
- Read-only patient access log with date and access type filters.
- Newest 500 rows per register.

## Important interpretation notes
- New-patient count means registrations created during the period, not distinct patients seen.
- Invoiced total is not a recognised-revenue figure and includes all invoice statuses.
- Recorded collections are not reconciled cash/bank balances.
- Patient access history contains only events explicitly written by application workflows to `patient_access_logs`; it is not proof that every page read is logged.
- Audit logs are not immutable/tamper-proof against a database administrator. Production requires restricted DB grants, central protected log storage, retention policy and monitoring.
- Reports are synthetic operational demo indicators, not statutory, financial-accounting or clinically validated reports.

## Installation
Overlay `legacy/wwwroot/` onto the project. Copy this document into `documentation/`. Restart ColdFusion. No migration script.

## Verification checklist
1. Network Administrator in Network workspace sees network facility comparison if permission is present.
2. Facility user sees only their active facility metrics.
3. Auditor can read permitted audit/access registers and cannot modify records.
4. A user without the relevant permission is denied by the service, even if the URL is entered directly.
5. Date filters, action filters and entity filters behave correctly.
6. Verify report totals against direct SQL aggregates for the same period.
7. Confirm audit and access rows do not cross facility boundaries.
8. Confirm empty date ranges return zero metrics without errors.

## Validation status
Package archive integrity is checked. CFML runtime behaviour and SQL aggregates must be verified in the user's local ColdFusion/MySQL environment.
