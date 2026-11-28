
-- CareBridge HIS
-- Migration: 003_rbac_seed
-- Purpose: Seed system roles and permission catalogue.
-- Organisation: CareBridge Demonstration Network
-- Safe to re-run.

START TRANSACTION;

-- -----------------------------------------------------
-- 1. SYSTEM ROLES
-- -----------------------------------------------------

INSERT INTO roles (
    organisation_id,
    role_code,
    role_name,
    description,
    is_system_role,
    status
)
SELECT
    o.id,
    r.role_code,
    r.role_name,
    r.description,
    1,
    'ACTIVE'
FROM organisations o
CROSS JOIN (
    SELECT 'NETWORK_ADMIN' AS role_code,
           'Network Administrator' AS role_name,
           'Manages network-wide configuration and oversight' AS description
    UNION ALL SELECT 'FACILITY_ADMIN', 'Facility Administrator',
           'Manages an assigned facility'
    UNION ALL SELECT 'MEDICAL_DIRECTOR', 'Medical Director',
           'Oversees clinical services and quality'
    UNION ALL SELECT 'DOCTOR', 'Doctor / Clinician',
           'Provides clinical assessment and treatment'
    UNION ALL SELECT 'NURSE', 'Nurse',
           'Provides nursing care and patient observations'
    UNION ALL SELECT 'RECEPTIONIST', 'Receptionist',
           'Manages registration and patient appointments'
    UNION ALL SELECT 'LAB_TECHNICIAN', 'Laboratory Technician',
           'Manages laboratory requests and results'
    UNION ALL SELECT 'PHARMACIST', 'Pharmacist',
           'Manages prescriptions and pharmacy inventory'
    UNION ALL SELECT 'BILLING_OFFICER', 'Cashier / Billing Officer',
           'Manages invoices, payments and billing'
    UNION ALL SELECT 'RECORDS_OFFICER', 'Records Officer',
           'Manages patient records and duplicate reviews'
    UNION ALL SELECT 'AUDITOR', 'Auditor',
           'Reviews audit events and authorised reports'
    UNION ALL SELECT 'REFERRAL_COORDINATOR', 'Referral Coordinator',
           'Coordinates inter-facility referrals'
    UNION ALL SELECT 'TRANSFER_COORDINATOR', 'Transfer Coordinator',
           'Coordinates formal patient transfers'
) r
WHERE o.organisation_code = 'CB-DEMO'
ON DUPLICATE KEY UPDATE
    role_name = VALUES(role_name),
    description = VALUES(description),
    is_system_role = 1,
    status = 'ACTIVE';


-- -----------------------------------------------------
-- 2. PERMISSION CATALOGUE
-- Convention: MODULE.RESOURCE.ACTION
-- -----------------------------------------------------

INSERT INTO permissions (
    permission_code,
    module_name,
    resource_name,
    action_name,
    description
)
VALUES

-- Network administration
('NETWORK.FACILITIES.VIEW', 'NETWORK', 'FACILITIES', 'VIEW', 'View network facilities'),
('NETWORK.FACILITIES.CREATE', 'NETWORK', 'FACILITIES', 'CREATE', 'Create facilities'),
('NETWORK.FACILITIES.UPDATE', 'NETWORK', 'FACILITIES', 'UPDATE', 'Update facilities'),
('NETWORK.USERS.VIEW', 'NETWORK', 'USERS', 'VIEW', 'View network users'),
('NETWORK.USERS.MANAGE', 'NETWORK', 'USERS', 'MANAGE', 'Manage network users and assignments'),
('NETWORK.CATALOGUES.MANAGE', 'NETWORK', 'CATALOGUES', 'MANAGE', 'Manage network catalogue defaults'),
('NETWORK.REPORTS.VIEW', 'NETWORK', 'REPORTS', 'VIEW', 'View network reports'),

-- Patient administration
('PATIENTS.PATIENTS.VIEW', 'PATIENTS', 'PATIENTS', 'VIEW', 'View patient records'),
('PATIENTS.PATIENTS.CREATE', 'PATIENTS', 'PATIENTS', 'CREATE', 'Register patients'),
('PATIENTS.PATIENTS.UPDATE', 'PATIENTS', 'PATIENTS', 'UPDATE', 'Update patient demographics'),
('PATIENTS.IDENTIFIERS.MANAGE', 'PATIENTS', 'IDENTIFIERS', 'MANAGE', 'Manage patient identifiers'),
('PATIENTS.DUPLICATES.REVIEW', 'PATIENTS', 'DUPLICATES', 'REVIEW', 'Review possible duplicate patients'),
('PATIENTS.MERGES.MANAGE', 'PATIENTS', 'MERGES', 'MANAGE', 'Manage patient record merges'),
('PATIENTS.CONSENT.VIEW', 'PATIENTS', 'CONSENT', 'VIEW', 'View patient consent records'),
('PATIENTS.CONSENT.MANAGE', 'PATIENTS', 'CONSENT', 'MANAGE', 'Manage consent records'),

-- Appointments and queues
('APPOINTMENTS.APPOINTMENTS.VIEW', 'APPOINTMENTS', 'APPOINTMENTS', 'VIEW', 'View appointments'),
('APPOINTMENTS.APPOINTMENTS.CREATE', 'APPOINTMENTS', 'APPOINTMENTS', 'CREATE', 'Create appointments'),
('APPOINTMENTS.APPOINTMENTS.UPDATE', 'APPOINTMENTS', 'APPOINTMENTS', 'UPDATE', 'Update appointments'),
('APPOINTMENTS.QUEUES.VIEW', 'APPOINTMENTS', 'QUEUES', 'VIEW', 'View patient queues'),
('APPOINTMENTS.QUEUES.MANAGE', 'APPOINTMENTS', 'QUEUES', 'MANAGE', 'Manage queue entries'),

-- Clinical management
('CLINICAL.ENCOUNTERS.VIEW', 'CLINICAL', 'ENCOUNTERS', 'VIEW', 'View clinical encounters'),
('CLINICAL.ENCOUNTERS.CREATE', 'CLINICAL', 'ENCOUNTERS', 'CREATE', 'Create clinical encounters'),
('CLINICAL.ENCOUNTERS.UPDATE', 'CLINICAL', 'ENCOUNTERS', 'UPDATE', 'Update permitted encounter records'),
('CLINICAL.NOTES.CREATE', 'CLINICAL', 'NOTES', 'CREATE', 'Create clinical notes'),
('CLINICAL.NOTES.AMEND', 'CLINICAL', 'NOTES', 'AMEND', 'Amend clinical notes through audited process'),
('CLINICAL.OBSERVATIONS.MANAGE', 'CLINICAL', 'OBSERVATIONS', 'MANAGE', 'Record patient observations'),
('CLINICAL.DIAGNOSES.MANAGE', 'CLINICAL', 'DIAGNOSES', 'MANAGE', 'Manage encounter diagnoses'),

-- Laboratory
('LABORATORY.REQUESTS.VIEW', 'LABORATORY', 'REQUESTS', 'VIEW', 'View laboratory requests'),
('LABORATORY.REQUESTS.CREATE', 'LABORATORY', 'REQUESTS', 'CREATE', 'Create laboratory requests'),
('LABORATORY.SPECIMENS.MANAGE', 'LABORATORY', 'SPECIMENS', 'MANAGE', 'Manage specimens'),
('LABORATORY.RESULTS.VIEW', 'LABORATORY', 'RESULTS', 'VIEW', 'View laboratory results'),
('LABORATORY.RESULTS.ENTER', 'LABORATORY', 'RESULTS', 'ENTER', 'Enter laboratory results'),
('LABORATORY.RESULTS.VALIDATE', 'LABORATORY', 'RESULTS', 'VALIDATE', 'Validate laboratory results'),

-- Pharmacy
('PHARMACY.PRESCRIPTIONS.VIEW', 'PHARMACY', 'PRESCRIPTIONS', 'VIEW', 'View prescriptions'),
('PHARMACY.PRESCRIPTIONS.CREATE', 'PHARMACY', 'PRESCRIPTIONS', 'CREATE', 'Create prescriptions'),
('PHARMACY.DISPENSATIONS.MANAGE', 'PHARMACY', 'DISPENSATIONS', 'MANAGE', 'Manage dispensing'),
('PHARMACY.INVENTORY.VIEW', 'PHARMACY', 'INVENTORY', 'VIEW', 'View pharmacy inventory'),
('PHARMACY.INVENTORY.MANAGE', 'PHARMACY', 'INVENTORY', 'MANAGE', 'Manage pharmacy inventory'),

-- Billing and finance
('BILLING.INVOICES.VIEW', 'BILLING', 'INVOICES', 'VIEW', 'View invoices'),
('BILLING.INVOICES.CREATE', 'BILLING', 'INVOICES', 'CREATE', 'Create invoices'),
('BILLING.PAYMENTS.VIEW', 'BILLING', 'PAYMENTS', 'VIEW', 'View payments'),
('BILLING.PAYMENTS.RECORD', 'BILLING', 'PAYMENTS', 'RECORD', 'Record payments'),
('BILLING.ADJUSTMENTS.MANAGE', 'BILLING', 'ADJUSTMENTS', 'MANAGE', 'Manage financial adjustments'),

-- Referrals and transfers
('REFERRALS.REFERRALS.VIEW', 'REFERRALS', 'REFERRALS', 'VIEW', 'View referrals'),
('REFERRALS.REFERRALS.CREATE', 'REFERRALS', 'REFERRALS', 'CREATE', 'Create referrals'),
('REFERRALS.REFERRALS.MANAGE', 'REFERRALS', 'REFERRALS', 'MANAGE', 'Manage referral workflow'),
('TRANSFERS.TRANSFERS.VIEW', 'TRANSFERS', 'TRANSFERS', 'VIEW', 'View patient transfers'),
('TRANSFERS.TRANSFERS.CREATE', 'TRANSFERS', 'TRANSFERS', 'CREATE', 'Create transfer requests'),
('TRANSFERS.TRANSFERS.MANAGE', 'TRANSFERS', 'TRANSFERS', 'MANAGE', 'Manage transfer workflow'),

-- Reporting and auditing
('REPORTS.FACILITY.VIEW', 'REPORTS', 'FACILITY', 'VIEW', 'View facility reports'),
('REPORTS.NETWORK.VIEW', 'REPORTS', 'NETWORK', 'VIEW', 'View network reports'),
('AUDIT.LOGS.VIEW', 'AUDIT', 'LOGS', 'VIEW', 'View audit logs'),
('AUDIT.ACCESS.VIEW', 'AUDIT', 'ACCESS', 'VIEW', 'View authorised access history')

ON DUPLICATE KEY UPDATE
    module_name = VALUES(module_name),
    resource_name = VALUES(resource_name),
    action_name = VALUES(action_name),
    description = VALUES(description);


-- Record migration only after successful seed operations.
INSERT INTO schema_migrations (
    version,
    description,
    applied_at
)
VALUES (
    '003_rbac_seed',
    'Seed CareBridge system roles and permission catalogue',
    CURRENT_TIMESTAMP(3)
);

COMMIT;
