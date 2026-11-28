# CareBridge HIS — CFML Implementation Batch 04

**Batch:** 04 — Patient Administration  
**Baseline:** Batch 03 (User & Access Administration)  
**Database:** Existing CareBridge MySQL 8 schema; no migration included  
**Environment:** Adobe ColdFusion 2021 / MySQL 8  
**Data classification:** Synthetic demonstration data only

## Included

- `patients.cfm` — organisation-wide patient directory and search.
- `patient-register.cfm` — patient registration with demographics, optional identifier, contact details, address, emergency contact and registration-notice acknowledgement.
- `patient.cfm` — patient profile, demographics update, identifier/contact additions, consent history and authorised merge interface.
- `patient-duplicates.cfm` — duplicate review queue and resolution.
- `components/PatientService.cfc` — parameterised patient operations, duplicate matching, access logging and audit logging.
- Updated `components/NavigationService.cfc` — enables Patients navigation for users with `PATIENTS.PATIENTS.VIEW`.
- Batch 03 files are retained in this cumulative patch so it can be applied over the Batch 02 baseline.

## Existing schema used

The implementation uses the existing tables: `patients`, `patient_names`, `patient_identifiers`, `patient_contacts`, `patient_addresses`, `patient_emergency_contacts`, `patient_consent_records`, `patient_duplicate_reviews`, `patient_merge_history`, `patient_access_logs`, and `audit_logs`.

It relies on the existing permissions:

- `PATIENTS.PATIENTS.VIEW`
- `PATIENTS.PATIENTS.CREATE`
- `PATIENTS.PATIENTS.UPDATE`
- `PATIENTS.IDENTIFIERS.MANAGE`
- `PATIENTS.DUPLICATES.REVIEW`
- `PATIENTS.MERGES.MANAGE`
- `PATIENTS.CONSENT.VIEW`
- `PATIENTS.CONSENT.MANAGE`

## Behaviour

- Patient identity is organisation-wide; the patient number is generated at registration.
- Patient searches are constrained by `organisation_id` and parameterised.
- Registration requires a facility workspace so the originating facility can be captured in audit/access records.
- Registration marks records `is_synthetic=1`.
- Possible duplicates are flagged using exact identifier matches or matching first/last name with date of birth (or name-only when DOB is not supplied). This is a candidate heuristic, not identity proof.
- Duplicate candidates are never merged automatically. A reviewer records `CONFIRMED_DUPLICATE` or `CONFIRMED_NOT_DUPLICATE` with notes.
- Patient profile views create `patient_access_logs` entries.
- Registration, demographic changes, identifier/contact additions, consent changes, duplicate review and merges create `audit_logs` entries.
- No patient record is physically deleted.
- Consent acknowledgement is recorded as an event; it is not treated as blanket permission for future processing or cross-facility access.

## Merge boundary — important

The merge operation requires `PATIENTS.MERGES.MANAGE`, a distinct surviving/source patient pair in the same organisation, and a reason. It moves the identity/administrative rows currently in this batch (`patient_names`, `patient_identifiers`, `patient_contacts`, `patient_addresses`, `patient_emergency_contacts`, `patient_consent_records`) to the surviving patient, writes `patient_merge_history`, and marks the source patient `MERGED` without deleting it.

**This is not yet a complete clinical/financial merge.** The later appointments, encounters, laboratory, pharmacy, referral/transfer and billing batches must extend the reconciliation transaction to their patient-linked records before the merge feature can be considered complete for a production system. The current demo should not be used with real patient records.

## Installation

Extract the ZIP and copy the contents of `carebridge_batch04/legacy/wwwroot/` into the existing project `legacy/wwwroot/`, preserving folders and overwriting the updated `components/NavigationService.cfc`. This cumulative patch includes the Batch 03 files as well. Copy `documentation/CFML_IMPLEMENTATION_BATCH_04.md` into the project's `documentation/` folder.

Restart ColdFusion:

```powershell
docker restart carebridge-coldfusion
```

## Runtime verification checklist

1. Sign in as a user with patient view/create permissions and select an authorised facility workspace.
2. Confirm Patients appears in navigation; open `patients.cfm`.
3. Register a synthetic patient with minimum required first/last name. Confirm redirect to `patient.cfm` and a generated patient number.
4. Search by patient number, first name, last name, identifier and contact.
5. Open the profile; verify identifiers, contacts, addresses, emergency contact and consent rows.
6. Update demographics and confirm the previous name row is retained with `is_current=0` and the new row is current.
7. Add a contact and identifier; verify both are stored and audit events are written.
8. Register a second synthetic patient with matching name/date of birth or identifier. Confirm a potential duplicate appears in the review queue.
9. Resolve the review with notes. Confirm reviewer and timestamp are stored. Confirm no merge occurs automatically.
10. If testing merge, use two disposable synthetic records only. Verify the survivor has the identity rows, the source remains with status `MERGED`, and `patient_merge_history` records the reason and reconciliation details.
11. Confirm `patient_access_logs` records profile views and `audit_logs` records registration/update/review/merge events.
12. Test a user without patient permissions; direct access to protected pages/actions must be denied.

## Useful verification SQL

```sql
SELECT id, patient_number, status, is_synthetic, created_at
FROM patients ORDER BY id DESC LIMIT 20;

SELECT p.patient_number, n.first_name, n.middle_name, n.last_name, n.is_current
FROM patients p
JOIN patient_names n ON n.patient_id = p.id
ORDER BY p.id DESC, n.id DESC LIMIT 40;

SELECT id, organisation_id, patient_id, possible_match_patient_id,
       review_status, match_reason, reviewed_by, reviewed_at
FROM patient_duplicate_reviews ORDER BY id DESC LIMIT 30;

SELECT id, surviving_patient_id, merged_patient_id, authorised_by,
       merge_reason, merged_at, reconciliation_details
FROM patient_merge_history ORDER BY id DESC LIMIT 20;

SELECT id, facility_id, patient_id, user_id, access_type, access_reason, accessed_at
FROM patient_access_logs ORDER BY id DESC LIMIT 30;

SELECT id, facility_id, user_id, action, entity_type, entity_id, description, occurred_at
FROM audit_logs WHERE entity_type='PATIENT' ORDER BY id DESC LIMIT 50;
```

## Known limitations before sign-off

- This patch has not been executed against the user's running ColdFusion/MySQL instance. Runtime verification is required before committing.
- Permission aggregation in the existing `AuthorizationService` is inherited from the prior baseline and needs further facility/department-scope hardening before any real deployment.
- Patient-level clinical access is organisation-wide in this batch. More granular clinical consent, break-glass access, and purpose-of-use controls are not implemented here.
- Duplicate matching is deterministic and intentionally conservative; it does not use fuzzy matching or automatic identity resolution.
- Patient merge reconciliation must be extended as later modules introduce patient-linked records.
- Contact/address editing and full identifier lifecycle management can be expanded in a later enhancement; this batch supports adding contacts/identifiers and viewing the resulting profile.
- The demo remains synthetic-only and is not clinically validated or production-ready.
