component output="false" {
    variables.datasource = "CareBridgeDSN";

    public any function init(string datasource="CareBridgeDSN") output="false" {
        variables.datasource=arguments.datasource;
        return this;
    }

    private void function requireFacilityAccess(required numeric organisationId, required numeric facilityId,
        required boolean isNetworkAdmin, required array assignedFacilities) output="false" {
        var allowed=arguments.isNetworkAdmin;
        var i=0;
        for (i=1;i LTE arrayLen(arguments.assignedFacilities);i=i+1) {
            if (val(arguments.assignedFacilities[i].id) EQ arguments.facilityId) allowed=true;
        }
        if (!allowed) throw(type="CareBridge.Security.Forbidden",message="You are not authorised to manage this facility.");
    }

    public query function listDepartments(required numeric organisationId, required numeric facilityId,
        required boolean isNetworkAdmin, required array assignedFacilities) output="false" {
        requireFacilityAccess(arguments.organisationId,arguments.facilityId,arguments.isNetworkAdmin,arguments.assignedFacilities);
        return queryExecute(
            "SELECT d.id,d.department_code,d.name,d.status,
                    (SELECT COUNT(*) FROM service_units su WHERE su.department_id=d.id AND su.status='ACTIVE') AS active_units
             FROM departments d
             WHERE d.organisation_id=:org AND d.facility_id=:facility
             ORDER BY d.name",
            {org={value=arguments.organisationId,cfsqltype="cf_sql_bigint"},facility={value=arguments.facilityId,cfsqltype="cf_sql_bigint"}},
            {datasource=variables.datasource}
        );
    }

    public numeric function saveDepartment(required numeric organisationId, required numeric facilityId,
        required numeric userId, required string departmentCode, required string name,
        required array permissions, required boolean isNetworkAdmin, required array assignedFacilities,
        numeric departmentId=0) output="false" {
        var code=ucase(trim(arguments.departmentCode));
        var label=trim(arguments.name);
        var requiredPermission=(arguments.departmentId GT 0 ? "FACILITIES.DEPARTMENTS.UPDATE" : "FACILITIES.DEPARTMENTS.CREATE");
        var newId=arguments.departmentId;
        var idQ=queryNew("new_id","bigint");
        if (arrayFindNoCase(arguments.permissions,requiredPermission) EQ 0)
            throw(type="CareBridge.Security.Forbidden",message="You are not authorised to manage departments.");
        requireFacilityAccess(arguments.organisationId,arguments.facilityId,arguments.isNetworkAdmin,arguments.assignedFacilities);
        if (!len(code) || len(code) GT 30 || !len(label) || len(label) GT 120)
            throw(type="CareBridge.Validation.Department",message="Department code and name are required.");
        transaction {
            if (arguments.departmentId GT 0) {
                queryExecute(
                    "UPDATE departments SET department_code=:code,name=:name WHERE id=:id AND organisation_id=:org AND facility_id=:facility",
                    {code={value=code,cfsqltype="cf_sql_varchar"},name={value=label,cfsqltype="cf_sql_varchar"},
                     id={value=arguments.departmentId,cfsqltype="cf_sql_bigint"},org={value=arguments.organisationId,cfsqltype="cf_sql_bigint"},facility={value=arguments.facilityId,cfsqltype="cf_sql_bigint"}},
                    {datasource=variables.datasource}
                );
                queryExecute(
                    "INSERT INTO audit_logs (organisation_id,facility_id,user_id,action,entity_type,entity_id,description,ip_address)
                     VALUES (:org,:facility,:userId,'DEPARTMENT_UPDATED','DEPARTMENT',:entityId,'Department details updated.',:ip)",
                    {org={value=arguments.organisationId,cfsqltype="cf_sql_bigint"},facility={value=arguments.facilityId,cfsqltype="cf_sql_bigint"},
                     userId={value=arguments.userId,cfsqltype="cf_sql_bigint"},entityId={value=arguments.departmentId,cfsqltype="cf_sql_bigint"},
                     ip={value=left(cgi.remote_addr,45),cfsqltype="cf_sql_varchar"}},{datasource=variables.datasource}
                );
            } else {
                queryExecute(
                    "INSERT INTO departments (organisation_id,facility_id,department_code,name,status) VALUES (:org,:facility,:code,:name,'ACTIVE')",
                    {org={value=arguments.organisationId,cfsqltype="cf_sql_bigint"},facility={value=arguments.facilityId,cfsqltype="cf_sql_bigint"},
                     code={value=code,cfsqltype="cf_sql_varchar"},name={value=label,cfsqltype="cf_sql_varchar"}},
                    {datasource=variables.datasource}
                );
                idQ=queryExecute("SELECT LAST_INSERT_ID() AS new_id",{},{datasource=variables.datasource});
                newId=idQ.new_id[1];
                queryExecute(
                    "INSERT INTO audit_logs (organisation_id,facility_id,user_id,action,entity_type,entity_id,description,ip_address)
                     VALUES (:org,:facility,:userId,'DEPARTMENT_CREATED','DEPARTMENT',:entityId,'Department created.',:ip)",
                    {org={value=arguments.organisationId,cfsqltype="cf_sql_bigint"},facility={value=arguments.facilityId,cfsqltype="cf_sql_bigint"},
                     userId={value=arguments.userId,cfsqltype="cf_sql_bigint"},entityId={value=newId,cfsqltype="cf_sql_bigint"},
                     ip={value=left(cgi.remote_addr,45),cfsqltype="cf_sql_varchar"}},{datasource=variables.datasource}
                );
            }
        }
        return newId;
    }

    public void function setDepartmentStatus(required numeric organisationId, required numeric facilityId,
        required numeric departmentId, required numeric userId, required string status,
        required array permissions, required boolean isNetworkAdmin, required array assignedFacilities) output="false" {
        if (arrayFindNoCase(arguments.permissions,"FACILITIES.DEPARTMENTS.UPDATE") EQ 0)
            throw(type="CareBridge.Security.Forbidden",message="You are not authorised to change department status.");
        requireFacilityAccess(arguments.organisationId,arguments.facilityId,arguments.isNetworkAdmin,arguments.assignedFacilities);
        if (!listFindNoCase("ACTIVE,INACTIVE",arguments.status))
            throw(type="CareBridge.Validation.Status",message="Invalid department status.");
        transaction {
            queryExecute("UPDATE departments SET status=:status WHERE id=:id AND organisation_id=:org AND facility_id=:facility",
                {status={value=arguments.status,cfsqltype="cf_sql_varchar"},id={value=arguments.departmentId,cfsqltype="cf_sql_bigint"},
                 org={value=arguments.organisationId,cfsqltype="cf_sql_bigint"},facility={value=arguments.facilityId,cfsqltype="cf_sql_bigint"}},
                {datasource=variables.datasource});
            queryExecute(
                "INSERT INTO audit_logs (organisation_id,facility_id,user_id,action,entity_type,entity_id,description,ip_address)
                 VALUES (:org,:facility,:userId,'DEPARTMENT_STATUS_CHANGED','DEPARTMENT',:entityId,:description,:ip)",
                {org={value=arguments.organisationId,cfsqltype="cf_sql_bigint"},facility={value=arguments.facilityId,cfsqltype="cf_sql_bigint"},
                 userId={value=arguments.userId,cfsqltype="cf_sql_bigint"},entityId={value=arguments.departmentId,cfsqltype="cf_sql_bigint"},
                 description={value="Department status changed to " & arguments.status & ".",cfsqltype="cf_sql_varchar"},
                 ip={value=left(cgi.remote_addr,45),cfsqltype="cf_sql_varchar"}},{datasource=variables.datasource});
        }
    }

    public query function listServiceUnits(required numeric organisationId, required numeric facilityId,
        required numeric departmentId, required boolean isNetworkAdmin, required array assignedFacilities) output="false" {
        requireFacilityAccess(arguments.organisationId,arguments.facilityId,arguments.isNetworkAdmin,arguments.assignedFacilities);
        return queryExecute(
            "SELECT id,unit_code,name,status FROM service_units
             WHERE organisation_id=:org AND facility_id=:facility AND department_id=:department ORDER BY name",
            {org={value=arguments.organisationId,cfsqltype="cf_sql_bigint"},facility={value=arguments.facilityId,cfsqltype="cf_sql_bigint"},
             department={value=arguments.departmentId,cfsqltype="cf_sql_bigint"}},{datasource=variables.datasource}
        );
    }

    public numeric function saveServiceUnit(required numeric organisationId, required numeric facilityId,
        required numeric departmentId, required numeric userId, required string unitCode, required string name,
        required array permissions, required boolean isNetworkAdmin, required array assignedFacilities,
        numeric unitId=0) output="false" {
        var code=ucase(trim(arguments.unitCode));
        var label=trim(arguments.name);
        var newId=arguments.unitId;
        var idQ=queryNew("new_id","bigint");
        if (arrayFindNoCase(arguments.permissions,"FACILITIES.SERVICES.MANAGE") EQ 0)
            throw(type="CareBridge.Security.Forbidden",message="You are not authorised to manage service units.");
        requireFacilityAccess(arguments.organisationId,arguments.facilityId,arguments.isNetworkAdmin,arguments.assignedFacilities);
        if (!len(code) || len(code) GT 30 || !len(label) || len(label) GT 120)
            throw(type="CareBridge.Validation.ServiceUnit",message="Service-unit code and name are required.");
        transaction {
            if (arguments.unitId GT 0) {
                queryExecute("UPDATE service_units SET unit_code=:code,name=:name WHERE id=:id AND organisation_id=:org AND facility_id=:facility AND department_id=:department",
                    {code={value=code,cfsqltype="cf_sql_varchar"},name={value=label,cfsqltype="cf_sql_varchar"},
                     id={value=arguments.unitId,cfsqltype="cf_sql_bigint"},org={value=arguments.organisationId,cfsqltype="cf_sql_bigint"},
                     facility={value=arguments.facilityId,cfsqltype="cf_sql_bigint"},department={value=arguments.departmentId,cfsqltype="cf_sql_bigint"}},
                    {datasource=variables.datasource});
                newId=arguments.unitId;
                queryExecute("INSERT INTO audit_logs (organisation_id,facility_id,user_id,action,entity_type,entity_id,description,ip_address)
                    VALUES (:org,:facility,:userId,'SERVICE_UNIT_UPDATED','SERVICE_UNIT',:entityId,'Service unit updated.',:ip)",
                    {org={value=arguments.organisationId,cfsqltype="cf_sql_bigint"},facility={value=arguments.facilityId,cfsqltype="cf_sql_bigint"},
                     userId={value=arguments.userId,cfsqltype="cf_sql_bigint"},entityId={value=newId,cfsqltype="cf_sql_bigint"},
                     ip={value=left(cgi.remote_addr,45),cfsqltype="cf_sql_varchar"}},{datasource=variables.datasource});
            } else {
                queryExecute("INSERT INTO service_units (organisation_id,facility_id,department_id,unit_code,name,status)
                    VALUES (:org,:facility,:department,:code,:name,'ACTIVE')",
                    {org={value=arguments.organisationId,cfsqltype="cf_sql_bigint"},facility={value=arguments.facilityId,cfsqltype="cf_sql_bigint"},
                     department={value=arguments.departmentId,cfsqltype="cf_sql_bigint"},code={value=code,cfsqltype="cf_sql_varchar"},
                     name={value=label,cfsqltype="cf_sql_varchar"}},{datasource=variables.datasource});
                idQ=queryExecute("SELECT LAST_INSERT_ID() AS new_id",{},{datasource=variables.datasource});
                newId=idQ.new_id[1];
                queryExecute("INSERT INTO audit_logs (organisation_id,facility_id,user_id,action,entity_type,entity_id,description,ip_address)
                    VALUES (:org,:facility,:userId,'SERVICE_UNIT_CREATED','SERVICE_UNIT',:entityId,'Service unit created.',:ip)",
                    {org={value=arguments.organisationId,cfsqltype="cf_sql_bigint"},facility={value=arguments.facilityId,cfsqltype="cf_sql_bigint"},
                     userId={value=arguments.userId,cfsqltype="cf_sql_bigint"},entityId={value=newId,cfsqltype="cf_sql_bigint"},
                     ip={value=left(cgi.remote_addr,45),cfsqltype="cf_sql_varchar"}},{datasource=variables.datasource});
            }
        }
        return newId;
    }

    public void function setServiceUnitStatus(required numeric organisationId, required numeric facilityId,
        required numeric departmentId, required numeric unitId, required numeric userId, required string status,
        required array permissions, required boolean isNetworkAdmin, required array assignedFacilities) output="false" {
        if (arrayFindNoCase(arguments.permissions,"FACILITIES.SERVICES.MANAGE") EQ 0)
            throw(type="CareBridge.Security.Forbidden",message="You are not authorised to change service-unit status.");
        requireFacilityAccess(arguments.organisationId,arguments.facilityId,arguments.isNetworkAdmin,arguments.assignedFacilities);
        if (!listFindNoCase("ACTIVE,INACTIVE",arguments.status))
            throw(type="CareBridge.Validation.Status",message="Invalid service-unit status.");
        transaction {
            queryExecute("UPDATE service_units SET status=:status WHERE id=:id AND organisation_id=:org AND facility_id=:facility AND department_id=:department",
                {status={value=arguments.status,cfsqltype="cf_sql_varchar"},id={value=arguments.unitId,cfsqltype="cf_sql_bigint"},
                 org={value=arguments.organisationId,cfsqltype="cf_sql_bigint"},facility={value=arguments.facilityId,cfsqltype="cf_sql_bigint"},
                 department={value=arguments.departmentId,cfsqltype="cf_sql_bigint"}},{datasource=variables.datasource});
            queryExecute("INSERT INTO audit_logs (organisation_id,facility_id,user_id,action,entity_type,entity_id,description,ip_address)
                VALUES (:org,:facility,:userId,'SERVICE_UNIT_STATUS_CHANGED','SERVICE_UNIT',:entityId,:description,:ip)",
                {org={value=arguments.organisationId,cfsqltype="cf_sql_bigint"},facility={value=arguments.facilityId,cfsqltype="cf_sql_bigint"},
                 userId={value=arguments.userId,cfsqltype="cf_sql_bigint"},entityId={value=arguments.unitId,cfsqltype="cf_sql_bigint"},
                 description={value="Service unit status changed to "&arguments.status&".",cfsqltype="cf_sql_varchar"},
                 ip={value=left(cgi.remote_addr,45),cfsqltype="cf_sql_varchar"}},{datasource=variables.datasource});
        }
    }
}