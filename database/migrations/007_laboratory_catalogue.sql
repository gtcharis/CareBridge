-- CareBridge HIS — Batch 07 laboratory catalogue and facility setup
-- MySQL 8.0 / CareBridgeDSN. Idempotent: safe to re-run.
-- Synthetic demonstration catalogue only. Reference ranges are intentionally
-- left NULL; this package does not provide clinically validated ranges.

SET @cb_org_id := (SELECT id FROM organisations WHERE organisation_code='CB-DEMO' LIMIT 1);

-- Catalogue configuration permission.
INSERT INTO permissions (permission_code,module_name,resource_name,action_name,description)
SELECT 'LABORATORY.CATALOGUE.MANAGE','LABORATORY','CATALOGUE','MANAGE','Configure organisation laboratory catalogue and facility availability'
WHERE NOT EXISTS (SELECT 1 FROM permissions WHERE permission_code='LABORATORY.CATALOGUE.MANAGE');

-- Network and facility administrators may configure the catalogue for an
-- authorised facility. The page/service still enforces active facility scope.
INSERT INTO role_permissions (role_id,permission_id,granted_at)
SELECT r.id,p.id,CURRENT_TIMESTAMP(3)
FROM roles r
JOIN permissions p ON p.permission_code='LABORATORY.CATALOGUE.MANAGE'
WHERE r.organisation_id=@cb_org_id
  AND r.role_code IN ('NETWORK_ADMIN','FACILITY_ADMIN')
  AND NOT EXISTS (
    SELECT 1 FROM role_permissions rp
    WHERE rp.role_id=r.id AND rp.permission_id=p.id
  );

-- Organisation-wide synthetic test catalogue. No diagnostic interpretation
-- or clinical reference ranges are asserted by these fixtures.
INSERT INTO lab_tests
  (organisation_id,test_code,test_name,specimen_type,result_type,default_unit,reference_range_text,status)
SELECT @cb_org_id,v.test_code,v.test_name,v.specimen_type,v.result_type,v.default_unit,NULL,'ACTIVE'
FROM (
  SELECT 'FBC' test_code,'Full blood count (demo)' test_name,'EDTA whole blood' specimen_type,'TEXT' result_type,NULL default_unit
  UNION ALL SELECT 'GLU-RAND','Blood glucose — random (demo)','Fluoride plasma','NUMERIC','mmol/L'
  UNION ALL SELECT 'HBA1C','HbA1c (demo)','EDTA whole blood','NUMERIC','%'
  UNION ALL SELECT 'MAL-RDT','Malaria rapid test (demo)','Whole blood','TEXT',NULL
  UNION ALL SELECT 'UR-DIP','Urine dipstick (demo)','Urine','TEXT',NULL
  UNION ALL SELECT 'PREG-UR','Urine pregnancy test (demo)','Urine','TEXT',NULL
  UNION ALL SELECT 'BGRP','ABO and Rh blood group (demo)','EDTA whole blood','TEXT',NULL
  UNION ALL SELECT 'STOOL-MIC','Stool microscopy (demo)','Stool','TEXT',NULL
  UNION ALL SELECT 'RENAL','Renal function panel (demo)','Serum','TEXT',NULL
  UNION ALL SELECT 'LFT','Liver function panel (demo)','Serum','TEXT',NULL
  UNION ALL SELECT 'LIPID','Lipid profile (demo)','Serum','TEXT',NULL
  UNION ALL SELECT 'THYROID','Thyroid function panel (demo)','Serum','TEXT',NULL
) v
WHERE @cb_org_id IS NOT NULL
  AND NOT EXISTS (
    SELECT 1 FROM lab_tests t
    WHERE t.organisation_id=@cb_org_id AND t.test_code=v.test_code
  );

-- Enable core point-of-care / routine demonstration tests at all active
-- facilities. Extended panels are enabled at the hospital only.
INSERT INTO facility_lab_tests
  (organisation_id,facility_id,lab_test_id,enabled,local_turnaround_hours,local_reference_range)
SELECT f.organisation_id,f.id,t.id,1,
       CASE WHEN f.facility_type='HOSPITAL' THEN 24 ELSE 48 END,
       NULL
FROM facilities f
JOIN lab_tests t ON t.organisation_id=f.organisation_id AND t.status='ACTIVE'
WHERE f.organisation_id=@cb_org_id
  AND f.status='ACTIVE'
  AND (
    t.test_code IN ('FBC','GLU-RAND','HBA1C','MAL-RDT','UR-DIP','PREG-UR','BGRP','STOOL-MIC')
    OR (f.facility_type='HOSPITAL' AND t.test_code IN ('RENAL','LFT','LIPID','THYROID'))
  )
  AND NOT EXISTS (
    SELECT 1 FROM facility_lab_tests flt
    WHERE flt.facility_id=f.id AND flt.lab_test_id=t.id
  );

-- Verify organisation was found; fail loudly if this is the wrong database.
SELECT @cb_org_id AS seeded_organisation_id;
SELECT COUNT(*) AS catalogue_tests FROM lab_tests WHERE organisation_id=@cb_org_id;
SELECT f.name AS facility,COUNT(*) AS enabled_tests
FROM facility_lab_tests flt
JOIN facilities f ON f.id=flt.facility_id AND f.organisation_id=flt.organisation_id
WHERE flt.organisation_id=@cb_org_id AND flt.enabled=1
GROUP BY f.id,f.name ORDER BY f.id;
