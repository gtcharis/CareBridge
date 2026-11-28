# CareBridge HIS — CFML Implementation Batch 06

**Batch:** 06 — Clinical Management (Encounter, Notes, Observations and Diagnoses)  
**Baseline:** `cb_his_v0.4.0.zip` plus the accepted Batch 05 overlay `CareBridge_CFML_Batch_05.zip`  
**Runtime:** Adobe ColdFusion 2021 / MySQL 8 / `CareBridgeDSN`  
**Data:** Synthetic demonstration data only; not clinically validated and not for real patient care.

## Included files

- `components/ClinicalService.cfc` — facility-scoped encounter/worklist and clinical record operations.
- `clinical-worklist.cfm` — current reception patients who are called, waiting or in service.
- `encounter.cfm` — encounter summary, notes, observations, diagnoses and completion.
- `components/NavigationService.cfc` — enables Clinical management for users with encounter view/create permission.
- The package also carries forward the Batch 05 overlay files so it can be installed as a cumulative patch.

## Existing schema reused — no migration

Uses existing `encounters`, `clinical_notes`, `clinical_record_amendments`, `encounter_diagnoses`, `patient_observations`, `queue_entries`, `appointments`, `patients`, `patient_names`, `queues`, `departments`, `facilities`, and `audit_logs`. No new tables or permissions are introduced.

## Workflow

1. Reception moves a queue entry to `IN_SERVICE` in Batch 05.
2. A user with `CLINICAL.ENCOUNTERS.CREATE` starts an encounter from the clinical worklist. The encounter and queue-entry link are created in a transaction; an existing linked encounter is reused.
3. Users with the relevant existing permission can add draft notes, observations and diagnoses.
4. The note author can sign their own draft note. Signed notes are not edited in this batch.
5. Users with `CLINICAL.ENCOUNTERS.UPDATE` can complete an open encounter. Completed encounters reject further notes, observations and diagnoses.

## Permission model

- `CLINICAL.ENCOUNTERS.VIEW`: view clinical worklist and encounters.
- `CLINICAL.ENCOUNTERS.CREATE`: start encounters from `IN_SERVICE` queue entries.
- `CLINICAL.ENCOUNTERS.UPDATE`: complete encounters.
- `CLINICAL.NOTES.CREATE`: add draft notes and sign own drafts.
- `CLINICAL.OBSERVATIONS.MANAGE`: record observations.
- `CLINICAL.DIAGNOSES.MANAGE`: record encounter diagnoses.

These permission codes already exist in migrations 003/004. Network Administrator has no automatic clinical-record access.

## Security and integrity

- Session token is revalidated on each page request; POST actions require CSRF token.
- Service methods enforce permissions and active facility scope.
- Encounters are queried by organisation, facility and encounter ID.
- Encounter creation locks the queue entry and requires `IN_SERVICE`; it prevents duplicate encounter creation by reusing the existing linked encounter.
- Clinical notes are created as DRAFT; signing records signer/time and is restricted to the author.
- Observations and diagnoses are append-only in this batch. No physical deletes or direct edits to signed records.
- Significant actions write `audit_logs`.

## Scope boundaries

- This is a workflow demonstration, not a clinically validated EHR or decision-support system. Do not use real patient data.
- No diagnosis catalogue/ICD validation, medication prescribing, laboratory orders, procedures, allergies, clinical decision support, or external health interoperability in this batch.
- The existing `clinical_record_amendments` table is not exposed as a general-purpose editor here. A separately governed amendment workflow is required before correcting signed clinical records.
- Department-level access hardening remains outstanding in the inherited AuthorizationService.
- Runtime execution in the user's ColdFusion instance is still required; package generation/static checks are not a substitute.

## Installation

1. Extract the ZIP.
2. Overlay `legacy/wwwroot/` onto the project `legacy/wwwroot/`, preserving directories and overwriting `components/NavigationService.cfc`.
3. Copy `documentation/CFML_IMPLEMENTATION_BATCH_06.md` into the project documentation directory.
4. Restart ColdFusion: `docker restart carebridge-coldfusion`.
5. Use a Doctor account with clinical permissions, a facility workspace, and a synthetic patient checked in and moved to `IN_SERVICE`.

No SQL migration is required.

## Runtime test sequence

1. Log in as Receptionist, check in a synthetic appointment or create a walk-in, then move the queue entry through `CALLED` and `IN_SERVICE`.
2. Log in as Doctor and open Clinical management.
3. Start an encounter from the `IN_SERVICE` queue entry.
4. Refresh the worklist and verify the queue entry now links to the encounter; starting again must reuse the same encounter.
5. Add a draft progress note, sign it as the author, and verify it displays as SIGNED.
6. Add synthetic observations (e.g. pulse, temperature) and a synthetic diagnosis entry. These values are test fixtures only, not medical guidance.
7. Complete the encounter and verify clinical entry forms are no longer available.
8. Verify audit events: `ENCOUNTER_STARTED`, `CLINICAL_NOTE_CREATED`, `CLINICAL_NOTE_SIGNED`, `CLINICAL_OBSERVATION_RECORDED`, `CLINICAL_DIAGNOSIS_RECORDED`, `ENCOUNTER_COMPLETED`.
9. Test direct URL access from an unauthorised role and attempt to substitute another facility's encounter ID.
10. Confirm Network Administrator without clinical permissions cannot open the clinical worklist.


## Runtime hotfix — nullable BIGINT parameters

The included `ClinicalService.cfc` is the Fix01 version. Its `startEncounter()` method normalises nullable `department_id` and `appointment_id` values from queue/appointment query results to numeric placeholders before binding. Empty strings are never bound as `CF_SQL_BIGINT`; absent optional identifiers use `null=true`. This addresses the ColdFusion runtime error encountered when starting an encounter from a queue entry with a nullable foreign key. This fix is included in the combined Batch 06 + Batch 07 delivery.
