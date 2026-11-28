-- ============================================================
-- CareBridge HIS
-- Migration: 005_rbac_permission_hardening
-- Purpose: Add facility administration and clinical amendment
--          permissions, then assign them to appropriate roles.
-- Database: MySQL 8.0+
-- ============================================================

START TRANSACTION;

-- ------------------------------------------------------------
-- 1. Add facility administration permissions
-- ------------------------------------------------------------

INSERT INTO permissions (
    permission_code,
    module_name,
    resource_name,
    action_name,
    description
)
VALUES
(
    'FACILITIES.DEPARTMENTS.CREATE',
    'FACILITIES',
    'DEPARTMENTS',
    'CREATE',
    'Create departments within an authorised facility'
),
(
    'FACILITIES.DEPARTMENTS.UPDATE',
    'FACILITIES',
    'DEPARTMENTS',
    'UPDATE',
    'Update departments within an authorised facility'
),
(
    'FACILITIES.DEPARTMENTS.VIEW',
    'FACILITIES',
    'DEPARTMENTS',
    'VIEW',
    'View departments within an authorised facility'
),
(
    'FACILITIES.SETTINGS.MANAGE',
    'FACILITIES',
    'SETTINGS',
    'MANAGE',
    'Manage settings for an authorised facility'
),
(
    'FACILITIES.SETTINGS.VIEW',
    'FACILITIES',
    'SETTINGS',
    'VIEW',
    'View settings for an authorised facility'
),
(
    'FACILITIES.MODULES.MANAGE',
    'FACILITIES',
    'MODULES',
    'MANAGE',
    'Configure enabled modules for an authorised facility'
),
(
    'FACILITIES.MODULES.VIEW',
    'FACILITIES',
    'MODULES',
    'VIEW',
    'View module configuration for an authorised facility'
),
(
    'FACILITIES.SERVICES.MANAGE',
    'FACILITIES',
    'SERVICES',
    'MANAGE',
    'Manage services available at an authorised facility'
),
(
    'FACILITIES.SERVICES.VIEW',
    'FACILITIES',
    'SERVICES',
    'VIEW',
    'View services configured for an authorised facility'
),
(
    'FACILITIES.MEDICATIONS.MANAGE',
    'FACILITIES',
    'MEDICATIONS',
    'MANAGE',
    'Manage facility-specific medication configuration'
),
(
    'FACILITIES.MEDICATIONS.VIEW',
    'FACILITIES',
    'MEDICATIONS',
    'VIEW',
    'View facility-specific medication configuration'
),
(
    'FACILITIES.USERS.MANAGE',
    'FACILITIES',
    'USERS',
    'MANAGE',
    'Manage user assignments within an authorised facility'
),
(
    'FACILITIES.USERS.VIEW',
    'FACILITIES',
    'USERS',
    'VIEW',
    'View users assigned to an authorised facility'
)

ON DUPLICATE KEY UPDATE
    description = VALUES(description);


-- ------------------------------------------------------------
-- 2. Add clinical amendment permissions
-- ------------------------------------------------------------

INSERT INTO permissions (
    permission_code,
    module_name,
    resource_name,
    action_name,
    description
)
VALUES
(
    'CLINICAL.AMENDMENTS.CREATE',
    'CLINICAL',
    'AMENDMENTS',
    'CREATE',
    'Create an amendment to an existing clinical record'
),
(
    'CLINICAL.AMENDMENTS.VIEW',
    'CLINICAL',
    'AMENDMENTS',
    'VIEW',
    'View clinical record amendment history'
)

ON DUPLICATE KEY UPDATE
    description = VALUES(description);


-- ------------------------------------------------------------
-- 3. Assign facility administration permissions
--
-- Network Administrator:
--   Facility administration across the network, subject
--   to the selected facility context.
--
-- Facility Administrator:
--   Facility administration within assigned facilities.
-- ------------------------------------------------------------

INSERT IGNORE INTO role_permissions (
    role_id,
    permission_id
)
SELECT
    r.id,
    p.id
FROM roles r
INNER JOIN permissions p
    ON p.permission_code IN (
        'FACILITIES.DEPARTMENTS.CREATE',
        'FACILITIES.DEPARTMENTS.UPDATE',
        'FACILITIES.DEPARTMENTS.VIEW',
        'FACILITIES.SETTINGS.MANAGE',
        'FACILITIES.SETTINGS.VIEW',
        'FACILITIES.MODULES.MANAGE',
        'FACILITIES.MODULES.VIEW',
        'FACILITIES.SERVICES.MANAGE',
        'FACILITIES.SERVICES.VIEW',
        'FACILITIES.MEDICATIONS.MANAGE',
        'FACILITIES.MEDICATIONS.VIEW',
        'FACILITIES.USERS.MANAGE',
        'FACILITIES.USERS.VIEW'
    )
WHERE r.organisation_id = 1
  AND r.role_code IN (
      'NETWORK_ADMIN',
      'FACILITY_ADMIN'
  );


-- ------------------------------------------------------------
-- 4. Assign clinical amendment permissions
--
-- Doctor:
--   May create and view amendments, subject to clinical
--   access and facility scope rules.
--
-- Medical Director:
--   May view amendment history.
--
-- Viewing amendment history does not grant permission
-- to alter or approve an amendment.
-- ------------------------------------------------------------

INSERT IGNORE INTO role_permissions (
    role_id,
    permission_id
)
SELECT
    r.id,
    p.id
FROM roles r
INNER JOIN permissions p
    ON p.permission_code IN (
        'CLINICAL.AMENDMENTS.CREATE',
        'CLINICAL.AMENDMENTS.VIEW'
    )
WHERE r.organisation_id = 1
  AND r.role_code = 'DOCTOR';


INSERT IGNORE INTO role_permissions (
    role_id,
    permission_id
)
SELECT
    r.id,
    p.id
FROM roles r
INNER JOIN permissions p
    ON p.permission_code = 'CLINICAL.AMENDMENTS.VIEW'
WHERE r.organisation_id = 1
  AND r.role_code = 'MEDICAL_DIRECTOR';


-- ------------------------------------------------------------
-- 5. Register migration
-- ------------------------------------------------------------

INSERT IGNORE INTO schema_migrations (
    version,
    description
)
VALUES (
    '005_rbac_permission_hardening',
    'Adds facility administration and clinical amendment permissions and role assignments'
);

COMMIT;