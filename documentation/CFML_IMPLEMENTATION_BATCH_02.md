# CareBridge HIS — CFML Implementation Batch 02

## Scope

This batch delivers the first functional administration module on the Batch 01 authenticated dashboard baseline.

### Added
- `legacy/wwwroot/components/FacilityService.cfc`
- `legacy/wwwroot/components/DepartmentService.cfc`
- `legacy/wwwroot/facilities.cfm`
- `legacy/wwwroot/facility.cfm`
- `legacy/wwwroot/departments.cfm`
- `legacy/wwwroot/service-units.cfm`

### Replaced
- `legacy/wwwroot/components/NavigationService.cfc`

## Functionality

### Facilities
- Organisation-scoped facility directory.
- Register facilities with unique organisation-level facility codes.
- Edit facility details.
- Activate, deactivate or suspend a facility.
- Restrict network facility creation and changes to users with the corresponding `NETWORK.FACILITIES.*` permissions.
- Record create, update and status changes in `audit_logs`.

Facility codes are immutable after creation in the UI. The database unique key remains the final duplicate-code guard.

### Departments
- List departments within a selected facility.
- Create and edit department codes and names.
- Activate/deactivate departments.
- Enforce organisation and facility scope.
- Record changes in `audit_logs`.

### Service units
- List service units within a department.
- Create and edit service-unit codes and names.
- Activate/deactivate service units.
- Enforce organisation, facility and department scope.
- Record changes in `audit_logs`.

## Permissions used

This patch uses the permission codes already present in migration 003/005:
- `NETWORK.FACILITIES.VIEW`
- `NETWORK.FACILITIES.CREATE`
- `NETWORK.FACILITIES.UPDATE`
- `FACILITIES.DEPARTMENTS.VIEW`
- `FACILITIES.DEPARTMENTS.CREATE`
- `FACILITIES.DEPARTMENTS.UPDATE`
- `FACILITIES.SERVICES.VIEW`
- `FACILITIES.SERVICES.MANAGE`

No new permissions or database migration are introduced.

## Installation

Copy the `legacy/wwwroot` contents in this patch over the existing `legacy/wwwroot` directory. Preserve all files not included in this patch.

From the project root in PowerShell:

```powershell
Copy-Item .\batch02\legacy\wwwroot\* .\legacy\wwwroot\ -Recurse -Force
```

If extracting the patch ZIP directly into the project root, its `legacy` folder overlays the existing `legacy` folder.

Restart ColdFusion only if component caching prevents the updated CFCs from being picked up:

```powershell
docker restart carebridge-coldfusion
```

## Verification

1. Sign in as the network administrator.
2. Open Facilities from the navigation.
3. Confirm the three seeded facilities appear.
4. Register a synthetic test facility with a new code.
5. Edit its name/contact details.
6. Change its status and confirm the status appears in the directory.
7. Open Departments for a facility.
8. Create a department, edit it, and deactivate/reactivate it.
9. Open Service units for that department.
10. Create, edit and deactivate/reactivate a service unit.
11. Inspect `audit_logs` and confirm each administrative change is recorded.
12. Try a facility or department ID outside the user's assignments using a facility-scoped account; the server-side checks must reject it.

Suggested audit verification:

```sql
SELECT id, facility_id, user_id, action, entity_type, entity_id, description, occurred_at
FROM audit_logs
ORDER BY id DESC
LIMIT 30;
```

## Important constraints

- This is a synthetic-data demonstration system, not a clinically validated or production-ready HIS.
- Facility status changes do not automatically cascade to departments or service units.
- Department/service-unit deletion is intentionally not provided; records are retained and status-managed.
- Cross-scope composite foreign keys and service-layer checks remain important; all mutations in this batch constrain organisation and parent facility/department IDs.
- The pages use the existing authenticated CFML session and persisted session validation pattern.
- The patch has been statically reviewed against the schema and permission migrations in `cb_his_v0.1.0.zip`, but it has **not** been executed inside the user's running ColdFusion container. Apply it and run the verification checklist before treating it as tested.
