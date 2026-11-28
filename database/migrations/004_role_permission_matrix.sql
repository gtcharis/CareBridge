
-- CareBridge HIS
-- Migration: 004_role_permission_matrix
-- Purpose: Assign permissions to system roles.
-- Safe to re-run.

START TRANSACTION;

-- -----------------------------------------------------
-- NETWORK ADMINISTRATOR
-- Network administration and oversight.
-- No automatic clinical-record access.
-- -----------------------------------------------------

INSERT IGNORE INTO role_permissions (role_id, permission_id)
SELECT r.id, p.id
FROM roles r
JOIN permissions p ON p.permission_code IN (
    'NETWORK.FACILITIES.VIEW',
    'NETWORK.FACILITIES.CREATE',
    'NETWORK.FACILITIES.UPDATE',
    'NETWORK.USERS.VIEW',
    'NETWORK.USERS.MANAGE',
    'NETWORK.CATALOGUES.MANAGE',
    'NETWORK.REPORTS.VIEW',
    'REPORTS.NETWORK.VIEW',
    'AUDIT.LOGS.VIEW',
    'AUDIT.ACCESS.VIEW'
)
WHERE r.organisation_id = 1
AND r.role_code = 'NETWORK_ADMIN';


-- -----------------------------------------------------
-- FACILITY ADMINISTRATOR
-- Facility operations, not network administration.
-- -----------------------------------------------------

INSERT IGNORE INTO role_permissions (role_id, permission_id)
SELECT r.id, p.id
FROM roles r
JOIN permissions p ON p.permission_code IN (
    'PATIENTS.PATIENTS.VIEW',
    'APPOINTMENTS.APPOINTMENTS.VIEW',
    'APPOINTMENTS.APPOINTMENTS.CREATE',
    'APPOINTMENTS.APPOINTMENTS.UPDATE',
    'APPOINTMENTS.QUEUES.VIEW',
    'APPOINTMENTS.QUEUES.MANAGE',
    'REPORTS.FACILITY.VIEW',
    'AUDIT.LOGS.VIEW'
)
WHERE r.organisation_id = 1
AND r.role_code = 'FACILITY_ADMIN';


-- -----------------------------------------------------
-- MEDICAL DIRECTOR
-- Clinical oversight and reporting.
-- -----------------------------------------------------

INSERT IGNORE INTO role_permissions (role_id, permission_id)
SELECT r.id, p.id
FROM roles r
JOIN permissions p ON p.permission_code IN (
    'PATIENTS.PATIENTS.VIEW',
    'CLINICAL.ENCOUNTERS.VIEW',
    'CLINICAL.NOTES.CREATE',
    'CLINICAL.DIAGNOSES.MANAGE',
    'LABORATORY.RESULTS.VIEW',
    'REPORTS.FACILITY.VIEW',
    'REFERRALS.REFERRALS.VIEW',
    'TRANSFERS.TRANSFERS.VIEW'
)
WHERE r.organisation_id = 1
AND r.role_code = 'MEDICAL_DIRECTOR';


-- -----------------------------------------------------
-- DOCTOR / CLINICIAN
-- Clinical assessment and treatment.
-- -----------------------------------------------------

INSERT IGNORE INTO role_permissions (role_id, permission_id)
SELECT r.id, p.id
FROM roles r
JOIN permissions p ON p.permission_code IN (
    'PATIENTS.PATIENTS.VIEW',
    'PATIENTS.CONSENT.VIEW',
    'APPOINTMENTS.APPOINTMENTS.VIEW',
    'CLINICAL.ENCOUNTERS.VIEW',
    'CLINICAL.ENCOUNTERS.CREATE',
    'CLINICAL.ENCOUNTERS.UPDATE',
    'CLINICAL.NOTES.CREATE',
    'CLINICAL.NOTES.AMEND',
    'CLINICAL.OBSERVATIONS.MANAGE',
    'CLINICAL.DIAGNOSES.MANAGE',
    'LABORATORY.REQUESTS.VIEW',
    'LABORATORY.REQUESTS.CREATE',
    'LABORATORY.RESULTS.VIEW',
    'PHARMACY.PRESCRIPTIONS.VIEW',
    'PHARMACY.PRESCRIPTIONS.CREATE',
    'REFERRALS.REFERRALS.VIEW',
    'REFERRALS.REFERRALS.CREATE',
    'TRANSFERS.TRANSFERS.VIEW'
)
WHERE r.organisation_id = 1
AND r.role_code = 'DOCTOR';


-- -----------------------------------------------------
-- NURSE
-- Nursing observations and patient flow.
-- -----------------------------------------------------

INSERT IGNORE INTO role_permissions (role_id, permission_id)
SELECT r.id, p.id
FROM roles r
JOIN permissions p ON p.permission_code IN (
    'PATIENTS.PATIENTS.VIEW',
    'APPOINTMENTS.APPOINTMENTS.VIEW',
    'APPOINTMENTS.QUEUES.VIEW',
    'CLINICAL.ENCOUNTERS.VIEW',
    'CLINICAL.OBSERVATIONS.MANAGE',
    'LABORATORY.RESULTS.VIEW'
)
WHERE r.organisation_id = 1
AND r.role_code = 'NURSE';


-- -----------------------------------------------------
-- RECEPTIONIST
-- Registration, appointments and queues.
-- -----------------------------------------------------

INSERT IGNORE INTO role_permissions (role_id, permission_id)
SELECT r.id, p.id
FROM roles r
JOIN permissions p ON p.permission_code IN (
    'PATIENTS.PATIENTS.VIEW',
    'PATIENTS.PATIENTS.CREATE',
    'PATIENTS.PATIENTS.UPDATE',
    'PATIENTS.IDENTIFIERS.MANAGE',
    'PATIENTS.CONSENT.VIEW',
    'PATIENTS.CONSENT.MANAGE',
    'APPOINTMENTS.APPOINTMENTS.VIEW',
    'APPOINTMENTS.APPOINTMENTS.CREATE',
    'APPOINTMENTS.APPOINTMENTS.UPDATE',
    'APPOINTMENTS.QUEUES.VIEW',
    'APPOINTMENTS.QUEUES.MANAGE'
)
WHERE r.organisation_id = 1
AND r.role_code = 'RECEPTIONIST';


-- -----------------------------------------------------
-- LABORATORY TECHNICIAN
-- Laboratory workflow and result validation.
-- -----------------------------------------------------

INSERT IGNORE INTO role_permissions (role_id, permission_id)
SELECT r.id, p.id
FROM roles r
JOIN permissions p ON p.permission_code IN (
    'PATIENTS.PATIENTS.VIEW',
    'LABORATORY.REQUESTS.VIEW',
    'LABORATORY.SPECIMENS.MANAGE',
    'LABORATORY.RESULTS.VIEW',
    'LABORATORY.RESULTS.ENTER',
    'LABORATORY.RESULTS.VALIDATE'
)
WHERE r.organisation_id = 1
AND r.role_code = 'LAB_TECHNICIAN';


-- -----------------------------------------------------
-- PHARMACIST
-- Prescriptions, dispensing and inventory.
-- -----------------------------------------------------

INSERT IGNORE INTO role_permissions (role_id, permission_id)
SELECT r.id, p.id
FROM roles r
JOIN permissions p ON p.permission_code IN (
    'PATIENTS.PATIENTS.VIEW',
    'PHARMACY.PRESCRIPTIONS.VIEW',
    'PHARMACY.DISPENSATIONS.MANAGE',
    'PHARMACY.INVENTORY.VIEW',
    'PHARMACY.INVENTORY.MANAGE'
)
WHERE r.organisation_id = 1
AND r.role_code = 'PHARMACIST';


-- -----------------------------------------------------
-- BILLING OFFICER
-- Invoices and payment operations.
-- -----------------------------------------------------

INSERT IGNORE INTO role_permissions (role_id, permission_id)
SELECT r.id, p.id
FROM roles r
JOIN permissions p ON p.permission_code IN (
    'PATIENTS.PATIENTS.VIEW',
    'BILLING.INVOICES.VIEW',
    'BILLING.INVOICES.CREATE',
    'BILLING.PAYMENTS.VIEW',
    'BILLING.PAYMENTS.RECORD',
    'REPORTS.FACILITY.VIEW'
)
WHERE r.organisation_id = 1
AND r.role_code = 'BILLING_OFFICER';


-- -----------------------------------------------------
-- RECORDS OFFICER
-- Patient records and duplicate management.
-- -----------------------------------------------------

INSERT IGNORE INTO role_permissions (role_id, permission_id)
SELECT r.id, p.id
FROM roles r
JOIN permissions p ON p.permission_code IN (
    'PATIENTS.PATIENTS.VIEW',
    'PATIENTS.PATIENTS.CREATE',
    'PATIENTS.PATIENTS.UPDATE',
    'PATIENTS.IDENTIFIERS.MANAGE',
    'PATIENTS.DUPLICATES.REVIEW',
    'PATIENTS.MERGES.MANAGE',
    'PATIENTS.CONSENT.VIEW'
)
WHERE r.organisation_id = 1
AND r.role_code = 'RECORDS_OFFICER';


-- -----------------------------------------------------
-- AUDITOR
-- Read-only audit and reporting access.
-- -----------------------------------------------------

INSERT IGNORE INTO role_permissions (role_id, permission_id)
SELECT r.id, p.id
FROM roles r
JOIN permissions p ON p.permission_code IN (
    'AUDIT.LOGS.VIEW',
    'AUDIT.ACCESS.VIEW',
    'REPORTS.FACILITY.VIEW',
    'REPORTS.NETWORK.VIEW'
)
WHERE r.organisation_id = 1
AND r.role_code = 'AUDITOR';


-- -----------------------------------------------------
-- REFERRAL COORDINATOR
-- Referral workflow.
-- -----------------------------------------------------

INSERT IGNORE INTO role_permissions (role_id, permission_id)
SELECT r.id, p.id
FROM roles r
JOIN permissions p ON p.permission_code IN (
    'PATIENTS.PATIENTS.VIEW',
    'REFERRALS.REFERRALS.VIEW',
    'REFERRALS.REFERRALS.CREATE',
    'REFERRALS.REFERRALS.MANAGE',
    'TRANSFERS.TRANSFERS.VIEW'
)
WHERE r.organisation_id = 1
AND r.role_code = 'REFERRAL_COORDINATOR';


-- -----------------------------------------------------
-- TRANSFER COORDINATOR
-- Formal patient transfer workflow.
-- -----------------------------------------------------

INSERT IGNORE INTO role_permissions (role_id, permission_id)
SELECT r.id, p.id
FROM roles r
JOIN permissions p ON p.permission_code IN (
    'PATIENTS.PATIENTS.VIEW',
    'TRANSFERS.TRANSFERS.VIEW',
    'TRANSFERS.TRANSFERS.CREATE',
    'TRANSFERS.TRANSFERS.MANAGE',
    'REFERRALS.REFERRALS.VIEW'
)
WHERE r.organisation_id = 1
AND r.role_code = 'TRANSFER_COORDINATOR';


-- -----------------------------------------------------
-- MIGRATION RECORD
-- -----------------------------------------------------

INSERT INTO schema_migrations (
    version,
    description,
    applied_at
)
VALUES (
    '004_role_permission_matrix',
    'Assign permissions to CareBridge system roles',
    CURRENT_TIMESTAMP(3)
);

COMMIT;
