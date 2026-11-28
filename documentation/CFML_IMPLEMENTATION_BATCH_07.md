# CareBridge HIS — CFML Implementation Batch 07

**Batch:** 07 — Laboratory Management  
**Baseline:** Batch 06 with `CareBridge_CFML_Batch_06_Fix01` nullable-BIGINT correction applied  
**Runtime:** Adobe ColdFusion 2021 / MySQL 8 / `CareBridgeDSN`  
**Data:** Synthetic demonstration data only. Not clinically validated and not for real patient care.

## Included
- `components/LaboratoryService.cfc` — facility-scoped catalogue, order, specimen, result and validation operations.
- `laboratory.cfm` — facility laboratory worklist and enabled test catalogue.
- `lab-order.cfm` — create order from an open encounter; manage specimen collection/receipt; enter and validate results.
- Updated `components/NavigationService.cfc` — Laboratory navigation enabled only for users with relevant permissions.
- Updated `encounter.cfm` — authorised clinicians can open laboratory ordering from an open encounter.
- `laboratory-setup.cfm` — facility administrators configure which organisation catalogue tests are available locally.
- `database/migrations/007_laboratory_catalogue.sql` — adds the catalogue-management permission, grants it to Network and Facility Administrators, seeds 12 synthetic tests, and enables a core set at all active facilities plus extended panels at the hospital.

## Existing schema reused
`lab_tests`, `facility_lab_tests`, `lab_orders`, `lab_order_items`, `specimens`, `lab_results`, `lab_result_amendments`, `encounters`, `patients`, `patient_names`, `facilities`, `audit_logs`. The existing clinical/laboratory tables are reused. Migration 007 adds one catalogue-management permission and seeds the organisation catalogue and facility availability. The six workflow permission codes already present in the baseline are used: `LABORATORY.REQUESTS.CREATE`, `LABORATORY.REQUESTS.VIEW`, `LABORATORY.RESULTS.ENTER`, `LABORATORY.RESULTS.VALIDATE`, `LABORATORY.RESULTS.VIEW`, `LABORATORY.SPECIMENS.MANAGE`.

## Workflow
1. A clinician opens an OPEN encounter and selects **Order laboratory tests**.
2. The clinician selects one or more tests enabled for the active facility and submits a ROUTINE or URGENT order.
3. An authorised specimen handler records collection; they may record collection and receipt together or receive a previously collected specimen.
4. An authorised laboratory user enters a result only after specimen receipt.
5. An authorised validator validates an ENTERED result. The order becomes PARTIAL until all items are validated, then COMPLETED.

## State and integrity rules
- Every page revalidates the persisted session; every POST checks CSRF.
- Service methods enforce permission and active facility scope independently of page controls.
- Encounter must belong to the current organisation and facility and remain OPEN at order creation.
- Every requested test must be ACTIVE and enabled for the active facility.
- One specimen per order item and one result per order item in this batch. Existing result correction is deliberately not exposed; `lab_result_amendments` requires a separately governed amendment workflow.
- Result entry requires a RECEIVED specimen. Validation requires an ENTERED result.
- Validation actor/time are retained in `lab_results`; all material actions create `audit_logs` entries.
- No diagnosis, result interpretation, clinical advice, external lab interface or production claims are included.

## Important baseline assumptions to verify
- Existing role-permission assignments must grant the six laboratory permissions to the intended roles. This batch does not silently change role grants.
- Apply migration 007 before using the workflow. It seeds 12 explicitly synthetic catalogue entries and facility links. No clinical reference ranges are seeded; they must not be treated as validated clinical guidance.
- The current schema permits one specimen/result per order item in application logic; unique constraints are not added.
- `lab_orders` references encounter by simple FK; application-level organisation/facility checks are enforced because the original schema documents this cross-scope FK limitation.
- Department-level assignment hardening remains an inherited limitation.

## Installation
1. Extract the ZIP.
2. Apply `database/migrations/007_laboratory_catalogue.sql` to `carebridge_legacy` using the existing MySQL 8 container/connection. Do not run it against the native Windows MySQL instance on port 3306.
3. Overlay `legacy/wwwroot/` onto the project `legacy/wwwroot/`, preserving directories and overwriting the included files.
4. Copy both batch documentation files into the project documentation directory.
5. Restart ColdFusion: `docker restart carebridge-coldfusion`.
6. Log in as `cbadmin`, select a facility workspace, open **Laboratory setup**, and verify the facility test configuration.
7. Use a Doctor account to order tests from an open encounter; use a Laboratory Technician account for specimen/result processing.

## Runtime test sequence
1. Confirm migration 007 created the 12 organisation catalogue tests and facility test links. Check the facility setup page and verify the expected enabled tests.
2. Log in as Doctor and open an OPEN synthetic encounter.
3. Select **Order laboratory tests**, choose two tests if available, set ROUTINE, and create the order.
4. Log in as Laboratory Technician; open Laboratory and the order.
5. Record a specimen for each item, then receive it (or use receive-immediately for one item).
6. Enter synthetic result values; verify results show ENTERED, not VALIDATED.
7. Validate one item and verify order status PARTIAL. Validate the remaining item and verify order status COMPLETED.
8. Confirm validator identity/time and audit events: `LAB_ORDER_CREATED`, `LAB_SPECIMEN_COLLECTED`, `LAB_SPECIMEN_RECEIVED`, `LAB_RESULT_ENTERED`, `LAB_RESULT_VALIDATED`.
9. Test unauthorised direct URL and POST access, cross-facility order ID substitution, duplicate specimen/result attempts, result entry before specimen receipt, and validation before result entry.
10. Verify that validated results cannot be overwritten through this batch.

## Runtime status
Package generation and static review only. Runtime verification must be completed in the user's ColdFusion/MySQL environment before declaring the batch accepted. The combined delivery also includes the Batch 06 nullable-BIGINT fix; test encounter creation before proceeding with laboratory ordering.
