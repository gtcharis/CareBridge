# CareBridge HIS — CFML Implementation Batch 08

**Batch:** 08 — Pharmacy & Inventory  
**Baseline:** `cb_his_v0.7.0.zip` (accepted Batch 07 — Laboratory Management)  
**Runtime:** Adobe ColdFusion 2021 / MySQL 8 / `CareBridgeDSN`  
**Data:** Synthetic demonstration data only. Not clinically validated and not for real patient care.

## Included files

- `legacy/wwwroot/components/PharmacyService.cfc` — medication catalogue, facility formulary, inventory locations, stock receipts, inventory balances, prescriptions and dispensing.
- `legacy/wwwroot/pharmacy.cfm` — medication catalogue and facility configuration, inventory location setup, stock receiving and stock-on-hand view.
- `legacy/wwwroot/prescriptions.cfm` — facility prescription register.
- `legacy/wwwroot/prescription.cfm` — create a prescription from an open encounter and dispense prescription items.
- `legacy/wwwroot/components/NavigationService.cfc` — enables Pharmacy & Inventory and Prescriptions according to existing permissions.
- `legacy/wwwroot/encounter.cfm` — adds the authorised prescribing action to an open encounter.
- `documentation/CFML_IMPLEMENTATION_BATCH_08.md` — this implementation and test guide.

## Existing schema reused — no migration

Uses the existing tables:
`medications`, `facility_medications`, `inventory_locations`, `inventory_batches`, `stock_movements`, `prescriptions`, `prescription_items`, `dispensations`, `dispensation_items`, `encounters`, `patients`, `patient_names`, `facilities`, `audit_logs`.

No tables, columns, or permissions are added. No migration is required.

## Permissions

The implementation uses the existing permission codes and role grants verified against the v0.7.0 database:

- `PHARMACY.INVENTORY.VIEW`
- `PHARMACY.INVENTORY.MANAGE`
- `PHARMACY.PRESCRIPTIONS.CREATE`
- `PHARMACY.PRESCRIPTIONS.VIEW`
- `PHARMACY.DISPENSATIONS.MANAGE`

The existing grants include prescribing for Doctor and prescription viewing, inventory management and dispensing for Pharmacist. The actual installed role-permission matrix remains authoritative; this batch does not silently broaden role access.

## Workflows

### Medication and facility setup
1. An authorised inventory manager adds or updates an organisation-wide medication catalogue entry.
2. The manager enables/disables each medication for the active facility and sets an optional local reorder level.
3. The manager creates facility inventory locations.

### Stock receiving and visibility
1. Select an enabled facility medication and active inventory location.
2. Record batch number, optional expiry date and unit cost, and quantity received.
3. A positive `RECEIPT` movement is recorded in `stock_movements`.
4. On-hand quantity is calculated as the sum of movements for the batch. The application does not edit a stored balance.

### Prescribing
1. A clinician opens an OPEN encounter and selects **Prescribe medication**.
2. Only active medications enabled at the encounter's facility are selectable.
3. Prescription items record medication, dose, route, frequency, duration, quantity and instructions.
4. The prescription and all items are created in one transaction.

### Dispensing
1. An authorised pharmacist opens a prescription.
2. For each item, the application offers active, unexpired batches of the matching medication with positive stock.
3. Dispensing checks the remaining prescribed quantity and batch balance inside a transaction.
4. It creates a dispensation, dispensation item and negative stock movement in the same transaction.
5. Fully dispensed items are marked `DISPENSED`; the prescription becomes `COMPLETED` when all its items are fully dispensed.

## Integrity and security

- Each page revalidates the persisted session and every POST checks the CSRF token.
- Service methods independently enforce permissions and active facility scope.
- Medication catalogue and facility links are organisation-scoped.
- Inventory locations, batches and movements are facility-scoped.
- Stock is ledger-derived; a dispense cannot exceed the current batch balance.
- A dispense cannot exceed the outstanding quantity prescribed.
- Expired or inactive batches are excluded from dispensing.
- Prescription creation requires an OPEN encounter in the active facility.
- Important actions write to `audit_logs`.
- No physical deletion, stock write-off, stock transfer, return-to-stock, controlled-drug register, barcode workflow, pricing/charging, insurance claim, or external pharmacy integration is included.

## Known limitations / design follow-ups

1. The existing schema has no stocktake or adjustment workflow. Do not edit stock balances manually. A separately audited adjustment workflow should be designed before operational use.
2. The existing `dispensations` header is created per dispense action in this batch; a multi-item prescription may therefore have multiple dispensation headers.
3. The database schema has simple foreign keys on some prescription/dispensation child records. The service checks organisation/facility scope on parent records and batch selections; composite cross-scope constraints should be hardened before production.
4. This batch records a single medication item per prescription creation form. The service accepts multiple items, and the UI can be extended to a multi-line prescription editor.
5. The reorder level is displayed with batch balances; this first iteration does not automatically generate purchase orders or reorder alerts.
6. No dose validation, interaction checking, clinical decision support, or medical recommendations are provided.
7. The existing authorisation service aggregates permissions across roles and does not enforce department-level assignments. This inherited limitation remains.

## Installation

1. Extract `CareBridge_CFML_Batch_08.zip`.
2. Overlay the included `legacy/wwwroot/` directory onto the project `legacy/wwwroot/`, preserving directories and overwriting included files.
3. Copy `documentation/CFML_IMPLEMENTATION_BATCH_08.md` into the project documentation directory.
4. No SQL migration is required. Do not run or create a new migration for this batch.
5. Restart ColdFusion: `docker restart carebridge-coldfusion`.
6. Sign in with a role that has the relevant pharmacy permissions and select an authorised facility workspace.

## Runtime test sequence

1. Sign in as Pharmacist and open Pharmacy & Inventory.
2. Add a synthetic medication catalogue entry. Enable it for the current facility and set a reorder level.
3. Create an inventory location.
4. Receive a synthetic batch with a positive quantity and future expiry date.
5. Confirm the batch appears in Stock on hand with the received quantity.
6. Sign in as Doctor. Open a synthetic patient encounter in OPEN status and select **Prescribe medication**.
7. Create a prescription for the facility-enabled medication.
8. Sign in as Pharmacist. Open Prescriptions, then the new prescription.
9. Dispense part of the prescribed quantity. Confirm the dispensed amount and on-hand balance both update.
10. Dispense the remaining quantity. Confirm the prescription item is DISPENSED and prescription status becomes COMPLETED.
11. Attempt to dispense more than the outstanding prescription quantity and more than the batch balance; both must be rejected.
12. Attempt dispensing from an expired batch; it must not be offered or accepted.
13. Verify audit events: `MEDICATION_SAVED`, `FACILITY_MEDICATION_CONFIGURED`, `INVENTORY_LOCATION_CREATED`, `STOCK_RECEIVED`, `PRESCRIPTION_CREATED`, `MEDICATION_DISPENSED`.
14. Test unauthorised direct URLs, cross-facility ID substitution, CSRF rejection and role-specific navigation.

## Runtime status

This ZIP is a code delivery and static review, not proof of execution in the user's ColdFusion instance. Complete the runtime test sequence before accepting Batch 08. Use synthetic records only.
