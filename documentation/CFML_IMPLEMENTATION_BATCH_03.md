# CareBridge HIS — CFML Implementation Batch 03

## User & Access Administration

**Baseline:** `cb_his_v0.2.0.zip` (committed Batch 02 codebase)  
**Batch:** 03  
**Database:** Existing MySQL 8 schema; no migration introduced.

## Scope delivered

- Organisation-scoped user directory for Network Administrators.
- Facility-scoped user directory for Facility Administrators.
- Create user accounts using the existing PBKDF2-HMAC-SHA256 `PasswordService`.
- Edit user profile details (first name, last name, email and telephone).
- Activate, suspend and reactivate accounts.
- Reset another user's password; reset revokes persisted sessions and clears lockout.
- Clear login lockout for active accounts.
- Assign and revoke facility memberships.
- Assign and revoke role assignments with network/facility scope.
- Assign and revoke department memberships.
- Audit profile, account, password and access changes in `audit_logs`.
- Enable Users & Access navigation only where the current workspace and permissions allow it.

## Files added

- `legacy/wwwroot/components/UserAdministrationService.cfc`
- `legacy/wwwroot/users.cfm`
- `legacy/wwwroot/user-access.cfm`

## Files updated

- `legacy/wwwroot/components/NavigationService.cfc`
- `legacy/wwwroot/index.cfm`

## Existing schema used

- `users`
- `roles`
- `user_role_assignments`
- `user_facility_assignments`
- `user_department_assignments`
- `facilities`
- `departments`
- `user_sessions`
- `audit_logs`

No database migration is required.

## Permission model

Network workspace:
- `NETWORK.USERS.VIEW`
- `NETWORK.USERS.MANAGE`

Facility workspace:
- `FACILITIES.USERS.VIEW`
- `FACILITIES.USERS.MANAGE`

The existing seeded role matrix supplies these permissions. Network Administrator can manage organisation-wide assignments. Facility Administrator is restricted to the active facility and cannot grant or revoke Network Administrator or Facility Administrator roles.

## Security behaviour

- All protected pages validate the persisted session.
- All state-changing forms require the session CSRF token.
- Organisation scope is included in user and assignment queries.
- Facility administrators can only manage users assigned to their active facility.
- Facility administrators can only assign users to their active facility.
- Department assignment requires an active membership in the same facility.
- Facility revocation also revokes the user's department and facility-scoped role assignments for that facility.
- A user cannot change their own account status, profile, password, facility assignments or role assignments through this administration module.
- Password reset uses the existing PBKDF2 password hashing service and revokes active persisted sessions.
- Account suspension/inactivation revokes active persisted sessions.
- No physical deletes are performed.
- Access and account changes are written to `audit_logs`.

## Important operational note

A new account is created with a temporary password supplied by the administrator. The system does not currently have a `must_change_password` column or first-login password-change workflow. This is an identified enhancement, not something this batch silently assumes exists. Use synthetic credentials only.

## Installation

Overlay the supplied `legacy/wwwroot` folder onto the project. Do not replace the database, Docker configuration, secrets, or other project files.

From the project root:

```powershell
Copy-Item .\carebridge_batch03\legacy\wwwroot\* `
  .\legacy\wwwroot\ -Recurse -Force

docker restart carebridge-coldfusion
```

## Verification checklist

1. Sign in as the Network Administrator and select Network workspace.
2. Open Users & access; verify the existing administrator appears.
3. Create a synthetic user with a temporary password of at least 12 characters.
4. Assign a facility membership.
5. Assign a facility-scoped role.
6. Assign a department within that facility.
7. Confirm all assignments appear in the user's access page.
8. Revoke and reassign a department.
9. Revoke and reassign a role.
10. Revoke and reassign facility membership.
11. Edit the user's profile.
12. Reset the user's password and verify the old persisted session is revoked.
13. Suspend and reactivate the synthetic user.
14. Clear a test lockout.
15. Inspect `audit_logs` for the user and assignment events.
16. Sign in as a Facility Administrator and verify they cannot list or manage users outside their active facility, assign users to another facility, or grant administrative roles.

## Audit verification query

```sql
SELECT id, facility_id, user_id, action, entity_type, entity_id,
       description, occurred_at
FROM audit_logs
WHERE entity_type = 'USER'
ORDER BY id DESC
LIMIT 100;
```

## Known boundaries / follow-up hardening

- The current schema does not include a forced-password-change flag.
- The existing authorisation service aggregates permissions across active role assignments. Facility-scoped role permission resolution should be hardened in a dedicated security pass before any production use.
- The service prevents deactivation or revocation of the final active Network Administrator.
- The system remains a synthetic-data portfolio demonstration, not a production-ready healthcare system.
- This patch is statically reviewed against the supplied `cb_his_v0.2.0.zip` schema and code. It must be executed and verified in the user's ColdFusion container before being marked complete.
