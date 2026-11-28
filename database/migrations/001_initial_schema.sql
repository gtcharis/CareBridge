-- CareBridge HIS — MySQL 8.0 initial schema migration
-- Migration: 001_initial_schema
-- Source: CareBridge HIS Database Design Specification v1.0
-- Synthetic demonstration environment only.
-- Review the README before execution. Do not run against production or real patient data.

CREATE DATABASE IF NOT EXISTS carebridge_legacy
  CHARACTER SET utf8mb4 COLLATE utf8mb4_0900_ai_ci;
USE carebridge_legacy;

CREATE TABLE IF NOT EXISTS schema_migrations (
  version VARCHAR(100) NOT NULL PRIMARY KEY,
  description VARCHAR(255) NOT NULL,
  applied_at DATETIME(3) NOT NULL DEFAULT CURRENT_TIMESTAMP(3)
) ENGINE=InnoDB;

CREATE TABLE organisations (
  id BIGINT UNSIGNED AUTO_INCREMENT PRIMARY KEY,
  organisation_code VARCHAR(30) NOT NULL,
  name VARCHAR(180) NOT NULL,
  legal_name VARCHAR(180) NULL,
  status VARCHAR(20) NOT NULL DEFAULT 'ACTIVE',
  created_at DATETIME(3) NOT NULL DEFAULT CURRENT_TIMESTAMP(3),
  updated_at DATETIME(3) NULL,
  UNIQUE KEY uq_organisations_code (organisation_code)
) ENGINE=InnoDB;;

CREATE TABLE permissions (
  id BIGINT UNSIGNED AUTO_INCREMENT PRIMARY KEY,
  permission_code VARCHAR(120) NOT NULL,
  module_name VARCHAR(60) NOT NULL,
  resource_name VARCHAR(60) NOT NULL,
  action_name VARCHAR(60) NOT NULL,
  description VARCHAR(255) NULL,
  UNIQUE KEY uq_permissions_code (permission_code)
) ENGINE=InnoDB;;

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
) ENGINE=InnoDB;;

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
) ENGINE=InnoDB;;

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
) ENGINE=InnoDB;;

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
) ENGINE=InnoDB;;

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
) ENGINE=InnoDB;;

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
) ENGINE=InnoDB;;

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
) ENGINE=InnoDB;;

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
) ENGINE=InnoDB;;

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
) ENGINE=InnoDB;;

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
) ENGINE=InnoDB;;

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
) ENGINE=InnoDB;;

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
) ENGINE=InnoDB;;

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
) ENGINE=InnoDB;;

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
) ENGINE=InnoDB;;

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
) ENGINE=InnoDB;;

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
) ENGINE=InnoDB;;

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
) ENGINE=InnoDB;;

CREATE TABLE role_permissions (
  role_id BIGINT UNSIGNED NOT NULL,
  permission_id BIGINT UNSIGNED NOT NULL,
  granted_at DATETIME(3) NOT NULL DEFAULT CURRENT_TIMESTAMP(3),
  PRIMARY KEY (role_id, permission_id),
  CONSTRAINT fk_role_permissions_role FOREIGN KEY (role_id)
    REFERENCES roles(id),
  CONSTRAINT fk_role_permissions_permission FOREIGN KEY (permission_id)
    REFERENCES permissions(id)
) ENGINE=InnoDB;;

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
) ENGINE=InnoDB;;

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
) ENGINE=InnoDB;;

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
) ENGINE=InnoDB;;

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
) ENGINE=InnoDB;;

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
) ENGINE=InnoDB;;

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
) ENGINE=InnoDB;;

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
) ENGINE=InnoDB;;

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
) ENGINE=InnoDB;;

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
) ENGINE=InnoDB;;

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
) ENGINE=InnoDB;;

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
) ENGINE=InnoDB;;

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
) ENGINE=InnoDB;;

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
) ENGINE=InnoDB;;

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
) ENGINE=InnoDB;;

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
) ENGINE=InnoDB;;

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
) ENGINE=InnoDB;;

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
) ENGINE=InnoDB;;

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
) ENGINE=InnoDB;;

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
) ENGINE=InnoDB;;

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
) ENGINE=InnoDB;;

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
) ENGINE=InnoDB;;

CREATE TABLE appointment_services (
  id BIGINT UNSIGNED AUTO_INCREMENT PRIMARY KEY,
  appointment_id BIGINT UNSIGNED NOT NULL,
  service_id BIGINT UNSIGNED NULL,
  service_description VARCHAR(180) NOT NULL,
  notes VARCHAR(500) NULL,
  CONSTRAINT fk_appointment_services_appointment FOREIGN KEY
    (appointment_id) REFERENCES appointments(id)
) ENGINE=InnoDB;;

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
) ENGINE=InnoDB;;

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
) ENGINE=InnoDB;;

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
) ENGINE=InnoDB;;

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
) ENGINE=InnoDB;;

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
) ENGINE=InnoDB;;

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
) ENGINE=InnoDB;;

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
) ENGINE=InnoDB;;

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
) ENGINE=InnoDB;;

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
) ENGINE=InnoDB;;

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
) ENGINE=InnoDB;;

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
) ENGINE=InnoDB;;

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
) ENGINE=InnoDB;;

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
) ENGINE=InnoDB;;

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
) ENGINE=InnoDB;;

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
) ENGINE=InnoDB;;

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
) ENGINE=InnoDB;;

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
) ENGINE=InnoDB;;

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
) ENGINE=InnoDB;;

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
) ENGINE=InnoDB;;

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
) ENGINE=InnoDB;;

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
) ENGINE=InnoDB;;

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
) ENGINE=InnoDB;;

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
) ENGINE=InnoDB;;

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
) ENGINE=InnoDB;;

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
) ENGINE=InnoDB;;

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
) ENGINE=InnoDB;;

INSERT INTO schema_migrations (version, description)
VALUES ('001_initial_schema', 'Initial CareBridge HIS schema: 68 tables')
ON DUPLICATE KEY UPDATE description = VALUES(description);
