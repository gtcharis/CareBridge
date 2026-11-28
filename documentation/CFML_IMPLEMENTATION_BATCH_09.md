# CareBridge CFML Implementation Batch 09 — Billing & Finance

## Baseline
Built cumulatively on `cb_his_v0.7.0` plus Batch 08 Pharmacy & Inventory. Overlay files are listed in MANIFEST.json.

## Scope
- Facility-scoped service catalogue and facility enablement.
- Facility tariffs with effective dates.
- Draft invoice creation with line snapshots and server-calculated totals.
- Invoice issue transition.
- Payment recording and payment allocation with transaction locks and patient/facility validation.
- Billing navigation based on existing permissions.

## Existing schema reused
`service_catalogue`, `facility_services`, `tariffs`, `invoices`, `invoice_items`, `payments`, `payment_allocations`, `financial_adjustments`. No DDL migration is included.

## Permissions
Uses existing `BILLING.INVOICES.VIEW`, `BILLING.INVOICES.CREATE`, `BILLING.PAYMENTS.VIEW`, and `BILLING.PAYMENTS.RECORD`. Existing role matrix grants these to BILLING_OFFICER. Network admin does not automatically gain billing permissions.

## Installation
Overlay `legacy/wwwroot/` onto the project and restart `carebridge-coldfusion`. No database migration.

## Runtime test
1. Login as Billing Officer in a facility workspace.
2. Open Billing & Finance.
3. Add a service catalogue entry.
4. Create an invoice for a synthetic patient with one line.
5. Issue the invoice.
6. Record a payment and allocate part of it.
7. Record/allocate the remaining amount and verify invoice status becomes PAID.
8. Verify audit rows.
9. Confirm Doctor/Receptionist cannot access billing actions without explicit permissions.

## Deliberate limitations
- UI creates one line per invoice; service supports multiple lines for future UI expansion.
- Tariff maintenance UI is not yet exposed; `saveTariff` service is available.
- Financial adjustments, refunds, payment reversals, credit notes, tax calculation, insurance claims and cash reconciliation are not included.
- No real payment gateway is connected. Payments are synthetic records only.
- No tax or discount is applied; totals use DECIMAL values and server-side calculation.
- Invoice encounter ID is optional and validated by FK; production hardening should additionally enforce patient/facility ownership of the encounter in the service.
- This is a development demo, not a production accounting system.
