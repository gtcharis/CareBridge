# CareBridge HIS — Complete Database Schema & Data Dictionary
**Specification:** CB-DBD-001  
**Version:** 1.0  
**Status:** Draft for design review  
**Target legacy database:** MySQL 8.0 / InnoDB  
**Application:** Adobe ColdFusion 2021 / CFML  
**Modernisation target:** PostgreSQL 18  
**Data classification:** Synthetic demonstration data only

---

## 1. Purpose and design baseline

This document defines the logical and physical database design for CareBridge HIS, a multi-facility healthcare information system operating within one healthcare organisation/network.

Confirmed product decisions:
- One organisation/network contains multiple facilities.
- Facilities may be hospitals, clinics or medical centres.
- Network-level catalogues may be overridden by facilities.
- Patients have one network-wide identity and patient number.
- Possible duplicate patients are flagged for authorised review; no automatic merge.
- Clinical history is shared across facilities subject to role, facility and record-access permissions.
- Basic consent acknowledgement is recorded at registration.
- Referrals and formal patient transfers are supported.

The database is designed for a single organisation instance in the demo, while retaining `organisation_id` boundaries for clean tenancy and future extension. All patient, staff, clinical and financial data must be synthetic.

### 1.1 Conventions

| Item | Convention |
|---|---|
| Primary key | `BIGINT UNSIGNED AUTO_INCREMENT` |
| Foreign key | Same type and signedness as referenced key |
| Character set | `utf8mb4` |
| Collation | `utf8mb4_0900_ai_ci` |
| Engine | InnoDB |
| Timestamp | `DATETIME(3)` stored in UTC |
| Date | `DATE` |
| Money | `DECIMAL(13,2)` |
| Quantity | `DECIMAL(13,3)` |
| Boolean | `TINYINT(1)` |
| Status | `VARCHAR` with application-level allow-list |
| JSON | Only for flexible metadata/audit snapshots, not core relational data |

Use application-generated UUIDs only if an external integration later requires globally portable identifiers. Numeric surrogate keys remain the internal PKs. Business identifiers such as patient numbers and invoice numbers are separate unique columns.

### 1.2 Common rules

1. Never hard-delete signed clinical records, payments, stock movements, transfer events or audit records.
2. Use `status`, `revoked_at`, `cancelled_at` or reversal records instead of destructive deletion.
3. Every operational write must validate organisation and facility scope in the service layer.
4. Foreign keys enforce referential integrity; composite foreign keys enforce organisation/facility consistency where included.
5. All multi-row business operations must run in database transactions.
6. Every sensitive record access and important state change must be auditable.
7. `created_by` and `updated_by` refer to `users.id` unless explicitly documented otherwise.
8. Do not use floating-point values for currency or stock quantities.
9. Store UTC timestamps; convert to local time only for presentation.
10. The application must not rely on client-side permissions or hidden navigation for security.

---

## 2. Entity inventory

| Domain | Tables |
|---|---|
| Organisation/facilities | `organisations`, `facilities`, `departments`, `service_units`, `facility_settings`, `facility_module_settings` |
| Identity/access | `users`, `roles`, `permissions`, `role_permissions`, `user_role_assignments`, `user_facility_assignments`, `user_department_assignments`, `user_sessions`, `authentication_events` |
| Patient identity | `patients`, `patient_names`, `patient_identifiers`, `patient_contacts`, `patient_addresses`, `patient_emergency_contacts`, `patient_consent_records`, `patient_duplicate_reviews`, `patient_merge_history` |
| Patient flow | `appointments`, `appointment_services`, `queues`, `queue_entries`, `encounters` |
| Clinical | `clinical_notes`, `encounter_diagnoses`, `patient_observations`, `treatment_plans`, `clinical_record_amendments`, `patient_allergies` |
| Laboratory | `lab_tests`, `facility_lab_tests`, `lab_orders`, `lab_order_items`, `specimens`, `lab_results`, `lab_result_amendments` |
| Pharmacy/inventory | `medications`, `facility_medications`, `prescriptions`, `prescription_items`, `inventory_locations`, `inventory_batches`, `stock_movements`, `dispensations`, `dispensation_items` |
| Billing | `service_catalogue`, `facility_services`, `tariffs`, `invoices`, `invoice_items`, `payments`, `payment_allocations`, `financial_adjustments` |
| Referrals/transfers | `referrals`, `referral_events`, `patient_transfers`, `transfer_events`, `clinical_handover_records` |
| Audit/configuration | `audit_logs`, `patient_access_logs`, `system_settings`, `catalogue_change_history` |

---

## 3. Complete MySQL 8.0 DDL

The DDL below is ordered by dependency. It is a schema specification and should be reviewed before being converted into migration scripts.

```sql
CREATE DATABASE IF NOT EXISTS carebridge_legacy
  CHARACTER SET utf8mb4 COLLATE utf8mb4_0900_ai_ci;
USE carebridge_legacy;

-- =========================================================
-- A. ORGANISATION AND FACILITY
-- =========================================================

CREATE TABLE organisations (
  id BIGINT UNSIGNED AUTO_INCREMENT PRIMARY KEY,
  organisation_code VARCHAR(30) NOT NULL,
  name VARCHAR(180) NOT NULL,
  legal_name VARCHAR(180) NULL,
  status VARCHAR(20) NOT NULL DEFAULT 'ACTIVE',
  created_at DATETIME(3) NOT NULL DEFAULT CURRENT_TIMESTAMP(3),
  updated_at DATETIME(3) NULL,
  UNIQUE KEY uq_organisations_code (organisation_code)
) ENGINE=InnoDB;

CREATE TABLE facilities (
  id BIGINT UNSIGNED AUTO_INCREMENT PRIMARY KEY,
  organisation_id BIGINT UNSIGNED NOT NULL,
  facility_code VARCHAR(30) NOT NULL,
  name VARCHAR(180) NOT NULL,
  facility_type VARCHAR(30) NOT NULL,
  address_line_1 VARCHAR(180) NULL,
  address_line_2 VARCHAR(180) NULL,
  city VARCHAR(100) NULL,
  province VARCHAR(100) NULL,
  country_code CHAR(2) NULL,
  telephone VARCHAR(40) NULL,
  email VARCHAR(180) NULL,
  status VARCHAR(20) NOT NULL DEFAULT 'ACTIVE',
  created_at DATETIME(3) NOT NULL DEFAULT CURRENT_TIMESTAMP(3),
  updated_at DATETIME(3) NULL,
  UNIQUE KEY uq_facilities_org_code (organisation_id, facility_code),
  UNIQUE KEY uq_facilities_id_org (id, organisation_id),
  KEY idx_facilities_org_status (organisation_id, status),
  CONSTRAINT fk_facilities_org FOREIGN KEY (organisation_id)
    REFERENCES organisations(id)
) ENGINE=InnoDB;

CREATE TABLE departments (
  id BIGINT UNSIGNED AUTO_INCREMENT PRIMARY KEY,
  organisation_id BIGINT UNSIGNED NOT NULL,
  facility_id BIGINT UNSIGNED NOT NULL,
  department_code VARCHAR(30) NOT NULL,
  name VARCHAR(120) NOT NULL,
  status VARCHAR(20) NOT NULL DEFAULT 'ACTIVE',
  created_at DATETIME(3) NOT NULL DEFAULT CURRENT_TIMESTAMP(3),
  UNIQUE KEY uq_departments_facility_code (facility_id, department_code),
  UNIQUE KEY uq_departments_id_facility_org (id, facility_id, organisation_id),
  CONSTRAINT fk_departments_facility_org
    FOREIGN KEY (facility_id, organisation_id)
    REFERENCES facilities(id, organisation_id)
) ENGINE=InnoDB;

CREATE TABLE service_units (
  id BIGINT UNSIGNED AUTO_INCREMENT PRIMARY KEY,
  organisation_id BIGINT UNSIGNED NOT NULL,
  facility_id BIGINT UNSIGNED NOT NULL,
  department_id BIGINT UNSIGNED NOT NULL,
  unit_code VARCHAR(30) NOT NULL,
  name VARCHAR(120) NOT NULL,
  status VARCHAR(20) NOT NULL DEFAULT 'ACTIVE',
  created_at DATETIME(3) NOT NULL DEFAULT CURRENT_TIMESTAMP(3),
  UNIQUE KEY uq_service_units_department_code (department_id, unit_code),
  CONSTRAINT fk_service_units_department
    FOREIGN KEY (department_id, facility_id, organisation_id)
    REFERENCES departments(id, facility_id, organisation_id)
) ENGINE=InnoDB;

CREATE TABLE facility_settings (
  id BIGINT UNSIGNED AUTO_INCREMENT PRIMARY KEY,
  organisation_id BIGINT UNSIGNED NOT NULL,
  facility_id BIGINT UNSIGNED NOT NULL,
  setting_key VARCHAR(100) NOT NULL,
  setting_value JSON NOT NULL,
  updated_by BIGINT UNSIGNED NULL,
  updated_at DATETIME(3) NOT NULL DEFAULT CURRENT_TIMESTAMP(3),
  UNIQUE KEY uq_facility_settings_key (facility_id, setting_key),
  CONSTRAINT fk_facility_settings_facility
    FOREIGN KEY (facility_id, organisation_id)
    REFERENCES facilities(id, organisation_id)
) ENGINE=InnoDB;

CREATE TABLE facility_module_settings (
  id BIGINT UNSIGNED AUTO_INCREMENT PRIMARY KEY,
  organisation_id BIGINT UNSIGNED NOT NULL,
  facility_id BIGINT UNSIGNED NOT NULL,
  module_code VARCHAR(50) NOT NULL,
  enabled TINYINT(1) NOT NULL DEFAULT 1,
  configuration JSON NULL,
  updated_at DATETIME(3) NOT NULL DEFAULT CURRENT_TIMESTAMP(3),
  UNIQUE KEY uq_facility_module (facility_id, module_code),
  CONSTRAINT fk_facility_module_facility
    FOREIGN KEY (facility_id, organisation_id)
    REFERENCES facilities(id, organisation_id)
) ENGINE=InnoDB;

-- =========================================================
-- B. USERS, ROLES AND PERMISSIONS
-- =========================================================

CREATE TABLE users (
  id BIGINT UNSIGNED AUTO_INCREMENT PRIMARY KEY,
  organisation_id BIGINT UNSIGNED NOT NULL,
  username VARCHAR(80) NOT NULL,
  email VARCHAR(180) NOT NULL,
  password_hash VARCHAR(255) NOT NULL,
  first_name VARCHAR(100) NOT NULL,
  last_name VARCHAR(100) NOT NULL,
  telephone VARCHAR(40) NULL,
  status VARCHAR(20) NOT NULL DEFAULT 'ACTIVE',
  failed_login_count INT UNSIGNED NOT NULL DEFAULT 0,
  locked_until DATETIME(3) NULL,
  last_login_at DATETIME(3) NULL,
  created_at DATETIME(3) NOT NULL DEFAULT CURRENT_TIMESTAMP(3),
  updated_at DATETIME(3) NULL,
  UNIQUE KEY uq_users_org_username (organisation_id, username),
  UNIQUE KEY uq_users_org_email (organisation_id, email),
  UNIQUE KEY uq_users_id_org (id, organisation_id),
  CONSTRAINT fk_users_org FOREIGN KEY (organisation_id)
    REFERENCES organisations(id)
) ENGINE=InnoDB;

CREATE TABLE roles (
  id BIGINT UNSIGNED AUTO_INCREMENT PRIMARY KEY,
  organisation_id BIGINT UNSIGNED NOT NULL,
  role_code VARCHAR(50) NOT NULL,
  role_name VARCHAR(100) NOT NULL,
  description VARCHAR(255) NULL,
  is_system_role TINYINT(1) NOT NULL DEFAULT 0,
  status VARCHAR(20) NOT NULL DEFAULT 'ACTIVE',
  UNIQUE KEY uq_roles_org_code (organisation_id, role_code),
  UNIQUE KEY uq_roles_id_org (id, organisation_id),
  CONSTRAINT fk_roles_org FOREIGN KEY (organisation_id)
    REFERENCES organisations(id)
) ENGINE=InnoDB;

CREATE TABLE permissions (
  id BIGINT UNSIGNED AUTO_INCREMENT PRIMARY KEY,
  permission_code VARCHAR(120) NOT NULL,
  module_name VARCHAR(60) NOT NULL,
  resource_name VARCHAR(60) NOT NULL,
  action_name VARCHAR(60) NOT NULL,
  description VARCHAR(255) NULL,
  UNIQUE KEY uq_permissions_code (permission_code)
) ENGINE=InnoDB;

CREATE TABLE role_permissions (
  role_id BIGINT UNSIGNED NOT NULL,
  permission_id BIGINT UNSIGNED NOT NULL,
  granted_at DATETIME(3) NOT NULL DEFAULT CURRENT_TIMESTAMP(3),
  PRIMARY KEY (role_id, permission_id),
  CONSTRAINT fk_role_permissions_role FOREIGN KEY (role_id)
    REFERENCES roles(id),
  CONSTRAINT fk_role_permissions_permission FOREIGN KEY (permission_id)
    REFERENCES permissions(id)
) ENGINE=InnoDB;

CREATE TABLE user_role_assignments (
  id BIGINT UNSIGNED AUTO_INCREMENT PRIMARY KEY,
  organisation_id BIGINT UNSIGNED NOT NULL,
  user_id BIGINT UNSIGNED NOT NULL,
  role_id BIGINT UNSIGNED NOT NULL,
  facility_id BIGINT UNSIGNED NULL,
  assigned_by BIGINT UNSIGNED NOT NULL,
  assigned_at DATETIME(3) NOT NULL DEFAULT CURRENT_TIMESTAMP(3),
  revoked_by BIGINT UNSIGNED NULL,
  revoked_at DATETIME(3) NULL,
  KEY idx_ura_user (user_id, revoked_at),
  KEY idx_ura_facility (facility_id, revoked_at),
  CONSTRAINT fk_ura_user_org FOREIGN KEY (user_id, organisation_id)
    REFERENCES users(id, organisation_id),
  CONSTRAINT fk_ura_role_org FOREIGN KEY (role_id, organisation_id)
    REFERENCES roles(id, organisation_id),
  CONSTRAINT fk_ura_facility_org FOREIGN KEY (facility_id, organisation_id)
    REFERENCES facilities(id, organisation_id),
  CONSTRAINT fk_ura_assigner FOREIGN KEY (assigned_by)
    REFERENCES users(id),
  CONSTRAINT fk_ura_revoker FOREIGN KEY (revoked_by)
    REFERENCES users(id)
) ENGINE=InnoDB;

CREATE TABLE user_facility_assignments (
  id BIGINT UNSIGNED AUTO_INCREMENT PRIMARY KEY,
  organisation_id BIGINT UNSIGNED NOT NULL,
  user_id BIGINT UNSIGNED NOT NULL,
  facility_id BIGINT UNSIGNED NOT NULL,
  assigned_by BIGINT UNSIGNED NOT NULL,
  assigned_at DATETIME(3) NOT NULL DEFAULT CURRENT_TIMESTAMP(3),
  revoked_at DATETIME(3) NULL,
  UNIQUE KEY uq_user_facility_assignment (user_id, facility_id, assigned_at),
  KEY idx_ufa_user_active (user_id, revoked_at),
  CONSTRAINT fk_ufa_user_org FOREIGN KEY (user_id, organisation_id)
    REFERENCES users(id, organisation_id),
  CONSTRAINT fk_ufa_facility_org FOREIGN KEY (facility_id, organisation_id)
    REFERENCES facilities(id, organisation_id),
  CONSTRAINT fk_ufa_assigner FOREIGN KEY (assigned_by)
    REFERENCES users(id)
) ENGINE=InnoDB;

CREATE TABLE user_department_assignments (
  id BIGINT UNSIGNED AUTO_INCREMENT PRIMARY KEY,
  organisation_id BIGINT UNSIGNED NOT NULL,
  facility_id BIGINT UNSIGNED NOT NULL,
  user_id BIGINT UNSIGNED NOT NULL,
  department_id BIGINT UNSIGNED NOT NULL,
  assigned_by BIGINT UNSIGNED NOT NULL,
  assigned_at DATETIME(3) NOT NULL DEFAULT CURRENT_TIMESTAMP(3),
  revoked_at DATETIME(3) NULL,
  KEY idx_uda_user (user_id, revoked_at),
  CONSTRAINT fk_uda_user_org FOREIGN KEY (user_id, organisation_id)
    REFERENCES users(id, organisation_id),
  CONSTRAINT fk_uda_department_scope FOREIGN KEY
    (department_id, facility_id, organisation_id)
    REFERENCES departments(id, facility_id, organisation_id),
  CONSTRAINT fk_uda_assigner FOREIGN KEY (assigned_by)
    REFERENCES users(id)
) ENGINE=InnoDB;

CREATE TABLE user_sessions (
  id BIGINT UNSIGNED AUTO_INCREMENT PRIMARY KEY,
  user_id BIGINT UNSIGNED NOT NULL,
  session_token_hash CHAR(64) NOT NULL,
  active_facility_id BIGINT UNSIGNED NULL,
  created_at DATETIME(3) NOT NULL DEFAULT CURRENT_TIMESTAMP(3),
  last_activity_at DATETIME(3) NOT NULL,
  expires_at DATETIME(3) NOT NULL,
  revoked_at DATETIME(3) NULL,
  ip_address VARCHAR(45) NULL,
  user_agent VARCHAR(500) NULL,
  UNIQUE KEY uq_session_token_hash (session_token_hash),
  KEY idx_sessions_user_active (user_id, expires_at, revoked_at),
  CONSTRAINT fk_sessions_user FOREIGN KEY (user_id) REFERENCES users(id),
  CONSTRAINT fk_sessions_facility FOREIGN KEY (active_facility_id)
    REFERENCES facilities(id)
) ENGINE=InnoDB;

CREATE TABLE authentication_events (
  id BIGINT UNSIGNED AUTO_INCREMENT PRIMARY KEY,
  organisation_id BIGINT UNSIGNED NOT NULL,
  user_id BIGINT UNSIGNED NULL,
  username_attempted VARCHAR(80) NULL,
  event_type VARCHAR(40) NOT NULL,
  outcome VARCHAR(20) NOT NULL,
  ip_address VARCHAR(45) NULL,
  occurred_at DATETIME(3) NOT NULL DEFAULT CURRENT_TIMESTAMP(3),
  details VARCHAR(500) NULL,
  KEY idx_auth_org_date (organisation_id, occurred_at),
  KEY idx_auth_user_date (user_id, occurred_at),
  CONSTRAINT fk_auth_org FOREIGN KEY (organisation_id)
    REFERENCES organisations(id),
  CONSTRAINT fk_auth_user FOREIGN KEY (user_id) REFERENCES users(id)
) ENGINE=InnoDB;

-- =========================================================
-- C. PATIENT IDENTITY AND REGISTRATION
-- =========================================================

CREATE TABLE patients (
  id BIGINT UNSIGNED AUTO_INCREMENT PRIMARY KEY,
  organisation_id BIGINT UNSIGNED NOT NULL,
  patient_number VARCHAR(40) NOT NULL,
  date_of_birth DATE NULL,
  sex VARCHAR(20) NULL,
  marital_status VARCHAR(30) NULL,
  primary_language VARCHAR(40) NULL,
  status VARCHAR(20) NOT NULL DEFAULT 'ACTIVE',
  is_synthetic TINYINT(1) NOT NULL DEFAULT 1,
  created_at DATETIME(3) NOT NULL DEFAULT CURRENT_TIMESTAMP(3),
  created_by BIGINT UNSIGNED NOT NULL,
  updated_at DATETIME(3) NULL,
  updated_by BIGINT UNSIGNED NULL,
  UNIQUE KEY uq_patients_org_number (organisation_id, patient_number),
  UNIQUE KEY uq_patients_id_org (id, organisation_id),
  KEY idx_patients_org_dob (organisation_id, date_of_birth),
  CONSTRAINT fk_patients_org FOREIGN KEY (organisation_id)
    REFERENCES organisations(id),
  CONSTRAINT fk_patients_creator FOREIGN KEY (created_by)
    REFERENCES users(id),
  CONSTRAINT fk_patients_updater FOREIGN KEY (updated_by)
    REFERENCES users(id)
) ENGINE=InnoDB;

CREATE TABLE patient_names (
  id BIGINT UNSIGNED AUTO_INCREMENT PRIMARY KEY,
  patient_id BIGINT UNSIGNED NOT NULL,
  first_name VARCHAR(100) NOT NULL,
  middle_name VARCHAR(100) NULL,
  last_name VARCHAR(100) NOT NULL,
  name_type VARCHAR(30) NOT NULL DEFAULT 'LEGAL',
  is_current TINYINT(1) NOT NULL DEFAULT 1,
  recorded_at DATETIME(3) NOT NULL DEFAULT CURRENT_TIMESTAMP(3),
  recorded_by BIGINT UNSIGNED NOT NULL,
  KEY idx_patient_names_patient (patient_id, is_current),
  KEY idx_patient_names_search (last_name, first_name),
  CONSTRAINT fk_patient_names_patient FOREIGN KEY (patient_id)
    REFERENCES patients(id),
  CONSTRAINT fk_patient_names_user FOREIGN KEY (recorded_by)
    REFERENCES users(id)
) ENGINE=InnoDB;

CREATE TABLE patient_identifiers (
  id BIGINT UNSIGNED AUTO_INCREMENT PRIMARY KEY,
  patient_id BIGINT UNSIGNED NOT NULL,
  identifier_type VARCHAR(40) NOT NULL,
  identifier_value VARCHAR(100) NOT NULL,
  issuing_authority VARCHAR(120) NULL,
  is_primary TINYINT(1) NOT NULL DEFAULT 0,
  created_at DATETIME(3) NOT NULL DEFAULT CURRENT_TIMESTAMP(3),
  KEY idx_patient_identifier_lookup
    (identifier_type, identifier_value, issuing_authority),
  KEY idx_patient_identifiers_patient (patient_id),
  CONSTRAINT fk_patient_identifiers_patient FOREIGN KEY (patient_id)
    REFERENCES patients(id)
) ENGINE=InnoDB;

CREATE TABLE patient_contacts (
  id BIGINT UNSIGNED AUTO_INCREMENT PRIMARY KEY,
  patient_id BIGINT UNSIGNED NOT NULL,
  contact_type VARCHAR(30) NOT NULL,
  contact_value VARCHAR(180) NOT NULL,
  is_primary TINYINT(1) NOT NULL DEFAULT 0,
  is_verified TINYINT(1) NOT NULL DEFAULT 0,
  recorded_at DATETIME(3) NOT NULL DEFAULT CURRENT_TIMESTAMP(3),
  KEY idx_patient_contacts_patient (patient_id),
  CONSTRAINT fk_patient_contacts_patient FOREIGN KEY (patient_id)
    REFERENCES patients(id)
) ENGINE=InnoDB;

CREATE TABLE patient_addresses (
  id BIGINT UNSIGNED AUTO_INCREMENT PRIMARY KEY,
  patient_id BIGINT UNSIGNED NOT NULL,
  address_type VARCHAR(30) NOT NULL DEFAULT 'RESIDENTIAL',
  address_line_1 VARCHAR(180) NOT NULL,
  address_line_2 VARCHAR(180) NULL,
  city VARCHAR(100) NULL,
  province VARCHAR(100) NULL,
  country_code CHAR(2) NULL,
  is_current TINYINT(1) NOT NULL DEFAULT 1,
  recorded_at DATETIME(3) NOT NULL DEFAULT CURRENT_TIMESTAMP(3),
  KEY idx_patient_addresses_patient (patient_id, is_current),
  CONSTRAINT fk_patient_addresses_patient FOREIGN KEY (patient_id)
    REFERENCES patients(id)
) ENGINE=InnoDB;

CREATE TABLE patient_emergency_contacts (
  id BIGINT UNSIGNED AUTO_INCREMENT PRIMARY KEY,
  patient_id BIGINT UNSIGNED NOT NULL,
  full_name VARCHAR(180) NOT NULL,
  relationship VARCHAR(80) NULL,
  telephone VARCHAR(40) NOT NULL,
  alternate_telephone VARCHAR(40) NULL,
  created_at DATETIME(3) NOT NULL DEFAULT CURRENT_TIMESTAMP(3),
  KEY idx_emergency_contacts_patient (patient_id),
  CONSTRAINT fk_emergency_contacts_patient FOREIGN KEY (patient_id)
    REFERENCES patients(id)
) ENGINE=InnoDB;

CREATE TABLE patient_consent_records (
  id BIGINT UNSIGNED AUTO_INCREMENT PRIMARY KEY,
  patient_id BIGINT UNSIGNED NOT NULL,
  consent_type VARCHAR(40) NOT NULL,
  notice_version VARCHAR(40) NOT NULL,
  acknowledgement_status VARCHAR(20) NOT NULL,
  acknowledged_by_user_id BIGINT UNSIGNED NOT NULL,
  representative_name VARCHAR(180) NULL,
  relationship_to_patient VARCHAR(80) NULL,
  acknowledged_at DATETIME(3) NOT NULL,
  notes TEXT NULL,
  KEY idx_consent_patient_date (patient_id, acknowledged_at),
  CONSTRAINT fk_consent_patient FOREIGN KEY (patient_id)
    REFERENCES patients(id),
  CONSTRAINT fk_consent_user FOREIGN KEY (acknowledged_by_user_id)
    REFERENCES users(id)
) ENGINE=InnoDB;

CREATE TABLE patient_duplicate_reviews (
  id BIGINT UNSIGNED AUTO_INCREMENT PRIMARY KEY,
  organisation_id BIGINT UNSIGNED NOT NULL,
  patient_id BIGINT UNSIGNED NOT NULL,
  possible_match_patient_id BIGINT UNSIGNED NOT NULL,
  review_status VARCHAR(30) NOT NULL DEFAULT 'POTENTIAL_MATCH',
  match_reason VARCHAR(255) NULL,
  reviewed_by BIGINT UNSIGNED NULL,
  reviewed_at DATETIME(3) NULL,
  resolution_notes TEXT NULL,
  created_at DATETIME(3) NOT NULL DEFAULT CURRENT_TIMESTAMP(3),
  KEY idx_duplicate_org_status (organisation_id, review_status),
  KEY idx_duplicate_pair (patient_id, possible_match_patient_id),
  CONSTRAINT fk_duplicate_org FOREIGN KEY (organisation_id)
    REFERENCES organisations(id),
  CONSTRAINT fk_duplicate_patient FOREIGN KEY (patient_id)
    REFERENCES patients(id),
  CONSTRAINT fk_duplicate_match FOREIGN KEY (possible_match_patient_id)
    REFERENCES patients(id),
  CONSTRAINT fk_duplicate_reviewer FOREIGN KEY (reviewed_by)
    REFERENCES users(id),
  CONSTRAINT chk_duplicate_not_self CHECK (patient_id <> possible_match_patient_id)
) ENGINE=InnoDB;

CREATE TABLE patient_merge_history (
  id BIGINT UNSIGNED AUTO_INCREMENT PRIMARY KEY,
  organisation_id BIGINT UNSIGNED NOT NULL,
  surviving_patient_id BIGINT UNSIGNED NOT NULL,
  merged_patient_id BIGINT UNSIGNED NOT NULL,
  authorised_by BIGINT UNSIGNED NOT NULL,
  merge_reason VARCHAR(500) NOT NULL,
  merged_at DATETIME(3) NOT NULL DEFAULT CURRENT_TIMESTAMP(3),
  reconciliation_details JSON NULL,
  UNIQUE KEY uq_merged_patient_once (merged_patient_id),
  CONSTRAINT fk_merge_org FOREIGN KEY (organisation_id)
    REFERENCES organisations(id),
  CONSTRAINT fk_merge_survivor FOREIGN KEY (surviving_patient_id)
    REFERENCES patients(id),
  CONSTRAINT fk_merge_source FOREIGN KEY (merged_patient_id)
    REFERENCES patients(id),
  CONSTRAINT fk_merge_authoriser FOREIGN KEY (authorised_by)
    REFERENCES users(id),
  CONSTRAINT chk_merge_not_self CHECK (surviving_patient_id <> merged_patient_id)
) ENGINE=InnoDB;

-- =========================================================
-- D. APPOINTMENTS, QUEUES AND ENCOUNTERS
-- =========================================================

CREATE TABLE appointments (
  id BIGINT UNSIGNED AUTO_INCREMENT PRIMARY KEY,
  organisation_id BIGINT UNSIGNED NOT NULL,
  facility_id BIGINT UNSIGNED NOT NULL,
  department_id BIGINT UNSIGNED NULL,
  patient_id BIGINT UNSIGNED NOT NULL,
  appointment_number VARCHAR(40) NOT NULL,
  scheduled_start DATETIME(3) NOT NULL,
  scheduled_end DATETIME(3) NULL,
  appointment_type VARCHAR(40) NOT NULL,
  status VARCHAR(30) NOT NULL DEFAULT 'BOOKED',
  reason TEXT NULL,
  booked_by BIGINT UNSIGNED NOT NULL,
  created_at DATETIME(3) NOT NULL DEFAULT CURRENT_TIMESTAMP(3),
  UNIQUE KEY uq_appointments_facility_number (facility_id, appointment_number),
  KEY idx_appointments_schedule (facility_id, scheduled_start, status),
  KEY idx_appointments_patient (patient_id, scheduled_start),
  CONSTRAINT fk_appointments_facility_org FOREIGN KEY
    (facility_id, organisation_id)
    REFERENCES facilities(id, organisation_id),
  CONSTRAINT fk_appointments_patient_org FOREIGN KEY
    (patient_id, organisation_id)
    REFERENCES patients(id, organisation_id),
  CONSTRAINT fk_appointments_department_scope FOREIGN KEY
    (department_id, facility_id, organisation_id)
    REFERENCES departments(id, facility_id, organisation_id),
  CONSTRAINT fk_appointments_booker FOREIGN KEY (booked_by)
    REFERENCES users(id)
) ENGINE=InnoDB;

CREATE TABLE appointment_services (
  id BIGINT UNSIGNED AUTO_INCREMENT PRIMARY KEY,
  appointment_id BIGINT UNSIGNED NOT NULL,
  service_id BIGINT UNSIGNED NULL,
  service_description VARCHAR(180) NOT NULL,
  notes VARCHAR(500) NULL,
  CONSTRAINT fk_appointment_services_appointment FOREIGN KEY
    (appointment_id) REFERENCES appointments(id)
) ENGINE=InnoDB;

CREATE TABLE queues (
  id BIGINT UNSIGNED AUTO_INCREMENT PRIMARY KEY,
  organisation_id BIGINT UNSIGNED NOT NULL,
  facility_id BIGINT UNSIGNED NOT NULL,
  department_id BIGINT UNSIGNED NULL,
  queue_code VARCHAR(30) NOT NULL,
  queue_name VARCHAR(100) NOT NULL,
  status VARCHAR(20) NOT NULL DEFAULT 'ACTIVE',
  UNIQUE KEY uq_queues_facility_code (facility_id, queue_code),
  CONSTRAINT fk_queues_facility_org FOREIGN KEY
    (facility_id, organisation_id)
    REFERENCES facilities(id, organisation_id),
  CONSTRAINT fk_queues_department_scope FOREIGN KEY
    (department_id, facility_id, organisation_id)
    REFERENCES departments(id, facility_id, organisation_id)
) ENGINE=InnoDB;

CREATE TABLE queue_entries (
  id BIGINT UNSIGNED AUTO_INCREMENT PRIMARY KEY,
  organisation_id BIGINT UNSIGNED NOT NULL,
  facility_id BIGINT UNSIGNED NOT NULL,
  queue_id BIGINT UNSIGNED NOT NULL,
  patient_id BIGINT UNSIGNED NOT NULL,
  appointment_id BIGINT UNSIGNED NULL,
  encounter_id BIGINT UNSIGNED NULL,
  queue_number VARCHAR(30) NOT NULL,
  priority VARCHAR(20) NOT NULL DEFAULT 'NORMAL',
  status VARCHAR(30) NOT NULL DEFAULT 'WAITING',
  checked_in_at DATETIME(3) NOT NULL DEFAULT CURRENT_TIMESTAMP(3),
  called_at DATETIME(3) NULL,
  completed_at DATETIME(3) NULL,
  KEY idx_queue_entries_worklist (queue_id, status, checked_in_at),
  KEY idx_queue_entries_patient (patient_id, checked_in_at),
  CONSTRAINT fk_queue_entries_facility_org FOREIGN KEY
    (facility_id, organisation_id)
    REFERENCES facilities(id, organisation_id),
  CONSTRAINT fk_queue_entries_queue FOREIGN KEY (queue_id)
    REFERENCES queues(id),
  CONSTRAINT fk_queue_entries_patient_org FOREIGN KEY
    (patient_id, organisation_id)
    REFERENCES patients(id, organisation_id),
  CONSTRAINT fk_queue_entries_appointment FOREIGN KEY (appointment_id)
    REFERENCES appointments(id),
  CONSTRAINT fk_queue_entries_encounter FOREIGN KEY (encounter_id)
    REFERENCES encounters(id)
) ENGINE=InnoDB;

CREATE TABLE encounters (
  id BIGINT UNSIGNED AUTO_INCREMENT PRIMARY KEY,
  organisation_id BIGINT UNSIGNED NOT NULL,
  facility_id BIGINT UNSIGNED NOT NULL,
  department_id BIGINT UNSIGNED NULL,
  patient_id BIGINT UNSIGNED NOT NULL,
  appointment_id BIGINT UNSIGNED NULL,
  encounter_number VARCHAR(40) NOT NULL,
  encounter_type VARCHAR(40) NOT NULL,
  status VARCHAR(30) NOT NULL DEFAULT 'OPEN',
  started_at DATETIME(3) NOT NULL,
  ended_at DATETIME(3) NULL,
  attending_clinician_id BIGINT UNSIGNED NULL,
  created_by BIGINT UNSIGNED NOT NULL,
  created_at DATETIME(3) NOT NULL DEFAULT CURRENT_TIMESTAMP(3),
  UNIQUE KEY uq_encounters_facility_number (facility_id, encounter_number),
  KEY idx_encounters_patient_date (patient_id, started_at),
  KEY idx_encounters_facility_status (facility_id, status, started_at),
  CONSTRAINT fk_encounters_facility_org FOREIGN KEY
    (facility_id, organisation_id)
    REFERENCES facilities(id, organisation_id),
  CONSTRAINT fk_encounters_patient_org FOREIGN KEY
    (patient_id, organisation_id)
    REFERENCES patients(id, organisation_id),
  CONSTRAINT fk_encounters_department_scope FOREIGN KEY
    (department_id, facility_id, organisation_id)
    REFERENCES departments(id, facility_id, organisation_id),
  CONSTRAINT fk_encounters_appointment FOREIGN KEY (appointment_id)
    REFERENCES appointments(id),
  CONSTRAINT fk_encounters_clinician FOREIGN KEY (attending_clinician_id)
    REFERENCES users(id),
  CONSTRAINT fk_encounters_creator FOREIGN KEY (created_by)
    REFERENCES users(id)
) ENGINE=InnoDB;

-- =========================================================
-- E. CLINICAL RECORDS
-- =========================================================

CREATE TABLE clinical_notes (
  id BIGINT UNSIGNED AUTO_INCREMENT PRIMARY KEY,
  encounter_id BIGINT UNSIGNED NOT NULL,
  note_type VARCHAR(40) NOT NULL,
  note_text LONGTEXT NOT NULL,
  author_user_id BIGINT UNSIGNED NOT NULL,
  authored_at DATETIME(3) NOT NULL,
  status VARCHAR(20) NOT NULL DEFAULT 'DRAFT',
  signed_at DATETIME(3) NULL,
  signed_by BIGINT UNSIGNED NULL,
  KEY idx_clinical_notes_encounter (encounter_id, authored_at),
  CONSTRAINT fk_clinical_notes_encounter FOREIGN KEY (encounter_id)
    REFERENCES encounters(id),
  CONSTRAINT fk_clinical_notes_author FOREIGN KEY (author_user_id)
    REFERENCES users(id),
  CONSTRAINT fk_clinical_notes_signer FOREIGN KEY (signed_by)
    REFERENCES users(id)
) ENGINE=InnoDB;

CREATE TABLE encounter_diagnoses (
  id BIGINT UNSIGNED AUTO_INCREMENT PRIMARY KEY,
  encounter_id BIGINT UNSIGNED NOT NULL,
  diagnosis_code VARCHAR(40) NULL,
  diagnosis_description VARCHAR(255) NOT NULL,
  diagnosis_type VARCHAR(30) NOT NULL DEFAULT 'PRIMARY',
  status VARCHAR(20) NOT NULL DEFAULT 'ACTIVE',
  recorded_by BIGINT UNSIGNED NOT NULL,
  recorded_at DATETIME(3) NOT NULL DEFAULT CURRENT_TIMESTAMP(3),
  KEY idx_diagnoses_encounter (encounter_id),
  CONSTRAINT fk_diagnoses_encounter FOREIGN KEY (encounter_id)
    REFERENCES encounters(id),
  CONSTRAINT fk_diagnoses_user FOREIGN KEY (recorded_by)
    REFERENCES users(id)
) ENGINE=InnoDB;

CREATE TABLE patient_observations (
  id BIGINT UNSIGNED AUTO_INCREMENT PRIMARY KEY,
  encounter_id BIGINT UNSIGNED NOT NULL,
  observation_code VARCHAR(50) NOT NULL,
  observation_name VARCHAR(100) NOT NULL,
  numeric_value DECIMAL(13,3) NULL,
  text_value VARCHAR(255) NULL,
  unit VARCHAR(30) NULL,
  observed_at DATETIME(3) NOT NULL,
  recorded_by BIGINT UNSIGNED NOT NULL,
  created_at DATETIME(3) NOT NULL DEFAULT CURRENT_TIMESTAMP(3),
  KEY idx_observations_encounter (encounter_id, observed_at),
  CONSTRAINT fk_observations_encounter FOREIGN KEY (encounter_id)
    REFERENCES encounters(id),
  CONSTRAINT fk_observations_user FOREIGN KEY (recorded_by)
    REFERENCES users(id)
) ENGINE=InnoDB;

CREATE TABLE treatment_plans (
  id BIGINT UNSIGNED AUTO_INCREMENT PRIMARY KEY,
  encounter_id BIGINT UNSIGNED NOT NULL,
  plan_text LONGTEXT NOT NULL,
  status VARCHAR(20) NOT NULL DEFAULT 'ACTIVE',
  created_by BIGINT UNSIGNED NOT NULL,
  created_at DATETIME(3) NOT NULL DEFAULT CURRENT_TIMESTAMP(3),
  reviewed_by BIGINT UNSIGNED NULL,
  reviewed_at DATETIME(3) NULL,
  KEY idx_treatment_plans_encounter (encounter_id),
  CONSTRAINT fk_treatment_plans_encounter FOREIGN KEY (encounter_id)
    REFERENCES encounters(id),
  CONSTRAINT fk_treatment_plans_creator FOREIGN KEY (created_by)
    REFERENCES users(id),
  CONSTRAINT fk_treatment_plans_reviewer FOREIGN KEY (reviewed_by)
    REFERENCES users(id)
) ENGINE=InnoDB;

CREATE TABLE clinical_record_amendments (
  id BIGINT UNSIGNED AUTO_INCREMENT PRIMARY KEY,
  encounter_id BIGINT UNSIGNED NOT NULL,
  record_type VARCHAR(40) NOT NULL,
  record_id BIGINT UNSIGNED NOT NULL,
  amendment_reason VARCHAR(500) NOT NULL,
  previous_content JSON NULL,
  corrected_content JSON NOT NULL,
  amended_by BIGINT UNSIGNED NOT NULL,
  amended_at DATETIME(3) NOT NULL DEFAULT CURRENT_TIMESTAMP(3),
  KEY idx_clinical_amendment_record (record_type, record_id),
  CONSTRAINT fk_clinical_amendment_encounter FOREIGN KEY (encounter_id)
    REFERENCES encounters(id),
  CONSTRAINT fk_clinical_amendment_user FOREIGN KEY (amended_by)
    REFERENCES users(id)
) ENGINE=InnoDB;

CREATE TABLE patient_allergies (
  id BIGINT UNSIGNED AUTO_INCREMENT PRIMARY KEY,
  patient_id BIGINT UNSIGNED NOT NULL,
  allergen VARCHAR(180) NOT NULL,
  reaction VARCHAR(255) NULL,
  severity VARCHAR(30) NULL,
  status VARCHAR(20) NOT NULL DEFAULT 'ACTIVE',
  recorded_by BIGINT UNSIGNED NOT NULL,
  recorded_at DATETIME(3) NOT NULL DEFAULT CURRENT_TIMESTAMP(3),
  KEY idx_patient_allergies_patient (patient_id, status),
  CONSTRAINT fk_patient_allergies_patient FOREIGN KEY (patient_id)
    REFERENCES patients(id),
  CONSTRAINT fk_patient_allergies_user FOREIGN KEY (recorded_by)
    REFERENCES users(id)
) ENGINE=InnoDB;

-- =========================================================
-- F. LABORATORY
-- =========================================================

CREATE TABLE lab_tests (
  id BIGINT UNSIGNED AUTO_INCREMENT PRIMARY KEY,
  organisation_id BIGINT UNSIGNED NOT NULL,
  test_code VARCHAR(40) NOT NULL,
  test_name VARCHAR(160) NOT NULL,
  specimen_type VARCHAR(80) NULL,
  result_type VARCHAR(30) NOT NULL DEFAULT 'TEXT',
  default_unit VARCHAR(30) NULL,
  reference_range_text VARCHAR(120) NULL,
  status VARCHAR(20) NOT NULL DEFAULT 'ACTIVE',
  UNIQUE KEY uq_lab_tests_org_code (organisation_id, test_code),
  UNIQUE KEY uq_lab_tests_id_org (id, organisation_id),
  CONSTRAINT fk_lab_tests_org FOREIGN KEY (organisation_id)
    REFERENCES organisations(id)
) ENGINE=InnoDB;

CREATE TABLE facility_lab_tests (
  id BIGINT UNSIGNED AUTO_INCREMENT PRIMARY KEY,
  organisation_id BIGINT UNSIGNED NOT NULL,
  facility_id BIGINT UNSIGNED NOT NULL,
  lab_test_id BIGINT UNSIGNED NOT NULL,
  enabled TINYINT(1) NOT NULL DEFAULT 1,
  local_turnaround_hours SMALLINT UNSIGNED NULL,
  local_reference_range VARCHAR(120) NULL,
  UNIQUE KEY uq_facility_lab_test (facility_id, lab_test_id),
  CONSTRAINT fk_facility_lab_facility FOREIGN KEY
    (facility_id, organisation_id)
    REFERENCES facilities(id, organisation_id),
  CONSTRAINT fk_facility_lab_test_org FOREIGN KEY
    (lab_test_id, organisation_id)
    REFERENCES lab_tests(id, organisation_id)
) ENGINE=InnoDB;

CREATE TABLE lab_orders (
  id BIGINT UNSIGNED AUTO_INCREMENT PRIMARY KEY,
  organisation_id BIGINT UNSIGNED NOT NULL,
  facility_id BIGINT UNSIGNED NOT NULL,
  encounter_id BIGINT UNSIGNED NOT NULL,
  order_number VARCHAR(40) NOT NULL,
  ordered_by BIGINT UNSIGNED NOT NULL,
  ordered_at DATETIME(3) NOT NULL DEFAULT CURRENT_TIMESTAMP(3),
  priority VARCHAR(20) NOT NULL DEFAULT 'ROUTINE',
  status VARCHAR(30) NOT NULL DEFAULT 'ORDERED',
  KEY idx_lab_orders_facility_status (facility_id, status, ordered_at),
  UNIQUE KEY uq_lab_orders_facility_number (facility_id, order_number),
  CONSTRAINT fk_lab_orders_facility_org FOREIGN KEY
    (facility_id, organisation_id)
    REFERENCES facilities(id, organisation_id),
  CONSTRAINT fk_lab_orders_encounter FOREIGN KEY (encounter_id)
    REFERENCES encounters(id),
  CONSTRAINT fk_lab_orders_user FOREIGN KEY (ordered_by)
    REFERENCES users(id)
) ENGINE=InnoDB;

CREATE TABLE lab_order_items (
  id BIGINT UNSIGNED AUTO_INCREMENT PRIMARY KEY,
  lab_order_id BIGINT UNSIGNED NOT NULL,
  lab_test_id BIGINT UNSIGNED NOT NULL,
  status VARCHAR(30) NOT NULL DEFAULT 'ORDERED',
  instructions VARCHAR(500) NULL,
  CONSTRAINT fk_lab_order_items_order FOREIGN KEY (lab_order_id)
    REFERENCES lab_orders(id),
  CONSTRAINT fk_lab_order_items_test FOREIGN KEY (lab_test_id)
    REFERENCES lab_tests(id)
) ENGINE=InnoDB;

CREATE TABLE specimens (
  id BIGINT UNSIGNED AUTO_INCREMENT PRIMARY KEY,
  lab_order_item_id BIGINT UNSIGNED NOT NULL,
  specimen_number VARCHAR(40) NOT NULL,
  specimen_type VARCHAR(80) NOT NULL,
  collected_by BIGINT UNSIGNED NULL,
  collected_at DATETIME(3) NULL,
  received_at DATETIME(3) NULL,
  status VARCHAR(30) NOT NULL DEFAULT 'PENDING_COLLECTION',
  UNIQUE KEY uq_specimens_number (specimen_number),
  CONSTRAINT fk_specimens_order_item FOREIGN KEY (lab_order_item_id)
    REFERENCES lab_order_items(id),
  CONSTRAINT fk_specimens_collector FOREIGN KEY (collected_by)
    REFERENCES users(id)
) ENGINE=InnoDB;

CREATE TABLE lab_results (
  id BIGINT UNSIGNED AUTO_INCREMENT PRIMARY KEY,
  lab_order_item_id BIGINT UNSIGNED NOT NULL,
  specimen_id BIGINT UNSIGNED NULL,
  result_value VARCHAR(500) NOT NULL,
  numeric_value DECIMAL(13,3) NULL,
  unit VARCHAR(30) NULL,
  reference_range VARCHAR(120) NULL,
  abnormal_flag VARCHAR(20) NULL,
  result_status VARCHAR(30) NOT NULL DEFAULT 'DRAFT',
  entered_by BIGINT UNSIGNED NOT NULL,
  entered_at DATETIME(3) NOT NULL DEFAULT CURRENT_TIMESTAMP(3),
  validated_by BIGINT UNSIGNED NULL,
  validated_at DATETIME(3) NULL,
  KEY idx_lab_results_order_item (lab_order_item_id),
  CONSTRAINT fk_lab_results_order_item FOREIGN KEY (lab_order_item_id)
    REFERENCES lab_order_items(id),
  CONSTRAINT fk_lab_results_specimen FOREIGN KEY (specimen_id)
    REFERENCES specimens(id),
  CONSTRAINT fk_lab_results_enterer FOREIGN KEY (entered_by)
    REFERENCES users(id),
  CONSTRAINT fk_lab_results_validator FOREIGN KEY (validated_by)
    REFERENCES users(id)
) ENGINE=InnoDB;

CREATE TABLE lab_result_amendments (
  id BIGINT UNSIGNED AUTO_INCREMENT PRIMARY KEY,
  lab_result_id BIGINT UNSIGNED NOT NULL,
  amendment_reason VARCHAR(500) NOT NULL,
  previous_value JSON NOT NULL,
  corrected_value JSON NOT NULL,
  amended_by BIGINT UNSIGNED NOT NULL,
  amended_at DATETIME(3) NOT NULL DEFAULT CURRENT_TIMESTAMP(3),
  CONSTRAINT fk_lab_amendments_result FOREIGN KEY (lab_result_id)
    REFERENCES lab_results(id),
  CONSTRAINT fk_lab_amendments_user FOREIGN KEY (amended_by)
    REFERENCES users(id)
) ENGINE=InnoDB;

-- =========================================================
-- G. PHARMACY AND INVENTORY
-- =========================================================

CREATE TABLE medications (
  id BIGINT UNSIGNED AUTO_INCREMENT PRIMARY KEY,
  organisation_id BIGINT UNSIGNED NOT NULL,
  medication_code VARCHAR(40) NOT NULL,
  generic_name VARCHAR(160) NOT NULL,
  brand_name VARCHAR(160) NULL,
  strength VARCHAR(80) NULL,
  dosage_form VARCHAR(80) NULL,
  base_unit VARCHAR(30) NOT NULL,
  status VARCHAR(20) NOT NULL DEFAULT 'ACTIVE',
  UNIQUE KEY uq_medications_org_code (organisation_id, medication_code),
  UNIQUE KEY uq_medications_id_org (id, organisation_id),
  CONSTRAINT fk_medications_org FOREIGN KEY (organisation_id)
    REFERENCES organisations(id)
) ENGINE=InnoDB;

CREATE TABLE facility_medications (
  id BIGINT UNSIGNED AUTO_INCREMENT PRIMARY KEY,
  organisation_id BIGINT UNSIGNED NOT NULL,
  facility_id BIGINT UNSIGNED NOT NULL,
  medication_id BIGINT UNSIGNED NOT NULL,
  enabled TINYINT(1) NOT NULL DEFAULT 1,
  local_reorder_level DECIMAL(13,3) NULL,
  UNIQUE KEY uq_facility_medication (facility_id, medication_id),
  CONSTRAINT fk_facility_med_facility FOREIGN KEY
    (facility_id, organisation_id)
    REFERENCES facilities(id, organisation_id),
  CONSTRAINT fk_facility_medication_org FOREIGN KEY
    (medication_id, organisation_id)
    REFERENCES medications(id, organisation_id)
) ENGINE=InnoDB;

CREATE TABLE prescriptions (
  id BIGINT UNSIGNED AUTO_INCREMENT PRIMARY KEY,
  organisation_id BIGINT UNSIGNED NOT NULL,
  facility_id BIGINT UNSIGNED NOT NULL,
  encounter_id BIGINT UNSIGNED NOT NULL,
  prescription_number VARCHAR(40) NOT NULL,
  prescribed_by BIGINT UNSIGNED NOT NULL,
  prescribed_at DATETIME(3) NOT NULL DEFAULT CURRENT_TIMESTAMP(3),
  status VARCHAR(30) NOT NULL DEFAULT 'ACTIVE',
  UNIQUE KEY uq_prescriptions_facility_number (facility_id, prescription_number),
  KEY idx_prescriptions_facility_status (facility_id, status, prescribed_at),
  CONSTRAINT fk_prescriptions_facility_org FOREIGN KEY
    (facility_id, organisation_id)
    REFERENCES facilities(id, organisation_id),
  CONSTRAINT fk_prescriptions_encounter FOREIGN KEY (encounter_id)
    REFERENCES encounters(id),
  CONSTRAINT fk_prescriptions_prescriber FOREIGN KEY (prescribed_by)
    REFERENCES users(id)
) ENGINE=InnoDB;

CREATE TABLE prescription_items (
  id BIGINT UNSIGNED AUTO_INCREMENT PRIMARY KEY,
  prescription_id BIGINT UNSIGNED NOT NULL,
  medication_id BIGINT UNSIGNED NOT NULL,
  dose VARCHAR(100) NOT NULL,
  route VARCHAR(50) NULL,
  frequency VARCHAR(100) NOT NULL,
  duration VARCHAR(100) NULL,
  quantity DECIMAL(13,3) NOT NULL,
  instructions VARCHAR(500) NULL,
  status VARCHAR(20) NOT NULL DEFAULT 'ACTIVE',
  CONSTRAINT fk_prescription_items_prescription FOREIGN KEY (prescription_id)
    REFERENCES prescriptions(id),
  CONSTRAINT fk_prescription_items_medication FOREIGN KEY (medication_id)
    REFERENCES medications(id)
) ENGINE=InnoDB;

CREATE TABLE inventory_locations (
  id BIGINT UNSIGNED AUTO_INCREMENT PRIMARY KEY,
  organisation_id BIGINT UNSIGNED NOT NULL,
  facility_id BIGINT UNSIGNED NOT NULL,
  location_code VARCHAR(30) NOT NULL,
  location_name VARCHAR(120) NOT NULL,
  status VARCHAR(20) NOT NULL DEFAULT 'ACTIVE',
  UNIQUE KEY uq_inventory_location_code (facility_id, location_code),
  UNIQUE KEY uq_inventory_location_id_facility_org
    (id, facility_id, organisation_id),
  CONSTRAINT fk_inventory_locations_facility FOREIGN KEY
    (facility_id, organisation_id)
    REFERENCES facilities(id, organisation_id)
) ENGINE=InnoDB;

CREATE TABLE inventory_batches (
  id BIGINT UNSIGNED AUTO_INCREMENT PRIMARY KEY,
  organisation_id BIGINT UNSIGNED NOT NULL,
  facility_id BIGINT UNSIGNED NOT NULL,
  inventory_location_id BIGINT UNSIGNED NOT NULL,
  medication_id BIGINT UNSIGNED NOT NULL,
  batch_number VARCHAR(80) NOT NULL,
  expiry_date DATE NULL,
  unit_cost DECIMAL(13,2) NULL,
  received_at DATETIME(3) NULL,
  status VARCHAR(20) NOT NULL DEFAULT 'ACTIVE',
  UNIQUE KEY uq_inventory_batch
    (inventory_location_id, medication_id, batch_number),
  UNIQUE KEY uq_inventory_batch_id_scope
    (id, facility_id, organisation_id),
  CONSTRAINT fk_inventory_batch_location FOREIGN KEY
    (inventory_location_id, facility_id, organisation_id)
    REFERENCES inventory_locations(id, facility_id, organisation_id),
  CONSTRAINT fk_inventory_batch_medication FOREIGN KEY
    (medication_id, organisation_id)
    REFERENCES medications(id, organisation_id)
) ENGINE=InnoDB;

CREATE TABLE stock_movements (
  id BIGINT UNSIGNED AUTO_INCREMENT PRIMARY KEY,
  organisation_id BIGINT UNSIGNED NOT NULL,
  facility_id BIGINT UNSIGNED NOT NULL,
  inventory_batch_id BIGINT UNSIGNED NOT NULL,
  movement_type VARCHAR(30) NOT NULL,
  quantity_delta DECIMAL(13,3) NOT NULL,
  reference_type VARCHAR(40) NULL,
  reference_id BIGINT UNSIGNED NULL,
  reason VARCHAR(500) NULL,
  performed_by BIGINT UNSIGNED NOT NULL,
  occurred_at DATETIME(3) NOT NULL DEFAULT CURRENT_TIMESTAMP(3),
  KEY idx_stock_movements_batch_date (inventory_batch_id, occurred_at),
  KEY idx_stock_movements_facility_date (facility_id, occurred_at),
  CONSTRAINT fk_stock_movements_batch_scope FOREIGN KEY
    (inventory_batch_id, facility_id, organisation_id)
    REFERENCES inventory_batches(id, facility_id, organisation_id),
  CONSTRAINT fk_stock_movements_user FOREIGN KEY (performed_by)
    REFERENCES users(id)
) ENGINE=InnoDB;

CREATE TABLE dispensations (
  id BIGINT UNSIGNED AUTO_INCREMENT PRIMARY KEY,
  organisation_id BIGINT UNSIGNED NOT NULL,
  facility_id BIGINT UNSIGNED NOT NULL,
  prescription_id BIGINT UNSIGNED NOT NULL,
  dispensation_number VARCHAR(40) NOT NULL,
  dispensed_by BIGINT UNSIGNED NOT NULL,
  dispensed_at DATETIME(3) NOT NULL DEFAULT CURRENT_TIMESTAMP(3),
  status VARCHAR(20) NOT NULL DEFAULT 'COMPLETED',
  UNIQUE KEY uq_dispensation_number (facility_id, dispensation_number),
  CONSTRAINT fk_dispensations_facility FOREIGN KEY
    (facility_id, organisation_id)
    REFERENCES facilities(id, organisation_id),
  CONSTRAINT fk_dispensations_prescription FOREIGN KEY (prescription_id)
    REFERENCES prescriptions(id),
  CONSTRAINT fk_dispensations_user FOREIGN KEY (dispensed_by)
    REFERENCES users(id)
) ENGINE=InnoDB;

CREATE TABLE dispensation_items (
  id BIGINT UNSIGNED AUTO_INCREMENT PRIMARY KEY,
  dispensation_id BIGINT UNSIGNED NOT NULL,
  prescription_item_id BIGINT UNSIGNED NOT NULL,
  inventory_batch_id BIGINT UNSIGNED NOT NULL,
  quantity_dispensed DECIMAL(13,3) NOT NULL,
  unit_price DECIMAL(13,2) NULL,
  CONSTRAINT fk_dispensation_items_dispensation FOREIGN KEY (dispensation_id)
    REFERENCES dispensations(id),
  CONSTRAINT fk_dispensation_items_prescription_item FOREIGN KEY
    (prescription_item_id) REFERENCES prescription_items(id),
  CONSTRAINT fk_dispensation_items_batch FOREIGN KEY (inventory_batch_id)
    REFERENCES inventory_batches(id)
) ENGINE=InnoDB;

-- =========================================================
-- H. SERVICE CATALOGUE, TARIFFS AND BILLING
-- =========================================================

CREATE TABLE service_catalogue (
  id BIGINT UNSIGNED AUTO_INCREMENT PRIMARY KEY,
  organisation_id BIGINT UNSIGNED NOT NULL,
  service_code VARCHAR(40) NOT NULL,
  service_name VARCHAR(180) NOT NULL,
  description VARCHAR(500) NULL,
  service_category VARCHAR(60) NOT NULL,
  status VARCHAR(20) NOT NULL DEFAULT 'ACTIVE',
  UNIQUE KEY uq_service_catalogue_org_code (organisation_id, service_code),
  UNIQUE KEY uq_service_catalogue_id_org (id, organisation_id),
  CONSTRAINT fk_service_catalogue_org FOREIGN KEY (organisation_id)
    REFERENCES organisations(id)
) ENGINE=InnoDB;

CREATE TABLE facility_services (
  id BIGINT UNSIGNED AUTO_INCREMENT PRIMARY KEY,
  organisation_id BIGINT UNSIGNED NOT NULL,
  facility_id BIGINT UNSIGNED NOT NULL,
  service_id BIGINT UNSIGNED NOT NULL,
  enabled TINYINT(1) NOT NULL DEFAULT 1,
  local_service_name VARCHAR(180) NULL,
  UNIQUE KEY uq_facility_service (facility_id, service_id),
  CONSTRAINT fk_facility_services_facility FOREIGN KEY
    (facility_id, organisation_id)
    REFERENCES facilities(id, organisation_id),
  CONSTRAINT fk_facility_services_service FOREIGN KEY
    (service_id, organisation_id)
    REFERENCES service_catalogue(id, organisation_id)
) ENGINE=InnoDB;

CREATE TABLE tariffs (
  id BIGINT UNSIGNED AUTO_INCREMENT PRIMARY KEY,
  organisation_id BIGINT UNSIGNED NOT NULL,
  facility_id BIGINT UNSIGNED NULL,
  service_id BIGINT UNSIGNED NOT NULL,
  tariff_code VARCHAR(40) NOT NULL,
  amount DECIMAL(13,2) NOT NULL,
  currency_code CHAR(3) NOT NULL DEFAULT 'USD',
  effective_from DATE NOT NULL,
  effective_to DATE NULL,
  status VARCHAR(20) NOT NULL DEFAULT 'ACTIVE',
  KEY idx_tariffs_service_dates (service_id, effective_from, effective_to),
  CONSTRAINT fk_tariffs_org FOREIGN KEY (organisation_id)
    REFERENCES organisations(id),
  CONSTRAINT fk_tariffs_service_org FOREIGN KEY
    (service_id, organisation_id)
    REFERENCES service_catalogue(id, organisation_id),
  CONSTRAINT fk_tariffs_facility_org FOREIGN KEY
    (facility_id, organisation_id)
    REFERENCES facilities(id, organisation_id)
) ENGINE=InnoDB;

CREATE TABLE invoices (
  id BIGINT UNSIGNED AUTO_INCREMENT PRIMARY KEY,
  organisation_id BIGINT UNSIGNED NOT NULL,
  facility_id BIGINT UNSIGNED NOT NULL,
  patient_id BIGINT UNSIGNED NOT NULL,
  encounter_id BIGINT UNSIGNED NULL,
  invoice_number VARCHAR(40) NOT NULL,
  invoice_date DATETIME(3) NOT NULL,
  due_date DATE NULL,
  currency_code CHAR(3) NOT NULL DEFAULT 'USD',
  subtotal DECIMAL(13,2) NOT NULL DEFAULT 0,
  discount_total DECIMAL(13,2) NOT NULL DEFAULT 0,
  tax_total DECIMAL(13,2) NOT NULL DEFAULT 0,
  total_amount DECIMAL(13,2) NOT NULL DEFAULT 0,
  status VARCHAR(30) NOT NULL DEFAULT 'DRAFT',
  created_by BIGINT UNSIGNED NOT NULL,
  created_at DATETIME(3) NOT NULL DEFAULT CURRENT_TIMESTAMP(3),
  UNIQUE KEY uq_invoices_facility_number (facility_id, invoice_number),
  KEY idx_invoices_patient_date (patient_id, invoice_date),
  KEY idx_invoices_facility_status (facility_id, status, invoice_date),
  CONSTRAINT fk_invoices_facility_org FOREIGN KEY
    (facility_id, organisation_id)
    REFERENCES facilities(id, organisation_id),
  CONSTRAINT fk_invoices_patient_org FOREIGN KEY
    (patient_id, organisation_id)
    REFERENCES patients(id, organisation_id),
  CONSTRAINT fk_invoices_encounter FOREIGN KEY (encounter_id)
    REFERENCES encounters(id),
  CONSTRAINT fk_invoices_creator FOREIGN KEY (created_by)
    REFERENCES users(id)
) ENGINE=InnoDB;

CREATE TABLE invoice_items (
  id BIGINT UNSIGNED AUTO_INCREMENT PRIMARY KEY,
  invoice_id BIGINT UNSIGNED NOT NULL,
  service_id BIGINT UNSIGNED NULL,
  description VARCHAR(255) NOT NULL,
  quantity DECIMAL(13,3) NOT NULL DEFAULT 1,
  unit_price DECIMAL(13,2) NOT NULL,
  discount_amount DECIMAL(13,2) NOT NULL DEFAULT 0,
  tax_amount DECIMAL(13,2) NOT NULL DEFAULT 0,
  line_total DECIMAL(13,2) NOT NULL,
  CONSTRAINT fk_invoice_items_invoice FOREIGN KEY (invoice_id)
    REFERENCES invoices(id),
  CONSTRAINT fk_invoice_items_service FOREIGN KEY (service_id)
    REFERENCES service_catalogue(id)
) ENGINE=InnoDB;

CREATE TABLE payments (
  id BIGINT UNSIGNED AUTO_INCREMENT PRIMARY KEY,
  organisation_id BIGINT UNSIGNED NOT NULL,
  facility_id BIGINT UNSIGNED NOT NULL,
  patient_id BIGINT UNSIGNED NOT NULL,
  payment_number VARCHAR(40) NOT NULL,
  payment_method VARCHAR(40) NOT NULL,
  amount DECIMAL(13,2) NOT NULL,
  currency_code CHAR(3) NOT NULL DEFAULT 'USD',
  external_reference VARCHAR(120) NULL,
  status VARCHAR(30) NOT NULL DEFAULT 'RECORDED',
  received_by BIGINT UNSIGNED NOT NULL,
  received_at DATETIME(3) NOT NULL DEFAULT CURRENT_TIMESTAMP(3),
  UNIQUE KEY uq_payments_facility_number (facility_id, payment_number),
  KEY idx_payments_patient_date (patient_id, received_at),
  CONSTRAINT fk_payments_facility_org FOREIGN KEY
    (facility_id, organisation_id)
    REFERENCES facilities(id, organisation_id),
  CONSTRAINT fk_payments_patient_org FOREIGN KEY
    (patient_id, organisation_id)
    REFERENCES patients(id, organisation_id),
  CONSTRAINT fk_payments_receiver FOREIGN KEY (received_by)
    REFERENCES users(id)
) ENGINE=InnoDB;

CREATE TABLE payment_allocations (
  id BIGINT UNSIGNED AUTO_INCREMENT PRIMARY KEY,
  payment_id BIGINT UNSIGNED NOT NULL,
  invoice_id BIGINT UNSIGNED NOT NULL,
  allocated_amount DECIMAL(13,2) NOT NULL,
  allocated_at DATETIME(3) NOT NULL DEFAULT CURRENT_TIMESTAMP(3),
  allocated_by BIGINT UNSIGNED NOT NULL,
  KEY idx_payment_allocations_invoice (invoice_id),
  CONSTRAINT fk_payment_allocations_payment FOREIGN KEY (payment_id)
    REFERENCES payments(id),
  CONSTRAINT fk_payment_allocations_invoice FOREIGN KEY (invoice_id)
    REFERENCES invoices(id),
  CONSTRAINT fk_payment_allocations_user FOREIGN KEY (allocated_by)
    REFERENCES users(id)
) ENGINE=InnoDB;

CREATE TABLE financial_adjustments (
  id BIGINT UNSIGNED AUTO_INCREMENT PRIMARY KEY,
  organisation_id BIGINT UNSIGNED NOT NULL,
  facility_id BIGINT UNSIGNED NOT NULL,
  invoice_id BIGINT UNSIGNED NULL,
  payment_id BIGINT UNSIGNED NULL,
  adjustment_type VARCHAR(40) NOT NULL,
  amount DECIMAL(13,2) NOT NULL,
  reason VARCHAR(500) NOT NULL,
  authorised_by BIGINT UNSIGNED NOT NULL,
  created_by BIGINT UNSIGNED NOT NULL,
  created_at DATETIME(3) NOT NULL DEFAULT CURRENT_TIMESTAMP(3),
  CONSTRAINT fk_fin_adjust_facility FOREIGN KEY
    (facility_id, organisation_id)
    REFERENCES facilities(id, organisation_id),
  CONSTRAINT fk_fin_adjust_invoice FOREIGN KEY (invoice_id)
    REFERENCES invoices(id),
  CONSTRAINT fk_fin_adjust_payment FOREIGN KEY (payment_id)
    REFERENCES payments(id),
  CONSTRAINT fk_fin_adjust_authoriser FOREIGN KEY (authorised_by)
    REFERENCES users(id),
  CONSTRAINT fk_fin_adjust_creator FOREIGN KEY (created_by)
    REFERENCES users(id)
) ENGINE=InnoDB;

-- =========================================================
-- I. REFERRALS AND TRANSFERS
-- =========================================================

CREATE TABLE referrals (
  id BIGINT UNSIGNED AUTO_INCREMENT PRIMARY KEY,
  organisation_id BIGINT UNSIGNED NOT NULL,
  patient_id BIGINT UNSIGNED NOT NULL,
  source_facility_id BIGINT UNSIGNED NOT NULL,
  destination_facility_id BIGINT UNSIGNED NOT NULL,
  source_encounter_id BIGINT UNSIGNED NULL,
  referral_number VARCHAR(40) NOT NULL,
  referral_reason TEXT NOT NULL,
  requested_service VARCHAR(180) NULL,
  urgency VARCHAR(20) NOT NULL DEFAULT 'ROUTINE',
  status VARCHAR(30) NOT NULL DEFAULT 'REQUESTED',
  requested_by BIGINT UNSIGNED NOT NULL,
  requested_at DATETIME(3) NOT NULL DEFAULT CURRENT_TIMESTAMP(3),
  accepted_by BIGINT UNSIGNED NULL,
  accepted_at DATETIME(3) NULL,
  completed_at DATETIME(3) NULL,
  UNIQUE KEY uq_referrals_org_number (organisation_id, referral_number),
  KEY idx_referrals_destination_status
    (destination_facility_id, status, requested_at),
  CONSTRAINT fk_referrals_patient_org FOREIGN KEY
    (patient_id, organisation_id)
    REFERENCES patients(id, organisation_id),
  CONSTRAINT fk_referrals_source FOREIGN KEY
    (source_facility_id, organisation_id)
    REFERENCES facilities(id, organisation_id),
  CONSTRAINT fk_referrals_destination FOREIGN KEY
    (destination_facility_id, organisation_id)
    REFERENCES facilities(id, organisation_id),
  CONSTRAINT fk_referrals_encounter FOREIGN KEY (source_encounter_id)
    REFERENCES encounters(id),
  CONSTRAINT fk_referrals_requester FOREIGN KEY (requested_by)
    REFERENCES users(id),
  CONSTRAINT fk_referrals_accepter FOREIGN KEY (accepted_by)
    REFERENCES users(id),
  CONSTRAINT chk_referrals_different_facilities
    CHECK (source_facility_id <> destination_facility_id)
) ENGINE=InnoDB;

CREATE TABLE referral_events (
  id BIGINT UNSIGNED AUTO_INCREMENT PRIMARY KEY,
  referral_id BIGINT UNSIGNED NOT NULL,
  event_type VARCHAR(40) NOT NULL,
  from_status VARCHAR(30) NULL,
  to_status VARCHAR(30) NOT NULL,
  event_notes VARCHAR(1000) NULL,
  performed_by BIGINT UNSIGNED NOT NULL,
  occurred_at DATETIME(3) NOT NULL DEFAULT CURRENT_TIMESTAMP(3),
  KEY idx_referral_events_date (referral_id, occurred_at),
  CONSTRAINT fk_referral_events_referral FOREIGN KEY (referral_id)
    REFERENCES referrals(id),
  CONSTRAINT fk_referral_events_user FOREIGN KEY (performed_by)
    REFERENCES users(id)
) ENGINE=InnoDB;

CREATE TABLE patient_transfers (
  id BIGINT UNSIGNED AUTO_INCREMENT PRIMARY KEY,
  organisation_id BIGINT UNSIGNED NOT NULL,
  patient_id BIGINT UNSIGNED NOT NULL,
  source_facility_id BIGINT UNSIGNED NOT NULL,
  destination_facility_id BIGINT UNSIGNED NOT NULL,
  source_encounter_id BIGINT UNSIGNED NULL,
  transfer_number VARCHAR(40) NOT NULL,
  transfer_reason TEXT NOT NULL,
  clinical_condition_summary TEXT NULL,
  status VARCHAR(30) NOT NULL DEFAULT 'DRAFT',
  requested_by BIGINT UNSIGNED NOT NULL,
  requested_at DATETIME(3) NULL,
  accepted_by BIGINT UNSIGNED NULL,
  accepted_at DATETIME(3) NULL,
  departed_at DATETIME(3) NULL,
  received_by BIGINT UNSIGNED NULL,
  received_at DATETIME(3) NULL,
  completed_at DATETIME(3) NULL,
  UNIQUE KEY uq_transfers_org_number (organisation_id, transfer_number),
  KEY idx_transfers_destination_status
    (destination_facility_id, status, requested_at),
  CONSTRAINT fk_transfers_patient_org FOREIGN KEY
    (patient_id, organisation_id)
    REFERENCES patients(id, organisation_id),
  CONSTRAINT fk_transfers_source FOREIGN KEY
    (source_facility_id, organisation_id)
    REFERENCES facilities(id, organisation_id),
  CONSTRAINT fk_transfers_destination FOREIGN KEY
    (destination_facility_id, organisation_id)
    REFERENCES facilities(id, organisation_id),
  CONSTRAINT fk_transfers_encounter FOREIGN KEY (source_encounter_id)
    REFERENCES encounters(id),
  CONSTRAINT fk_transfers_requester FOREIGN KEY (requested_by)
    REFERENCES users(id),
  CONSTRAINT fk_transfers_accepter FOREIGN KEY (accepted_by)
    REFERENCES users(id),
  CONSTRAINT fk_transfers_receiver FOREIGN KEY (received_by)
    REFERENCES users(id),
  CONSTRAINT chk_transfers_different_facilities
    CHECK (source_facility_id <> destination_facility_id)
) ENGINE=InnoDB;

CREATE TABLE transfer_events (
  id BIGINT UNSIGNED AUTO_INCREMENT PRIMARY KEY,
  patient_transfer_id BIGINT UNSIGNED NOT NULL,
  event_type VARCHAR(40) NOT NULL,
  from_status VARCHAR(30) NULL,
  to_status VARCHAR(30) NOT NULL,
  event_notes VARCHAR(1000) NULL,
  performed_by BIGINT UNSIGNED NOT NULL,
  occurred_at DATETIME(3) NOT NULL DEFAULT CURRENT_TIMESTAMP(3),
  KEY idx_transfer_events_date (patient_transfer_id, occurred_at),
  CONSTRAINT fk_transfer_events_transfer FOREIGN KEY (patient_transfer_id)
    REFERENCES patient_transfers(id),
  CONSTRAINT fk_transfer_events_user FOREIGN KEY (performed_by)
    REFERENCES users(id)
) ENGINE=InnoDB;

CREATE TABLE clinical_handover_records (
  id BIGINT UNSIGNED AUTO_INCREMENT PRIMARY KEY,
  patient_transfer_id BIGINT UNSIGNED NOT NULL,
  handover_type VARCHAR(40) NOT NULL,
  clinical_summary LONGTEXT NOT NULL,
  medication_summary TEXT NULL,
  outstanding_care TEXT NULL,
  prepared_by BIGINT UNSIGNED NOT NULL,
  prepared_at DATETIME(3) NOT NULL DEFAULT CURRENT_TIMESTAMP(3),
  acknowledged_by BIGINT UNSIGNED NULL,
  acknowledged_at DATETIME(3) NULL,
  CONSTRAINT fk_handover_transfer FOREIGN KEY (patient_transfer_id)
    REFERENCES patient_transfers(id),
  CONSTRAINT fk_handover_preparer FOREIGN KEY (prepared_by)
    REFERENCES users(id),
  CONSTRAINT fk_handover_acknowledger FOREIGN KEY (acknowledged_by)
    REFERENCES users(id)
) ENGINE=InnoDB;

-- =========================================================
-- J. AUDIT AND SYSTEM CONFIGURATION
-- =========================================================

CREATE TABLE audit_logs (
  id BIGINT UNSIGNED AUTO_INCREMENT PRIMARY KEY,
  organisation_id BIGINT UNSIGNED NOT NULL,
  facility_id BIGINT UNSIGNED NULL,
  user_id BIGINT UNSIGNED NULL,
  action VARCHAR(80) NOT NULL,
  entity_type VARCHAR(80) NOT NULL,
  entity_id BIGINT UNSIGNED NULL,
  description VARCHAR(500) NULL,
  before_data JSON NULL,
  after_data JSON NULL,
  ip_address VARCHAR(45) NULL,
  occurred_at DATETIME(3) NOT NULL DEFAULT CURRENT_TIMESTAMP(3),
  KEY idx_audit_org_date (organisation_id, occurred_at),
  KEY idx_audit_facility_date (facility_id, occurred_at),
  KEY idx_audit_entity (entity_type, entity_id),
  KEY idx_audit_user_date (user_id, occurred_at),
  CONSTRAINT fk_audit_org FOREIGN KEY (organisation_id)
    REFERENCES organisations(id),
  CONSTRAINT fk_audit_facility FOREIGN KEY (facility_id)
    REFERENCES facilities(id),
  CONSTRAINT fk_audit_user FOREIGN KEY (user_id) REFERENCES users(id)
) ENGINE=InnoDB;

CREATE TABLE patient_access_logs (
  id BIGINT UNSIGNED AUTO_INCREMENT PRIMARY KEY,
  organisation_id BIGINT UNSIGNED NOT NULL,
  facility_id BIGINT UNSIGNED NULL,
  patient_id BIGINT UNSIGNED NOT NULL,
  user_id BIGINT UNSIGNED NOT NULL,
  access_type VARCHAR(40) NOT NULL,
  access_reason VARCHAR(255) NULL,
  accessed_at DATETIME(3) NOT NULL DEFAULT CURRENT_TIMESTAMP(3),
  KEY idx_patient_access_patient (patient_id, accessed_at),
  KEY idx_patient_access_user (user_id, accessed_at),
  KEY idx_patient_access_facility (facility_id, accessed_at),
  CONSTRAINT fk_patient_access_org FOREIGN KEY (organisation_id)
    REFERENCES organisations(id),
  CONSTRAINT fk_patient_access_facility FOREIGN KEY (facility_id)
    REFERENCES facilities(id),
  CONSTRAINT fk_patient_access_patient FOREIGN KEY (patient_id)
    REFERENCES patients(id),
  CONSTRAINT fk_patient_access_user FOREIGN KEY (user_id)
    REFERENCES users(id)
) ENGINE=InnoDB;

CREATE TABLE system_settings (
  id BIGINT UNSIGNED AUTO_INCREMENT PRIMARY KEY,
  organisation_id BIGINT UNSIGNED NOT NULL,
  setting_key VARCHAR(100) NOT NULL,
  setting_value JSON NOT NULL,
  updated_by BIGINT UNSIGNED NULL,
  updated_at DATETIME(3) NOT NULL DEFAULT CURRENT_TIMESTAMP(3),
  UNIQUE KEY uq_system_settings_key (organisation_id, setting_key),
  CONSTRAINT fk_system_settings_org FOREIGN KEY (organisation_id)
    REFERENCES organisations(id),
  CONSTRAINT fk_system_settings_user FOREIGN KEY (updated_by)
    REFERENCES users(id)
) ENGINE=InnoDB;

CREATE TABLE catalogue_change_history (
  id BIGINT UNSIGNED AUTO_INCREMENT PRIMARY KEY,
  organisation_id BIGINT UNSIGNED NOT NULL,
  catalogue_type VARCHAR(50) NOT NULL,
  catalogue_record_id BIGINT UNSIGNED NOT NULL,
  change_type VARCHAR(30) NOT NULL,
  previous_data JSON NULL,
  new_data JSON NULL,
  changed_by BIGINT UNSIGNED NOT NULL,
  changed_at DATETIME(3) NOT NULL DEFAULT CURRENT_TIMESTAMP(3),
  KEY idx_catalogue_history_record
    (catalogue_type, catalogue_record_id, changed_at),
  CONSTRAINT fk_catalogue_history_org FOREIGN KEY (organisation_id)
    REFERENCES organisations(id),
  CONSTRAINT fk_catalogue_history_user FOREIGN KEY (changed_by)
    REFERENCES users(id)
) ENGINE=InnoDB;
```

---

## 4. Data dictionary

The dictionary below describes the purpose and interpretation of each table and its columns. PK = primary key; FK = foreign key; UQ = unique constraint; NN = NOT NULL.

### 4.1 Organisation and facility tables

#### `organisations`
| Column | Type | Key | Meaning |
|---|---|---|---|
| `id` | BIGINT UNSIGNED | PK | Internal organisation ID |
| `organisation_code` | VARCHAR(30) | UQ | Stable network code |
| `name` | VARCHAR(180) | NN | Display name |
| `legal_name` | VARCHAR(180) | | Registered/legal name |
| `status` | VARCHAR(20) | NN | ACTIVE, INACTIVE |
| `created_at` | DATETIME(3) | NN | Creation timestamp UTC |
| `updated_at` | DATETIME(3) | | Last update timestamp |

#### `facilities`
| Column | Type | Key | Meaning |
|---|---|---|---|
| `id` | BIGINT UNSIGNED | PK | Facility ID |
| `organisation_id` | BIGINT UNSIGNED | FK | Owning network |
| `facility_code` | VARCHAR(30) | UQ within org | Facility business code |
| `name` | VARCHAR(180) | NN | Facility name |
| `facility_type` | VARCHAR(30) | NN | HOSPITAL, CLINIC, MEDICAL_CENTRE |
| `address_line_1` / `address_line_2` | VARCHAR(180) | | Address |
| `city` / `province` | VARCHAR(100) | | Location |
| `country_code` | CHAR(2) | | ISO country code |
| `telephone` / `email` | VARCHAR(40/180) | | Contact details |
| `status` | VARCHAR(20) | NN | ACTIVE, INACTIVE |
| `created_at` / `updated_at` | DATETIME(3) | | Audit timestamps |

#### `departments`
| Column | Type | Key | Meaning |
|---|---|---|---|
| `id` | BIGINT UNSIGNED | PK | Department ID |
| `organisation_id` | BIGINT UNSIGNED | FK | Network |
| `facility_id` | BIGINT UNSIGNED | FK | Parent facility |
| `department_code` | VARCHAR(30) | UQ per facility | Department code |
| `name` | VARCHAR(120) | NN | Department name |
| `status` | VARCHAR(20) | NN | Operational status |
| `created_at` | DATETIME(3) | | Creation timestamp |

#### `service_units`
| Column | Type | Key | Meaning |
|---|---|---|---|
| `id` | BIGINT UNSIGNED | PK | Service unit ID |
| `organisation_id` | BIGINT UNSIGNED | | Network |
| `facility_id` | BIGINT UNSIGNED | | Facility |
| `department_id` | BIGINT UNSIGNED | FK | Parent department |
| `unit_code` | VARCHAR(30) | UQ per department | Unit code |
| `name` | VARCHAR(120) | NN | Unit name |
| `status` | VARCHAR(20) | NN | Operational status |
| `created_at` | DATETIME(3) | | Creation timestamp |

#### `facility_settings`
| Column | Type | Key | Meaning |
|---|---|---|---|
| `id` | BIGINT UNSIGNED | PK | Setting row |
| `organisation_id` / `facility_id` | BIGINT UNSIGNED | FK | Scope |
| `setting_key` | VARCHAR(100) | UQ per facility | Setting name |
| `setting_value` | JSON | NN | Structured setting value |
| `updated_by` | BIGINT UNSIGNED | FK | User making change |
| `updated_at` | DATETIME(3) | NN | Change timestamp |

#### `facility_module_settings`
| Column | Type | Key | Meaning |
|---|---|---|---|
| `id` | BIGINT UNSIGNED | PK | Configuration row |
| `organisation_id` / `facility_id` | BIGINT UNSIGNED | FK | Scope |
| `module_code` | VARCHAR(50) | UQ per facility | Module identifier |
| `enabled` | TINYINT(1) | NN | Whether facility uses module |
| `configuration` | JSON | | Module-specific settings |
| `updated_at` | DATETIME(3) | NN | Last change |

### 4.2 Identity and access tables

#### `users`
| Column | Type | Key | Meaning |
|---|---|---|---|
| `id` | BIGINT UNSIGNED | PK | User ID |
| `organisation_id` | BIGINT UNSIGNED | FK | User's organisation |
| `username` | VARCHAR(80) | UQ per org | Login name |
| `email` | VARCHAR(180) | UQ per org | Email |
| `password_hash` | VARCHAR(255) | NN | One-way password hash |
| `first_name` / `last_name` | VARCHAR(100) | NN | User name |
| `telephone` | VARCHAR(40) | | Contact number |
| `status` | VARCHAR(20) | NN | ACTIVE, SUSPENDED, INACTIVE |
| `failed_login_count` | INT UNSIGNED | NN | Failed login counter |
| `locked_until` | DATETIME(3) | | Temporary lockout end |
| `last_login_at` | DATETIME(3) | | Last successful login |
| `created_at` / `updated_at` | DATETIME(3) | | Audit timestamps |

#### `roles`
| Column | Type | Key | Meaning |
|---|---|---|---|
| `id` | BIGINT UNSIGNED | PK | Role ID |
| `organisation_id` | BIGINT UNSIGNED | FK | Network |
| `role_code` | VARCHAR(50) | UQ per org | Stable role code |
| `role_name` | VARCHAR(100) | NN | Display name |
| `description` | VARCHAR(255) | | Role description |
| `is_system_role` | TINYINT(1) | NN | Protected built-in role |
| `status` | VARCHAR(20) | NN | ACTIVE, INACTIVE |

#### `permissions`
| Column | Type | Key | Meaning |
|---|---|---|---|
| `id` | BIGINT UNSIGNED | PK | Permission ID |
| `permission_code` | VARCHAR(120) | UQ | MODULE.RESOURCE.ACTION |
| `module_name` | VARCHAR(60) | NN | Module |
| `resource_name` | VARCHAR(60) | NN | Resource |
| `action_name` | VARCHAR(60) | NN | Action |
| `description` | VARCHAR(255) | | Meaning |

#### `role_permissions`
| Column | Type | Key | Meaning |
|---|---|---|---|
| `role_id` | BIGINT UNSIGNED | PK/FK | Role |
| `permission_id` | BIGINT UNSIGNED | PK/FK | Granted permission |
| `granted_at` | DATETIME(3) | NN | Grant timestamp |

#### `user_role_assignments`
| Column | Type | Key | Meaning |
|---|---|---|---|
| `id` | BIGINT UNSIGNED | PK | Assignment ID |
| `organisation_id` | BIGINT UNSIGNED | FK | Assignment network |
| `user_id` | BIGINT UNSIGNED | FK | Assigned user |
| `role_id` | BIGINT UNSIGNED | FK | Assigned role |
| `facility_id` | BIGINT UNSIGNED | FK, nullable | NULL means network-scoped role |
| `assigned_by` | BIGINT UNSIGNED | FK | Assigning user |
| `assigned_at` | DATETIME(3) | NN | Assignment timestamp |
| `revoked_by` | BIGINT UNSIGNED | FK | Revoking user |
| `revoked_at` | DATETIME(3) | | Revocation timestamp |

#### `user_facility_assignments`
| Column | Type | Key | Meaning |
|---|---|---|---|
| `id` | BIGINT UNSIGNED | PK | Assignment ID |
| `organisation_id` | BIGINT UNSIGNED | FK | Network |
| `user_id` | BIGINT UNSIGNED | FK | User |
| `facility_id` | BIGINT UNSIGNED | FK | Permitted facility |
| `assigned_by` | BIGINT UNSIGNED | FK | Assigning user |
| `assigned_at` | DATETIME(3) | NN | Assignment time |
| `revoked_at` | DATETIME(3) | | Revocation time |

#### `user_department_assignments`
| Column | Type | Key | Meaning |
|---|---|---|---|
| `id` | BIGINT UNSIGNED | PK | Assignment ID |
| `organisation_id` / `facility_id` | BIGINT UNSIGNED | FK | Scope |
| `user_id` | BIGINT UNSIGNED | FK | User |
| `department_id` | BIGINT UNSIGNED | FK | Permitted department |
| `assigned_by` | BIGINT UNSIGNED | FK | Assigning user |
| `assigned_at` | DATETIME(3) | NN | Assignment time |
| `revoked_at` | DATETIME(3) | | Revocation time |

#### `user_sessions`
| Column | Type | Key | Meaning |
|---|---|---|---|
| `id` | BIGINT UNSIGNED | PK | Session row |
| `user_id` | BIGINT UNSIGNED | FK | Session owner |
| `session_token_hash` | CHAR(64) | UQ | Hash of opaque session token |
| `active_facility_id` | BIGINT UNSIGNED | FK | Current workspace |
| `created_at` | DATETIME(3) | NN | Session creation |
| `last_activity_at` | DATETIME(3) | NN | Last activity |
| `expires_at` | DATETIME(3) | NN | Expiration |
| `revoked_at` | DATETIME(3) | | Revocation |
| `ip_address` | VARCHAR(45) | | IPv4/IPv6 |
| `user_agent` | VARCHAR(500) | | Client description |

#### `authentication_events`
| Column | Type | Key | Meaning |
|---|---|---|---|
| `id` | BIGINT UNSIGNED | PK | Event ID |
| `organisation_id` | BIGINT UNSIGNED | FK | Network |
| `user_id` | BIGINT UNSIGNED | FK, nullable | Matched user, if any |
| `username_attempted` | VARCHAR(80) | | Submitted username |
| `event_type` | VARCHAR(40) | NN | LOGIN, LOGOUT, LOCKOUT, etc. |
| `outcome` | VARCHAR(20) | NN | SUCCESS or FAILURE |
| `ip_address` | VARCHAR(45) | | Source address |
| `occurred_at` | DATETIME(3) | NN | Event time |
| `details` | VARCHAR(500) | | Non-sensitive context |

### 4.3 Patient tables

#### `patients`
| Column | Type | Key | Meaning |
|---|---|---|---|
| `id` | BIGINT UNSIGNED | PK | Internal patient ID |
| `organisation_id` | BIGINT UNSIGNED | FK | Network |
| `patient_number` | VARCHAR(40) | UQ per org | Network-wide patient number |
| `date_of_birth` | DATE | | Date of birth |
| `sex` | VARCHAR(20) | | Recorded sex value |
| `marital_status` | VARCHAR(30) | | Optional demographic |
| `primary_language` | VARCHAR(40) | | Preferred language |
| `status` | VARCHAR(20) | NN | ACTIVE, INACTIVE, MERGED |
| `is_synthetic` | TINYINT(1) | NN | Marks demo data |
| `created_at` / `created_by` | DATETIME / BIGINT | NN/FK | Registration audit |
| `updated_at` / `updated_by` | DATETIME / BIGINT | | Amendment audit |

#### `patient_names`
| Column | Type | Key | Meaning |
|---|---|---|---|
| `id` | BIGINT UNSIGNED | PK | Name record |
| `patient_id` | BIGINT UNSIGNED | FK | Patient |
| `first_name` | VARCHAR(100) | NN | Given name |
| `middle_name` | VARCHAR(100) | | Middle name |
| `last_name` | VARCHAR(100) | NN | Family name |
| `name_type` | VARCHAR(30) | NN | LEGAL, PREFERRED, FORMER |
| `is_current` | TINYINT(1) | NN | Current name marker |
| `recorded_at` / `recorded_by` | DATETIME / BIGINT | NN/FK | Record audit |

#### `patient_identifiers`
| Column | Type | Key | Meaning |
|---|---|---|---|
| `id` | BIGINT UNSIGNED | PK | Identifier row |
| `patient_id` | BIGINT UNSIGNED | FK | Patient |
| `identifier_type` | VARCHAR(40) | NN | Identifier category |
| `identifier_value` | VARCHAR(100) | NN | Identifier value |
| `issuing_authority` | VARCHAR(120) | | Issuer |
| `is_primary` | TINYINT(1) | NN | Preferred identifier |
| `created_at` | DATETIME(3) | NN | Creation time |

#### `patient_contacts`
| Column | Type | Key | Meaning |
|---|---|---|---|
| `id` | BIGINT UNSIGNED | PK | Contact row |
| `patient_id` | BIGINT UNSIGNED | FK | Patient |
| `contact_type` | VARCHAR(30) | NN | MOBILE, EMAIL, HOME |
| `contact_value` | VARCHAR(180) | NN | Contact detail |
| `is_primary` / `is_verified` | TINYINT(1) | NN | Contact flags |
| `recorded_at` | DATETIME(3) | NN | Creation time |

#### `patient_addresses`
| Column | Type | Key | Meaning |
|---|---|---|---|
| `id` | BIGINT UNSIGNED | PK | Address row |
| `patient_id` | BIGINT UNSIGNED | FK | Patient |
| `address_type` | VARCHAR(30) | NN | RESIDENTIAL, POSTAL |
| `address_line_1` | VARCHAR(180) | NN | Main address |
| `address_line_2` | VARCHAR(180) | | Additional address |
| `city` / `province` | VARCHAR(100) | | Location |
| `country_code` | CHAR(2) | | ISO country |
| `is_current` | TINYINT(1) | NN | Current address |
| `recorded_at` | DATETIME(3) | NN | Record time |

#### `patient_emergency_contacts`
| Column | Type | Key | Meaning |
|---|---|---|---|
| `id` | BIGINT UNSIGNED | PK | Contact row |
| `patient_id` | BIGINT UNSIGNED | FK | Patient |
| `full_name` | VARCHAR(180) | NN | Contact name |
| `relationship` | VARCHAR(80) | | Relationship |
| `telephone` | VARCHAR(40) | NN | Primary phone |
| `alternate_telephone` | VARCHAR(40) | | Alternative phone |
| `created_at` | DATETIME(3) | NN | Creation time |

#### `patient_consent_records`
| Column | Type | Key | Meaning |
|---|---|---|---|
| `id` | BIGINT UNSIGNED | PK | Consent event |
| `patient_id` | BIGINT UNSIGNED | FK | Patient |
| `consent_type` | VARCHAR(40) | NN | Acknowledgement category |
| `notice_version` | VARCHAR(40) | NN | Version of notice presented |
| `acknowledgement_status` | VARCHAR(20) | NN | ACKNOWLEDGED, DECLINED |
| `acknowledged_by_user_id` | BIGINT UNSIGNED | FK | Staff recorder |
| `representative_name` | VARCHAR(180) | | Representative |
| `relationship_to_patient` | VARCHAR(80) | | Representative relationship |
| `acknowledged_at` | DATETIME(3) | NN | Acknowledgement time |
| `notes` | TEXT | | Additional context |

#### `patient_duplicate_reviews`
| Column | Type | Key | Meaning |
|---|---|---|---|
| `id` | BIGINT UNSIGNED | PK | Review case |
| `organisation_id` | BIGINT UNSIGNED | FK | Network |
| `patient_id` | BIGINT UNSIGNED | FK | First patient |
| `possible_match_patient_id` | BIGINT UNSIGNED | FK | Possible match |
| `review_status` | VARCHAR(30) | NN | POTENTIAL_MATCH, UNDER_REVIEW, CONFIRMED_DUPLICATE, NOT_DUPLICATE, RESOLVED |
| `match_reason` | VARCHAR(255) | | Reason flagged |
| `reviewed_by` / `reviewed_at` | BIGINT / DATETIME | FK | Reviewer and time |
| `resolution_notes` | TEXT | | Outcome |
| `created_at` | DATETIME(3) | NN | Case creation |

#### `patient_merge_history`
| Column | Type | Key | Meaning |
|---|---|---|---|
| `id` | BIGINT UNSIGNED | PK | Merge event |
| `organisation_id` | BIGINT UNSIGNED | FK | Network |
| `surviving_patient_id` | BIGINT UNSIGNED | FK | Retained identity |
| `merged_patient_id` | BIGINT UNSIGNED | FK/UQ | Retired duplicate identity |
| `authorised_by` | BIGINT UNSIGNED | FK | Authoriser |
| `merge_reason` | VARCHAR(500) | NN | Justification |
| `merged_at` | DATETIME(3) | NN | Merge time |
| `reconciliation_details` | JSON | | References reconciled |

### 4.4 Patient flow and encounter tables

#### `appointments`
| Column | Type | Key | Meaning |
|---|---|---|---|
| `id` | BIGINT UNSIGNED | PK | Appointment ID |
| `organisation_id` / `facility_id` | BIGINT UNSIGNED | FK | Network and facility |
| `department_id` | BIGINT UNSIGNED | FK, nullable | Scheduled department |
| `patient_id` | BIGINT UNSIGNED | FK | Network patient |
| `appointment_number` | VARCHAR(40) | UQ per facility | Human-readable reference |
| `scheduled_start` / `scheduled_end` | DATETIME(3) | NN/optional | Appointment window |
| `appointment_type` | VARCHAR(40) | NN | Visit category |
| `status` | VARCHAR(30) | NN | BOOKED, CONFIRMED, CANCELLED, NO_SHOW, CHECKED_IN |
| `reason` | TEXT | | Reason for visit |
| `booked_by` | BIGINT UNSIGNED | FK | Booking user |
| `created_at` | DATETIME(3) | NN | Creation time |

#### `appointment_services`
| Column | Type | Key | Meaning |
|---|---|---|---|
| `id` | BIGINT UNSIGNED | PK | Row ID |
| `appointment_id` | BIGINT UNSIGNED | FK | Appointment |
| `service_id` | BIGINT UNSIGNED | | Optional catalogue service |
| `service_description` | VARCHAR(180) | NN | Requested service snapshot |
| `notes` | VARCHAR(500) | | Additional detail |

#### `queues`
| Column | Type | Key | Meaning |
|---|---|---|---|
| `id` | BIGINT UNSIGNED | PK | Queue ID |
| `organisation_id` / `facility_id` | BIGINT UNSIGNED | FK | Scope |
| `department_id` | BIGINT UNSIGNED | FK, nullable | Department queue |
| `queue_code` | VARCHAR(30) | UQ per facility | Queue code |
| `queue_name` | VARCHAR(100) | NN | Display name |
| `status` | VARCHAR(20) | NN | ACTIVE, INACTIVE |

#### `queue_entries`
| Column | Type | Key | Meaning |
|---|---|---|---|
| `id` | BIGINT UNSIGNED | PK | Queue entry |
| `organisation_id` / `facility_id` | BIGINT UNSIGNED | FK | Scope |
| `queue_id` | BIGINT UNSIGNED | FK | Target queue |
| `patient_id` | BIGINT UNSIGNED | FK | Patient |
| `appointment_id` | BIGINT UNSIGNED | FK, nullable | Origin appointment |
| `encounter_id` | BIGINT UNSIGNED | FK, nullable | Associated encounter |
| `queue_number` | VARCHAR(30) | NN | Display queue number |
| `priority` | VARCHAR(20) | NN | NORMAL, URGENT |
| `status` | VARCHAR(30) | NN | WAITING, CALLED, IN_SERVICE, COMPLETED, LEFT |
| `checked_in_at` | DATETIME(3) | NN | Check-in |
| `called_at` / `completed_at` | DATETIME(3) | | Queue events |

#### `encounters`
| Column | Type | Key | Meaning |
|---|---|---|---|
| `id` | BIGINT UNSIGNED | PK | Encounter ID |
| `organisation_id` / `facility_id` | BIGINT UNSIGNED | FK | Network and care facility |
| `department_id` | BIGINT UNSIGNED | FK, nullable | Responsible department |
| `patient_id` | BIGINT UNSIGNED | FK | Network patient |
| `appointment_id` | BIGINT UNSIGNED | FK, nullable | Origin appointment |
| `encounter_number` | VARCHAR(40) | UQ per facility | Encounter reference |
| `encounter_type` | VARCHAR(40) | NN | WALK_IN, OUTPATIENT, INPATIENT, etc. |
| `status` | VARCHAR(30) | NN | OPEN, IN_PROGRESS, CLOSED, CANCELLED |
| `started_at` / `ended_at` | DATETIME(3) | NN/optional | Encounter period |
| `attending_clinician_id` | BIGINT UNSIGNED | FK, nullable | Responsible clinician |
| `created_by` / `created_at` | BIGINT / DATETIME | FK/NN | Creation audit |

### 4.5 Clinical tables

#### `clinical_notes`
| Column | Type | Key | Meaning |
|---|---|---|---|
| `id` | BIGINT UNSIGNED | PK | Note ID |
| `encounter_id` | BIGINT UNSIGNED | FK | Encounter |
| `note_type` | VARCHAR(40) | NN | TRIAGE, CONSULTATION, PROGRESS, DISCHARGE |
| `note_text` | LONGTEXT | NN | Note content |
| `author_user_id` | BIGINT UNSIGNED | FK | Author |
| `authored_at` | DATETIME(3) | NN | Authorship time |
| `status` | VARCHAR(20) | NN | DRAFT, SIGNED, AMENDED |
| `signed_at` / `signed_by` | DATETIME / BIGINT | | Signing metadata |

#### `encounter_diagnoses`
| Column | Type | Key | Meaning |
|---|---|---|---|
| `id` | BIGINT UNSIGNED | PK | Diagnosis row |
| `encounter_id` | BIGINT UNSIGNED | FK | Encounter |
| `diagnosis_code` | VARCHAR(40) | | Optional code |
| `diagnosis_description` | VARCHAR(255) | NN | Diagnosis text |
| `diagnosis_type` | VARCHAR(30) | NN | PRIMARY, SECONDARY |
| `status` | VARCHAR(20) | NN | ACTIVE, ENTERED_IN_ERROR |
| `recorded_by` / `recorded_at` | BIGINT / DATETIME | FK/NN | Author and time |

#### `patient_observations`
| Column | Type | Key | Meaning |
|---|---|---|---|
| `id` | BIGINT UNSIGNED | PK | Observation |
| `encounter_id` | BIGINT UNSIGNED | FK | Encounter |
| `observation_code` | VARCHAR(50) | NN | Standard/local observation code |
| `observation_name` | VARCHAR(100) | NN | Label |
| `numeric_value` | DECIMAL(13,3) | | Numeric result |
| `text_value` | VARCHAR(255) | | Categorical/text result |
| `unit` | VARCHAR(30) | | Unit |
| `observed_at` | DATETIME(3) | NN | Measurement time |
| `recorded_by` | BIGINT UNSIGNED | FK | Recorder |
| `created_at` | DATETIME(3) | NN | Record creation |

#### `treatment_plans`
| Column | Type | Key | Meaning |
|---|---|---|---|
| `id` | BIGINT UNSIGNED | PK | Plan |
| `encounter_id` | BIGINT UNSIGNED | FK | Encounter |
| `plan_text` | LONGTEXT | NN | Documented plan |
| `status` | VARCHAR(20) | NN | ACTIVE, COMPLETED, CANCELLED |
| `created_by` / `created_at` | BIGINT / DATETIME | FK/NN | Author and time |
| `reviewed_by` / `reviewed_at` | BIGINT / DATETIME | FK | Reviewer and time |

#### `clinical_record_amendments`
| Column | Type | Key | Meaning |
|---|---|---|---|
| `id` | BIGINT UNSIGNED | PK | Amendment |
| `encounter_id` | BIGINT UNSIGNED | FK | Encounter |
| `record_type` | VARCHAR(40) | NN | Type of amended clinical record |
| `record_id` | BIGINT UNSIGNED | NN | ID in source table |
| `amendment_reason` | VARCHAR(500) | NN | Reason |
| `previous_content` / `corrected_content` | JSON | | Before/after content |
| `amended_by` / `amended_at` | BIGINT / DATETIME | FK/NN | Amendment author/time |

#### `patient_allergies`
| Column | Type | Key | Meaning |
|---|---|---|---|
| `id` | BIGINT UNSIGNED | PK | Allergy record |
| `patient_id` | BIGINT UNSIGNED | FK | Patient |
| `allergen` | VARCHAR(180) | NN | Allergen |
| `reaction` | VARCHAR(255) | | Recorded reaction |
| `severity` | VARCHAR(30) | | Recorded severity |
| `status` | VARCHAR(20) | NN | ACTIVE, INACTIVE, ENTERED_IN_ERROR |
| `recorded_by` / `recorded_at` | BIGINT / DATETIME | FK/NN | Audit |

### 4.6 Laboratory tables

#### `lab_tests`
| Column | Type | Key | Meaning |
|---|---|---|---|
| `id` | BIGINT UNSIGNED | PK | Test ID |
| `organisation_id` | BIGINT UNSIGNED | FK | Network |
| `test_code` | VARCHAR(40) | UQ per org | Test code |
| `test_name` | VARCHAR(160) | NN | Test name |
| `specimen_type` | VARCHAR(80) | | Expected specimen |
| `result_type` | VARCHAR(30) | NN | TEXT, NUMERIC, BOOLEAN |
| `default_unit` | VARCHAR(30) | | Default unit |
| `reference_range_text` | VARCHAR(120) | | Default display range |
| `status` | VARCHAR(20) | NN | ACTIVE, INACTIVE |

#### `facility_lab_tests`
| Column | Type | Key | Meaning |
|---|---|---|---|
| `id` | BIGINT UNSIGNED | PK | Facility configuration |
| `organisation_id` / `facility_id` | BIGINT UNSIGNED | FK | Scope |
| `lab_test_id` | BIGINT UNSIGNED | FK | Network test |
| `enabled` | TINYINT(1) | NN | Locally available |
| `local_turnaround_hours` | SMALLINT UNSIGNED | | Local target |
| `local_reference_range` | VARCHAR(120) | | Local override |

#### `lab_orders`
| Column | Type | Key | Meaning |
|---|---|---|---|
| `id` | BIGINT UNSIGNED | PK | Order |
| `organisation_id` / `facility_id` | BIGINT UNSIGNED | FK | Scope |
| `encounter_id` | BIGINT UNSIGNED | FK | Origin encounter |
| `order_number` | VARCHAR(40) | UQ per facility | Order reference |
| `ordered_by` | BIGINT UNSIGNED | FK | Ordering user |
| `ordered_at` | DATETIME(3) | NN | Order time |
| `priority` | VARCHAR(20) | NN | ROUTINE, URGENT |
| `status` | VARCHAR(30) | NN | ORDERED, IN_PROGRESS, PARTIAL, COMPLETED, CANCELLED |

#### `lab_order_items`
| Column | Type | Key | Meaning |
|---|---|---|---|
| `id` | BIGINT UNSIGNED | PK | Order line |
| `lab_order_id` | BIGINT UNSIGNED | FK | Parent order |
| `lab_test_id` | BIGINT UNSIGNED | FK | Requested test |
| `status` | VARCHAR(30) | NN | Line status |
| `instructions` | VARCHAR(500) | | Collection/processing instructions |

#### `specimens`
| Column | Type | Key | Meaning |
|---|---|---|---|
| `id` | BIGINT UNSIGNED | PK | Specimen |
| `lab_order_item_id` | BIGINT UNSIGNED | FK | Requested test line |
| `specimen_number` | VARCHAR(40) | UQ | Specimen identifier |
| `specimen_type` | VARCHAR(80) | NN | Collected material |
| `collected_by` | BIGINT UNSIGNED | FK | Collector |
| `collected_at` / `received_at` | DATETIME(3) | | Collection/receipt times |
| `status` | VARCHAR(30) | NN | PENDING_COLLECTION, COLLECTED, RECEIVED, REJECTED |

#### `lab_results`
| Column | Type | Key | Meaning |
|---|---|---|---|
| `id` | BIGINT UNSIGNED | PK | Result |
| `lab_order_item_id` | BIGINT UNSIGNED | FK | Requested test line |
| `specimen_id` | BIGINT UNSIGNED | FK | Specimen |
| `result_value` | VARCHAR(500) | NN | Display result |
| `numeric_value` | DECIMAL(13,3) | | Numeric result |
| `unit` / `reference_range` | VARCHAR | | Result metadata |
| `abnormal_flag` | VARCHAR(20) | | Recorded flag |
| `result_status` | VARCHAR(30) | NN | DRAFT, ENTERED, VALIDATED, AMENDED |
| `entered_by` / `entered_at` | BIGINT / DATETIME | FK/NN | Entry audit |
| `validated_by` / `validated_at` | BIGINT / DATETIME | FK | Validation audit |

#### `lab_result_amendments`
| Column | Type | Key | Meaning |
|---|---|---|---|
| `id` | BIGINT UNSIGNED | PK | Amendment |
| `lab_result_id` | BIGINT UNSIGNED | FK | Original result |
| `amendment_reason` | VARCHAR(500) | NN | Reason |
| `previous_value` / `corrected_value` | JSON | NN | Before/after |
| `amended_by` / `amended_at` | BIGINT / DATETIME | FK/NN | Amendment audit |

### 4.7 Pharmacy and inventory tables

#### `medications`
| Column | Type | Key | Meaning |
|---|---|---|---|
| `id` | BIGINT UNSIGNED | PK | Medication |
| `organisation_id` | BIGINT UNSIGNED | FK | Network |
| `medication_code` | VARCHAR(40) | UQ per org | Catalogue code |
| `generic_name` | VARCHAR(160) | NN | Generic name |
| `brand_name` | VARCHAR(160) | | Brand |
| `strength` | VARCHAR(80) | | Strength |
| `dosage_form` | VARCHAR(80) | | Tablet, capsule, liquid, etc. |
| `base_unit` | VARCHAR(30) | NN | Stock unit |
| `status` | VARCHAR(20) | NN | ACTIVE, INACTIVE |

#### `facility_medications`
| Column | Type | Key | Meaning |
|---|---|---|---|
| `id` | BIGINT UNSIGNED | PK | Local configuration |
| `organisation_id` / `facility_id` | BIGINT UNSIGNED | FK | Scope |
| `medication_id` | BIGINT UNSIGNED | FK | Network medication |
| `enabled` | TINYINT(1) | NN | Locally available |
| `local_reorder_level` | DECIMAL(13,3) | | Local threshold |

#### `prescriptions`
| Column | Type | Key | Meaning |
|---|---|---|---|
| `id` | BIGINT UNSIGNED | PK | Prescription |
| `organisation_id` / `facility_id` | BIGINT UNSIGNED | FK | Scope |
| `encounter_id` | BIGINT UNSIGNED | FK | Origin encounter |
| `prescription_number` | VARCHAR(40) | UQ per facility | Reference |
| `prescribed_by` | BIGINT UNSIGNED | FK | Prescriber |
| `prescribed_at` | DATETIME(3) | NN | Prescription time |
| `status` | VARCHAR(30) | NN | ACTIVE, PARTIALLY_DISPENSED, DISPENSED, CANCELLED |

#### `prescription_items`
| Column | Type | Key | Meaning |
|---|---|---|---|
| `id` | BIGINT UNSIGNED | PK | Prescription line |
| `prescription_id` | BIGINT UNSIGNED | FK | Parent prescription |
| `medication_id` | BIGINT UNSIGNED | FK | Medication |
| `dose` | VARCHAR(100) | NN | Dose instruction |
| `route` | VARCHAR(50) | | Administration route |
| `frequency` | VARCHAR(100) | NN | Frequency |
| `duration` | VARCHAR(100) | | Duration |
| `quantity` | DECIMAL(13,3) | NN | Quantity prescribed |
| `instructions` | VARCHAR(500) | | Additional instructions |
| `status` | VARCHAR(20) | NN | ACTIVE, CANCELLED |

#### `inventory_locations`
| Column | Type | Key | Meaning |
|---|---|---|---|
| `id` | BIGINT UNSIGNED | PK | Location |
| `organisation_id` / `facility_id` | BIGINT UNSIGNED | FK | Scope |
| `location_code` | VARCHAR(30) | UQ per facility | Location code |
| `location_name` | VARCHAR(120) | NN | Store name |
| `status` | VARCHAR(20) | NN | ACTIVE, INACTIVE |

#### `inventory_batches`
| Column | Type | Key | Meaning |
|---|---|---|---|
| `id` | BIGINT UNSIGNED | PK | Batch |
| `organisation_id` / `facility_id` | BIGINT UNSIGNED | FK | Scope |
| `inventory_location_id` | BIGINT UNSIGNED | FK | Store |
| `medication_id` | BIGINT UNSIGNED | FK | Medication |
| `batch_number` | VARCHAR(80) | NN | Supplier batch |
| `expiry_date` | DATE | | Expiry |
| `unit_cost` | DECIMAL(13,2) | | Acquisition cost |
| `received_at` | DATETIME(3) | | Receipt time |
| `status` | VARCHAR(20) | NN | ACTIVE, QUARANTINED, EXPIRED, CLOSED |

#### `stock_movements`
| Column | Type | Key | Meaning |
|---|---|---|---|
| `id` | BIGINT UNSIGNED | PK | Movement |
| `organisation_id` / `facility_id` | BIGINT UNSIGNED | FK | Scope |
| `inventory_batch_id` | BIGINT UNSIGNED | FK | Affected batch |
| `movement_type` | VARCHAR(30) | NN | RECEIPT, DISPENSE, ADJUSTMENT, TRANSFER_IN, TRANSFER_OUT, REVERSAL |
| `quantity_delta` | DECIMAL(13,3) | NN | Signed stock change |
| `reference_type` / `reference_id` | VARCHAR / BIGINT | | Source transaction |
| `reason` | VARCHAR(500) | | Explanation |
| `performed_by` | BIGINT UNSIGNED | FK | User |
| `occurred_at` | DATETIME(3) | NN | Movement time |

#### `dispensations`
| Column | Type | Key | Meaning |
|---|---|---|---|
| `id` | BIGINT UNSIGNED | PK | Dispensation |
| `organisation_id` / `facility_id` | BIGINT UNSIGNED | FK | Scope |
| `prescription_id` | BIGINT UNSIGNED | FK | Prescription |
| `dispensation_number` | VARCHAR(40) | UQ per facility | Reference |
| `dispensed_by` | BIGINT UNSIGNED | FK | Pharmacist |
| `dispensed_at` | DATETIME(3) | NN | Dispensing time |
| `status` | VARCHAR(20) | NN | COMPLETED, REVERSED |

#### `dispensation_items`
| Column | Type | Key | Meaning |
|---|---|---|---|
| `id` | BIGINT UNSIGNED | PK | Dispensed line |
| `dispensation_id` | BIGINT UNSIGNED | FK | Parent transaction |
| `prescription_item_id` | BIGINT UNSIGNED | FK | Prescription line |
| `inventory_batch_id` | BIGINT UNSIGNED | FK | Batch supplied |
| `quantity_dispensed` | DECIMAL(13,3) | NN | Quantity |
| `unit_price` | DECIMAL(13,2) | | Recorded unit price |

### 4.8 Billing tables

#### `service_catalogue`
| Column | Type | Key | Meaning |
|---|---|---|---|
| `id` | BIGINT UNSIGNED | PK | Service |
| `organisation_id` | BIGINT UNSIGNED | FK | Network |
| `service_code` | VARCHAR(40) | UQ per org | Service code |
| `service_name` | VARCHAR(180) | NN | Name |
| `description` | VARCHAR(500) | | Description |
| `service_category` | VARCHAR(60) | NN | Service category |
| `status` | VARCHAR(20) | NN | ACTIVE, INACTIVE |

#### `facility_services`
| Column | Type | Key | Meaning |
|---|---|---|---|
| `id` | BIGINT UNSIGNED | PK | Facility mapping |
| `organisation_id` / `facility_id` | BIGINT UNSIGNED | FK | Scope |
| `service_id` | BIGINT UNSIGNED | FK | Network service |
| `enabled` | TINYINT(1) | NN | Available locally |
| `local_service_name` | VARCHAR(180) | | Local display override |

#### `tariffs`
| Column | Type | Key | Meaning |
|---|---|---|---|
| `id` | BIGINT UNSIGNED | PK | Tariff |
| `organisation_id` | BIGINT UNSIGNED | FK | Network |
| `facility_id` | BIGINT UNSIGNED | FK, nullable | NULL means network default |
| `service_id` | BIGINT UNSIGNED | FK | Service |
| `tariff_code` | VARCHAR(40) | NN | Tariff reference |
| `amount` | DECIMAL(13,2) | NN | Price |
| `currency_code` | CHAR(3) | NN | Currency |
| `effective_from` / `effective_to` | DATE | NN/optional | Effective period |
| `status` | VARCHAR(20) | NN | ACTIVE, INACTIVE |

#### `invoices`
| Column | Type | Key | Meaning |
|---|---|---|---|
| `id` | BIGINT UNSIGNED | PK | Invoice |
| `organisation_id` / `facility_id` | BIGINT UNSIGNED | FK | Scope |
| `patient_id` | BIGINT UNSIGNED | FK | Billed patient |
| `encounter_id` | BIGINT UNSIGNED | FK, nullable | Related encounter |
| `invoice_number` | VARCHAR(40) | UQ per facility | Invoice reference |
| `invoice_date` | DATETIME(3) | NN | Issue date/time |
| `due_date` | DATE | | Due date |
| `currency_code` | CHAR(3) | NN | Currency |
| `subtotal` / `discount_total` / `tax_total` / `total_amount` | DECIMAL(13,2) | NN | Financial totals |
| `status` | VARCHAR(30) | NN | DRAFT, ISSUED, PART_PAID, PAID, VOID |
| `created_by` / `created_at` | BIGINT / DATETIME | FK/NN | Creation audit |

#### `invoice_items`
| Column | Type | Key | Meaning |
|---|---|---|---|
| `id` | BIGINT UNSIGNED | PK | Invoice line |
| `invoice_id` | BIGINT UNSIGNED | FK | Invoice |
| `service_id` | BIGINT UNSIGNED | FK, nullable | Catalogue service |
| `description` | VARCHAR(255) | NN | Immutable description snapshot |
| `quantity` | DECIMAL(13,3) | NN | Quantity |
| `unit_price` | DECIMAL(13,2) | NN | Unit price snapshot |
| `discount_amount` / `tax_amount` | DECIMAL(13,2) | NN | Adjustments |
| `line_total` | DECIMAL(13,2) | NN | Final line total |

#### `payments`
| Column | Type | Key | Meaning |
|---|---|---|---|
| `id` | BIGINT UNSIGNED | PK | Payment |
| `organisation_id` / `facility_id` | BIGINT UNSIGNED | FK | Scope |
| `patient_id` | BIGINT UNSIGNED | FK | Payer patient |
| `payment_number` | VARCHAR(40) | UQ per facility | Receipt reference |
| `payment_method` | VARCHAR(40) | NN | CASH, CARD, MOBILE_MONEY, BANK, OTHER |
| `amount` | DECIMAL(13,2) | NN | Amount received |
| `currency_code` | CHAR(3) | NN | Currency |
| `external_reference` | VARCHAR(120) | | External reference |
| `status` | VARCHAR(30) | NN | RECORDED, REVERSED, REFUNDED |
| `received_by` / `received_at` | BIGINT / DATETIME | FK/NN | Receipt audit |

#### `payment_allocations`
| Column | Type | Key | Meaning |
|---|---|---|---|
| `id` | BIGINT UNSIGNED | PK | Allocation |
| `payment_id` | BIGINT UNSIGNED | FK | Payment |
| `invoice_id` | BIGINT UNSIGNED | FK | Invoice |
| `allocated_amount` | DECIMAL(13,2) | NN | Amount allocated |
| `allocated_at` | DATETIME(3) | NN | Allocation time |
| `allocated_by` | BIGINT UNSIGNED | FK | User |

#### `financial_adjustments`
| Column | Type | Key | Meaning |
|---|---|---|---|
| `id` | BIGINT UNSIGNED | PK | Adjustment |
| `organisation_id` / `facility_id` | BIGINT UNSIGNED | FK | Scope |
| `invoice_id` | BIGINT UNSIGNED | FK, nullable | Affected invoice |
| `payment_id` | BIGINT UNSIGNED | FK, nullable | Affected payment |
| `adjustment_type` | VARCHAR(40) | NN | DISCOUNT, CREDIT, REVERSAL, REFUND |
| `amount` | DECIMAL(13,2) | NN | Adjustment amount |
| `reason` | VARCHAR(500) | NN | Justification |
| `authorised_by` / `created_by` | BIGINT UNSIGNED | FK | Approval and entry |
| `created_at` | DATETIME(3) | NN | Creation time |

### 4.9 Referrals and transfers

#### `referrals`
| Column | Type | Key | Meaning |
|---|---|---|---|
| `id` | BIGINT UNSIGNED | PK | Referral |
| `organisation_id` | BIGINT UNSIGNED | FK | Network |
| `patient_id` | BIGINT UNSIGNED | FK | Patient |
| `source_facility_id` / `destination_facility_id` | BIGINT UNSIGNED | FK | Sending and receiving facility |
| `source_encounter_id` | BIGINT UNSIGNED | FK, nullable | Origin encounter |
| `referral_number` | VARCHAR(40) | UQ per org | Reference |
| `referral_reason` | TEXT | NN | Reason |
| `requested_service` | VARCHAR(180) | | Requested service |
| `urgency` | VARCHAR(20) | NN | ROUTINE, URGENT, EMERGENCY |
| `status` | VARCHAR(30) | NN | REQUESTED, ACCEPTED, REJECTED, CLARIFICATION_REQUESTED, COMPLETED, CANCELLED |
| `requested_by` / `requested_at` | BIGINT / DATETIME | FK/NN | Request audit |
| `accepted_by` / `accepted_at` | BIGINT / DATETIME | FK | Acceptance |
| `completed_at` | DATETIME(3) | | Completion |

#### `referral_events`
| Column | Type | Key | Meaning |
|---|---|---|---|
| `id` | BIGINT UNSIGNED | PK | Event |
| `referral_id` | BIGINT UNSIGNED | FK | Referral |
| `event_type` | VARCHAR(40) | NN | Event category |
| `from_status` / `to_status` | VARCHAR(30) | | State transition |
| `event_notes` | VARCHAR(1000) | | Notes |
| `performed_by` | BIGINT UNSIGNED | FK | Actor |
| `occurred_at` | DATETIME(3) | NN | Event time |

#### `patient_transfers`
| Column | Type | Key | Meaning |
|---|---|---|---|
| `id` | BIGINT UNSIGNED | PK | Transfer |
| `organisation_id` | BIGINT UNSIGNED | FK | Network |
| `patient_id` | BIGINT UNSIGNED | FK | Patient |
| `source_facility_id` / `destination_facility_id` | BIGINT UNSIGNED | FK | Sending/receiving facilities |
| `source_encounter_id` | BIGINT UNSIGNED | FK, nullable | Origin encounter |
| `transfer_number` | VARCHAR(40) | UQ per org | Transfer reference |
| `transfer_reason` | TEXT | NN | Reason |
| `clinical_condition_summary` | TEXT | | Handover summary |
| `status` | VARCHAR(30) | NN | DRAFT, REQUESTED, ACCEPTED, IN_TRANSIT, RECEIVED, COMPLETED, REJECTED, CANCELLED |
| `requested_by` / `requested_at` | BIGINT / DATETIME | FK | Request |
| `accepted_by` / `accepted_at` | BIGINT / DATETIME | FK | Acceptance |
| `departed_at` | DATETIME(3) | | Departure |
| `received_by` / `received_at` | BIGINT / DATETIME | FK | Receipt |
| `completed_at` | DATETIME(3) | | Completion |

#### `transfer_events`
| Column | Type | Key | Meaning |
|---|---|---|---|
| `id` | BIGINT UNSIGNED | PK | Event |
| `patient_transfer_id` | BIGINT UNSIGNED | FK | Transfer |
| `event_type` | VARCHAR(40) | NN | Event category |
| `from_status` / `to_status` | VARCHAR(30) | | State transition |
| `event_notes` | VARCHAR(1000) | | Notes |
| `performed_by` | BIGINT UNSIGNED | FK | Actor |
| `occurred_at` | DATETIME(3) | NN | Event time |

#### `clinical_handover_records`
| Column | Type | Key | Meaning |
|---|---|---|---|
| `id` | BIGINT UNSIGNED | PK | Handover |
| `patient_transfer_id` | BIGINT UNSIGNED | FK | Transfer |
| `handover_type` | VARCHAR(40) | NN | Handover category |
| `clinical_summary` | LONGTEXT | NN | Clinical summary |
| `medication_summary` | TEXT | | Medication summary |
| `outstanding_care` | TEXT | | Pending care |
| `prepared_by` / `prepared_at` | BIGINT / DATETIME | FK/NN | Author/time |
| `acknowledged_by` / `acknowledged_at` | BIGINT / DATETIME | FK | Receiving acknowledgement |

### 4.10 Audit and configuration

#### `audit_logs`
| Column | Type | Key | Meaning |
|---|---|---|---|
| `id` | BIGINT UNSIGNED | PK | Audit event |
| `organisation_id` | BIGINT UNSIGNED | FK | Network |
| `facility_id` | BIGINT UNSIGNED | FK, nullable | Facility context |
| `user_id` | BIGINT UNSIGNED | FK, nullable | Actor or system |
| `action` | VARCHAR(80) | NN | Action performed |
| `entity_type` | VARCHAR(80) | NN | Affected entity type |
| `entity_id` | BIGINT UNSIGNED | | Affected entity ID |
| `description` | VARCHAR(500) | | Human-readable summary |
| `before_data` / `after_data` | JSON | | Minimal change snapshots |
| `ip_address` | VARCHAR(45) | | Source address |
| `occurred_at` | DATETIME(3) | NN | Event time |

#### `patient_access_logs`
| Column | Type | Key | Meaning |
|---|---|---|---|
| `id` | BIGINT UNSIGNED | PK | Access event |
| `organisation_id` | BIGINT UNSIGNED | FK | Network |
| `facility_id` | BIGINT UNSIGNED | FK, nullable | Active facility context |
| `patient_id` | BIGINT UNSIGNED | FK | Patient accessed |
| `user_id` | BIGINT UNSIGNED | FK | Accessing user |
| `access_type` | VARCHAR(40) | NN | VIEW, SEARCH_RESULT, EXPORT, PRINT |
| `access_reason` | VARCHAR(255) | | Optional reason |
| `accessed_at` | DATETIME(3) | NN | Access time |

#### `system_settings`
| Column | Type | Key | Meaning |
|---|---|---|---|
| `id` | BIGINT UNSIGNED | PK | Setting row |
| `organisation_id` | BIGINT UNSIGNED | FK | Network |
| `setting_key` | VARCHAR(100) | UQ per org | Setting name |
| `setting_value` | JSON | NN | Structured setting |
| `updated_by` | BIGINT UNSIGNED | FK | Editor |
| `updated_at` | DATETIME(3) | NN | Last change |

#### `catalogue_change_history`
| Column | Type | Key | Meaning |
|---|---|---|---|
| `id` | BIGINT UNSIGNED | PK | History event |
| `organisation_id` | BIGINT UNSIGNED | FK | Network |
| `catalogue_type` | VARCHAR(50) | NN | SERVICE, TEST, MEDICATION, TARIFF |
| `catalogue_record_id` | BIGINT UNSIGNED | NN | Changed catalogue record |
| `change_type` | VARCHAR(30) | NN | CREATE, UPDATE, DEACTIVATE |
| `previous_data` / `new_data` | JSON | | Before/after |
| `changed_by` | BIGINT UNSIGNED | FK | User |
| `changed_at` | DATETIME(3) | NN | Change time |

---

## 5. Status and reference-value catalogue

These values are application-enforced enumerations in V1. They may become reference tables if administrators need to configure them.

| Domain | Suggested values |
|---|---|
| General record | `ACTIVE`, `INACTIVE`, `ARCHIVED` |
| User | `ACTIVE`, `SUSPENDED`, `INACTIVE` |
| Patient | `ACTIVE`, `INACTIVE`, `MERGED`, `DECEASED` |
| Duplicate review | `POTENTIAL_MATCH`, `UNDER_REVIEW`, `CONFIRMED_DUPLICATE`, `NOT_DUPLICATE`, `RESOLVED` |
| Appointment | `BOOKED`, `CONFIRMED`, `CHECKED_IN`, `CANCELLED`, `NO_SHOW`, `COMPLETED` |
| Queue | `WAITING`, `CALLED`, `IN_SERVICE`, `COMPLETED`, `LEFT`, `CANCELLED` |
| Encounter | `OPEN`, `IN_PROGRESS`, `CLOSED`, `CANCELLED` |
| Clinical note | `DRAFT`, `SIGNED`, `AMENDED`, `ENTERED_IN_ERROR` |
| Lab order | `ORDERED`, `IN_PROGRESS`, `PARTIAL`, `COMPLETED`, `CANCELLED` |
| Specimen | `PENDING_COLLECTION`, `COLLECTED`, `RECEIVED`, `REJECTED`, `DISPOSED` |
| Lab result | `DRAFT`, `ENTERED`, `VALIDATED`, `AMENDED`, `CANCELLED` |
| Prescription | `ACTIVE`, `PARTIALLY_DISPENSED`, `DISPENSED`, `CANCELLED` |
| Stock movement | `RECEIPT`, `DISPENSE`, `ADJUSTMENT`, `TRANSFER_IN`, `TRANSFER_OUT`, `REVERSAL` |
| Invoice | `DRAFT`, `ISSUED`, `PART_PAID`, `PAID`, `VOID` |
| Payment | `RECORDED`, `REVERSED`, `REFUNDED` |
| Referral | `REQUESTED`, `ACCEPTED`, `REJECTED`, `CLARIFICATION_REQUESTED`, `COMPLETED`, `CANCELLED` |
| Transfer | `DRAFT`, `REQUESTED`, `ACCEPTED`, `IN_TRANSIT`, `RECEIVED`, `COMPLETED`, `REJECTED`, `CANCELLED` |

Transitions must be validated by server-side workflow services. A client must not be able to set arbitrary status values.

---

## 6. Core business rules and integrity controls

### 6.1 Organisation and facility scoping
- A patient belongs to an organisation, not to the facility where they first registered.
- An encounter, appointment, invoice, payment, prescription, order and inventory record is facility-scoped.
- A facility and its department must belong to the same organisation.
- A user's role, facility assignment and department assignment must be consistent.
- `NULL facility_id` in a role assignment means network-scoped role assignment; it does not bypass permission checks.
- Every facility-scoped query must filter by the active facility unless an explicitly authorised network-level operation is being performed.

### 6.2 Patient identity
- Patient number is unique within an organisation.
- Patient names and external identifiers can change or accumulate over time.
- Duplicate detection flags candidates for review; it never automatically merges.
- Merge requires a designated permission, reason, authorisation and reconciliation record.
- The merged patient identity remains traceable and is not physically deleted.
- Cross-facility history access is permission-controlled and logged.

### 6.3 Clinical integrity
- Clinical notes have authorship and signing metadata.
- Signed notes are not edited in place; corrections create amendment records.
- Result validation requires an authorised user.
- A nurse may record observations but cannot independently sign a diagnosis or prescription unless explicitly granted the relevant permission.
- Clinical access must not be inferred from a general network-administrator role.

### 6.4 Laboratory
- An order belongs to an encounter and facility.
- An order can contain multiple test lines.
- A test line can have one or more specimens if workflow requires recollection.
- Results must retain entered-by and validated-by identities.
- Amendments preserve original values and reasons.

### 6.5 Pharmacy and stock
- A medication is defined at network level and configured at facility level.
- Inventory is facility- and location-specific.
- Every quantity change creates a stock movement.
- Dispensing and stock deduction occur in one transaction.
- Prevent negative available stock unless an explicitly authorised exception is designed and audited.
- Expired or quarantined batches must not be dispensed.

### 6.6 Billing
- Invoice line descriptions and unit prices are snapshots; later tariff changes do not rewrite old invoices.
- Payment allocation totals cannot exceed the available payment amount.
- Invoice allocations cannot exceed the outstanding invoice amount.
- Reversals and refunds are new financial records; do not erase original transactions.
- Monetary calculations use `DECIMAL` and are performed consistently on the server.

### 6.7 Referrals and transfers
- Source and destination must be different facilities in the same organisation.
- Referral does not automatically transfer care responsibility.
- Transfer requires destination acceptance and receipt/handover milestones.
- Every state transition is appended to the event table.
- Existing encounters remain attributed to the facility where they occurred.

---

## 7. Required transaction boundaries

| Operation | Atomic work |
|---|---|
| Patient registration | Patient + current name + identifiers + consent + audit |
| Duplicate resolution | Review outcome + merge history + reference reconciliation + audit |
| Appointment check-in | Appointment state + queue entry + audit |
| Encounter opening | Encounter + queue linkage/status + audit |
| Clinical amendment | Amendment snapshot + record update/state + audit |
| Lab order | Order + order lines + audit |
| Lab validation | Result validation + validator metadata + audit |
| Dispensing | Dispensation + lines + stock movements + prescription state + audit |
| Stock adjustment | Stock movement + controlled balance projection, if used + audit |
| Invoice issue | Invoice + lines + totals + audit |
| Payment allocation | Payment allocation + recalculated invoice status + audit |
| Transfer transition | Transfer state + transfer event + required handover update + audit |

Use InnoDB transactions and appropriate row locking for stock and financial allocations. Never rely solely on a balance shown on a previously loaded page.

---

## 8. Indexing strategy

Initial high-value indexes are included in the DDL. Additional indexes should be added only after query plans and representative demo data are tested.

Priority query patterns:
1. Patient by organisation and patient number.
2. Patient by normalised name and date of birth.
3. Patient's encounters ordered by date across facilities.
4. Facility appointments by date and status.
5. Department queue by status and check-in time.
6. Laboratory worklist by facility, status and order date.
7. Pharmacy worklist by facility and prescription status.
8. Stock by facility, location, medication and batch expiry.
9. Outstanding invoices by facility, patient and status.
10. Referrals/transfers by destination facility and status.
11. Audit by organisation, facility, user, entity and time.

For patient name search, consider dedicated normalised search columns if prefix search becomes a bottleneck. Do not assume a normal B-tree index efficiently supports arbitrary substring search.

---

## 9. Seed data specification

Seed data is required for a repeatable demo environment.

### 9.1 Minimum organisation structure
- One synthetic healthcare organisation.
- Three facilities: one hospital, one clinic and one medical centre.
- Multiple departments per facility.
- Service units for reception, outpatient, nursing, laboratory, pharmacy and billing as appropriate.

### 9.2 Initial role catalogue
- Network Administrator
- Facility Administrator
- Medical Director
- Doctor / Clinician
- Nurse
- Receptionist
- Laboratory Technician
- Pharmacist
- Cashier / Billing Officer
- Records Officer
- Referral Coordinator
- Transfer Coordinator
- Auditor

### 9.3 Permission catalogue
Use `MODULE.RESOURCE.ACTION`, for example:
- `PATIENTS.PATIENTS.VIEW`
- `PATIENTS.PATIENTS.CREATE`
- `PATIENTS.PATIENTS.UPDATE`
- `PATIENTS.DUPLICATES.REVIEW`
- `CLINICAL.ENCOUNTERS.VIEW`
- `CLINICAL.ENCOUNTERS.CREATE`
- `CLINICAL.NOTES.SIGN`
- `LABORATORY.RESULTS.ENTER`
- `LABORATORY.RESULTS.VALIDATE`
- `PHARMACY.DISPENSING.CREATE`
- `PHARMACY.STOCK.ADJUST`
- `BILLING.INVOICES.CREATE`
- `BILLING.PAYMENTS.RECORD`
- `REFERRALS.REFERRALS.MANAGE`
- `TRANSFERS.TRANSFERS.ACCEPT`
- `REPORTS.NETWORK.VIEW`
- `AUDIT.LOGS.VIEW`

Do not grant all permissions to the Network Administrator by default. Clinical signing, patient record access and financial operations require explicit grants.

### 9.4 Synthetic operational records
- At least 30 synthetic patients.
- A mix of appointments, walk-ins and encounters across facilities.
- Synthetic observations, diagnoses and clinical notes.
- Laboratory orders with pending, completed and validated examples.
- Medication catalogue, batches, receipts and dispensing examples.
- Invoices, partial payments and settled invoices.
- At least one referral and one transfer demonstrating their distinct workflows.
- Audit events for the principal user actions.

All seeded patient and clinical content must be visibly marked as synthetic and must not represent real people.

---

## 10. Security and privacy requirements

1. Passwords are stored only as modern one-way hashes.
2. Session tokens are random opaque values; store only token hashes.
3. Sessions expire and can be revoked.
4. Revalidate role and facility access on sensitive operations.
5. Do not store session permissions as permanently authoritative.
6. Audit patient record access.
7. Restrict audit-log access to designated roles.
8. Avoid placing full patient records or credentials in audit JSON.
9. Apply output encoding and parameterised SQL in CFML.
10. Use least-privilege database credentials for the application.
11. Keep database and ColdFusion administration interfaces off public access.
12. Backups must be protected and restoration tested.
13. This demo must not be used with real patient data.

---

## 11. PostgreSQL 18 portability notes

The logical model is portable, but the physical DDL requires translation.

| MySQL 8.0 | PostgreSQL 18 approach |
|---|---|
| `BIGINT UNSIGNED AUTO_INCREMENT` | `BIGINT GENERATED BY DEFAULT AS IDENTITY`; ensure positive range |
| `DATETIME(3)` | `TIMESTAMP(3) WITH TIME ZONE` or a documented UTC convention |
| `TINYINT(1)` | `BOOLEAN` |
| `JSON` | `JSONB` |
| `utf8mb4` collation | PostgreSQL database/column collation strategy |
| `DECIMAL(p,s)` | `NUMERIC(p,s)` |
| MySQL check constraints | PostgreSQL `CHECK` constraints |
| MySQL index syntax | PostgreSQL index DDL |
| MySQL auto-increment | Identity columns and sequences |

Keep application business rules in services rather than relying on MySQL-specific triggers or stored procedures. Use standard SQL constructs where possible. The migration workstream must explicitly reconcile sequences/identity values, timestamps, JSON, collations, constraints and indexes.

---

## 12. Design review findings — items to resolve before migration

This DDL is a complete first-pass domain schema, but it is not yet approved for production use. The following issues must be resolved in the review pass:

1. **Cross-scope foreign keys:** some relationships currently use simple FKs where composite organisation/facility keys should be added. In particular, encounters referenced by lab orders, prescriptions, invoices, referrals and transfers should be constrained to matching organisation/facility scope.
2. **Queue dependency order:** `queue_entries` references `encounters`; create `encounters` before `queue_entries` in the executable migration ordering.
3. **Appointment/encounter cardinality:** decide whether one appointment may generate multiple encounters or only one.
4. **Catalogue snapshots:** ensure lab test, medication and service descriptions/units/prices are snapshotted where historical interpretation requires it.
5. **Inventory balance:** decide whether balance is derived from movements or maintained as a locked projection. Movement ledger remains authoritative.
6. **Payment reversal model:** define the exact relationship between financial adjustments, payment reversals and payment allocations.
7. **Merge reconciliation:** define how references to a merged patient are re-pointed while preserving original audit history.
8. **Session organisation scope:** consider adding `organisation_id` and composite facility/user constraints to sessions.
9. **Department nullability:** nullable department references require application validation because composite FKs with NULL values do not validate the remaining columns in the same way as non-NULL references.
10. **Status enforcement:** use lookup tables or `CHECK` constraints where stable; keep workflow transition validation in services.
11. **Catalogue history references:** generic `catalogue_record_id` cannot have a conventional FK to several catalogue tables; retain application-level integrity or create domain-specific history tables.
12. **Privacy retention:** define retention, archival and access-review policies before any real-data use. This demo is synthetic-only.

---

## 13. Acceptance criteria for the database design

| ID | Acceptance criterion |
|---|---|
| DB-AC-001 | A single organisation can contain multiple facilities of different types |
| DB-AC-002 | A patient has one network patient number and can have encounters at multiple facilities |
| DB-AC-003 | An encounter cannot reference a patient from another organisation |
| DB-AC-004 | Facility-scoped operations cannot be created against an unrelated facility |
| DB-AC-005 | User role and facility assignments are independently represented |
| DB-AC-006 | A role assignment cannot reference a role from another organisation |
| DB-AC-007 | Possible duplicate patients can be reviewed without automatic merging |
| DB-AC-008 | A merge retains the source identity and a merge-history record |
| DB-AC-009 | Clinical notes retain author and signing metadata |
| DB-AC-010 | Amendments retain the original and corrected content and reason |
| DB-AC-011 | Laboratory results retain entry and validation actors |
| DB-AC-012 | Dispensing produces corresponding stock movements atomically |
| DB-AC-013 | Stock movements can be reconciled to batch balances |
| DB-AC-014 | Invoice lines preserve the price and description applied at issue time |
| DB-AC-015 | Payment allocations cannot exceed payment or invoice balances |
| DB-AC-016 | Referrals and transfers have separate state histories |
| DB-AC-017 | Patient access and important administrative actions are auditable |
| DB-AC-018 | The schema supports synthetic-only repeatable seed data |
| DB-AC-019 | The schema can be translated to PostgreSQL without changing the domain model |
| DB-AC-020 | All cross-organisation and cross-facility relationships are validated before migration approval |

---

## 14. Approval status and next step

**Status: Draft v1.0 — ready for structured schema review, not yet approved for implementation.**

The next review should address the twelve findings in Section 12, correct DDL dependency ordering, and produce:
- a reconciled ERD;
- final executable MySQL DDL;
- migration/rollback plan;
- data dictionary sign-off;
- seed-data scripts specification;
- PostgreSQL conversion notes.

Only after that review should the database be created in the local CareBridge MySQL container. No real patient data should be loaded.
