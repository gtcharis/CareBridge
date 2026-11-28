# CareBridge HIS — CFML Implementation Batch 10

## Scope
Batch 10 implements inter-facility referrals and formal patient transfers using the existing MySQL schema. It adds no database migration and does not alter the existing schema.

## Included
- `ReferralTransferService.cfc`
- `referrals.cfm`, `referral-create.cfm`, `referral.cfm`
- `transfers.cfm`, `transfer-create.cfm`, `transfer.cfm`
- Updated `NavigationService.cfc`

## Referral workflow
- Create a referral from a source facility to a different destination facility.
- Record patient, reason, requested service, urgency and optional source encounter ID.
- Destination-side workflow actions: accept, reject, request clarification, accept after clarification, and complete; cancellation is supported before completion.
- Every state transition is recorded in `referral_events` and `audit_logs`.
- Referral does not automatically move the patient's facility responsibility.

## Transfer workflow
- Create a formal transfer request with reason and optional clinical condition summary.
- State progression: `REQUESTED → ACCEPTED → IN_TRANSIT → RECEIVED → COMPLETED`.
- Reject is available while requested; cancellation is available while requested or accepted.
- Each transition is recorded in `transfer_events` and `audit_logs`.
- Clinical handover is stored in `clinical_handover_records`, with clinical summary, medication summary and outstanding care.

## Access controls
- Uses existing permissions: `REFERRALS.REFERRALS.VIEW/CREATE/MANAGE` and `TRANSFERS.TRANSFERS.VIEW/CREATE/MANAGE`.
- Facility workspaces are limited to transfers/referrals involving their active facility.
- Network workspace can list organisation-wide records. To perform workflow actions as a network administrator, switch into an authorised facility workspace first; workflow transitions are facility-context operations.
- All writes are parameterised and transactional where multiple records are written.
- No physical deletion is implemented.

## Existing schema used
- `referrals`, `referral_events`
- `patient_transfers`, `transfer_events`
- `clinical_handover_records`
- `patients`, `patient_names`, `facilities`, `encounters`, `users`, `audit_logs`

## Install
This is an overlay package. Extract it and copy the `legacy/wwwroot/` folder over the existing project `legacy/wwwroot/`. Copy the `documentation/` files into the project documentation folder. The cumulative ZIP also includes Batch 08 and Batch 09 overlay files.

No SQL migration is required. Restart ColdFusion after copying:

```powershell
docker restart carebridge-coldfusion
```

## Test sequence
1. Sign in as a user with referral create permission in a facility workspace.
2. Create a referral for a synthetic patient to another facility.
3. Sign in as a destination-side Referral Coordinator and accept it.
4. Complete the referral and inspect its event history and `audit_logs`.
5. Create a formal transfer request from a source facility.
6. As destination-side Transfer Coordinator, accept the request.
7. Save a clinical handover record.
8. As source facility, mark the patient departed.
9. As destination facility, confirm arrival and complete the transfer.
10. Verify `transfer_events`, `clinical_handover_records` and `audit_logs`.
11. Test rejected/cancelled paths and attempt access from a facility that is neither source nor destination.
12. Confirm users without the relevant permissions cannot view or change workflows.

## Important limitations / review items
- The source encounter ID is accepted as an optional FK; the service does not yet verify that the encounter belongs to the selected patient and source facility. This needs an additional cross-scope service validation before production.
- Clinical handover is captured as a new record; acknowledgement fields are not yet exposed in the UI.
- No ambulance dispatch, transport vendor, bed management, real-time tracking, external referral network, or national health integration is included.
- Cross-facility patient history remains governed by the existing authorisation model; this workflow does not grant blanket access to the full clinical record.
- Synthetic demonstration only. Do not use real patient data or deploy as a production clinical system.
- ZIP integrity is checked, but this package has not been executed against the user's live ColdFusion/MySQL environment. Runtime verification remains with the install/test cycle.
