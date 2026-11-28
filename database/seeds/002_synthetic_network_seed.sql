-- CareBridge HIS — deterministic synthetic network seed
-- Safe to re-run. Creates an organisation, three mixed facility types,
-- and starter departments. Does NOT create login accounts or passwords.
USE carebridge_legacy;

INSERT INTO organisations (organisation_code, name, legal_name, status)
VALUES ('CB-DEMO', 'CareBridge Demonstration Network', 'CareBridge Demonstration Network', 'ACTIVE')
ON DUPLICATE KEY UPDATE name = VALUES(name), status = VALUES(status);

SET @org_id := (SELECT id FROM organisations WHERE organisation_code = 'CB-DEMO');

INSERT INTO facilities
(organisation_id, facility_code, name, facility_type, city, province, country_code, status)
VALUES
(@org_id, 'CB-HOSP-01', 'CareBridge Central Hospital', 'HOSPITAL', 'Harare', 'Harare', 'ZW', 'ACTIVE'),
(@org_id, 'CB-CLIN-01', 'CareBridge North Clinic', 'CLINIC', 'Harare', 'Harare', 'ZW', 'ACTIVE'),
(@org_id, 'CB-MED-01', 'CareBridge West Medical Centre', 'MEDICAL_CENTRE', 'Harare', 'Harare', 'ZW', 'ACTIVE')
ON DUPLICATE KEY UPDATE name = VALUES(name), status = VALUES(status);

SET @hospital_id := (SELECT id FROM facilities WHERE organisation_id=@org_id AND facility_code='CB-HOSP-01');
SET @clinic_id := (SELECT id FROM facilities WHERE organisation_id=@org_id AND facility_code='CB-CLIN-01');
SET @centre_id := (SELECT id FROM facilities WHERE organisation_id=@org_id AND facility_code='CB-MED-01');

INSERT INTO departments (organisation_id, facility_id, department_code, name, status)
VALUES
(@org_id, @hospital_id, 'RECEPTION', 'Reception', 'ACTIVE'),
(@org_id, @hospital_id, 'OUTPATIENT', 'Outpatient Department', 'ACTIVE'),
(@org_id, @hospital_id, 'NURSING', 'Nursing', 'ACTIVE'),
(@org_id, @hospital_id, 'LAB', 'Laboratory', 'ACTIVE'),
(@org_id, @hospital_id, 'PHARMACY', 'Pharmacy', 'ACTIVE'),
(@org_id, @hospital_id, 'BILLING', 'Billing', 'ACTIVE'),
(@org_id, @clinic_id, 'RECEPTION', 'Reception', 'ACTIVE'),
(@org_id, @clinic_id, 'CONSULT', 'Consultation', 'ACTIVE'),
(@org_id, @clinic_id, 'NURSING', 'Nursing', 'ACTIVE'),
(@org_id, @centre_id, 'RECEPTION', 'Reception', 'ACTIVE'),
(@org_id, @centre_id, 'CONSULT', 'Consultation', 'ACTIVE'),
(@org_id, @centre_id, 'BILLING', 'Billing', 'ACTIVE')
ON DUPLICATE KEY UPDATE name = VALUES(name), status = VALUES(status);

INSERT INTO service_units (organisation_id, facility_id, department_id, unit_code, name, status)
SELECT d.organisation_id, d.facility_id, d.id, 'GENERAL', 'General Service Unit', 'ACTIVE'
FROM departments d
WHERE d.organisation_id = @org_id
  AND d.department_code IN ('OUTPATIENT', 'CONSULT')
ON DUPLICATE KEY UPDATE name = VALUES(name), status = VALUES(status);
