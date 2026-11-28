component output="false" {
    variables.datasource = "CareBridgeDSN";

    public any function init(string datasource="CareBridgeDSN") output="false" {
        variables.datasource = arguments.datasource;
        return this;
    }

    private void function requirePermission(required array permissions, required string code) output="false" {
        if (arrayFindNoCase(arguments.permissions, arguments.code) EQ 0) {
            throw(type="CareBridge.Security.Forbidden", message="You are not authorised to perform this action.");
        }
    }

    private void function audit(required numeric organisationId, required numeric userId,
        required string action, required string entityType, numeric facilityId=0,
        numeric entityId=0, string description="") output="false" {
        queryExecute(
            "INSERT INTO audit_logs (organisation_id, facility_id, user_id, action, entity_type, entity_id, description, ip_address)
             VALUES (:org, :facility, :userId, :action, :entity, :entityId, :description, :ip)",
            {
                org={value=arguments.organisationId,cfsqltype="cf_sql_bigint"},
                facility={value=arguments.facilityId, null=(arguments.facilityId LTE 0), cfsqltype="cf_sql_bigint"},
                userId={value=arguments.userId,cfsqltype="cf_sql_bigint"},
                action={value=arguments.action,cfsqltype="cf_sql_varchar"},
                entity={value=arguments.entityType,cfsqltype="cf_sql_varchar"},
                entityId={value=arguments.entityId, null=(arguments.entityId LTE 0), cfsqltype="cf_sql_bigint"},
                description={value=left(arguments.description,500),cfsqltype="cf_sql_varchar"},
                ip={value=left(cgi.remote_addr,45),cfsqltype="cf_sql_varchar"}
            },
            {datasource=variables.datasource}
        );
    }

    public query function listFacilities(required numeric organisationId, required array permissions) output="false" {
        requirePermission(arguments.permissions, "NETWORK.FACILITIES.VIEW");
        return queryExecute(
            "SELECT id, facility_code, name, facility_type, address_line_1, city, province, country_code, telephone, email, status, created_at
             FROM facilities WHERE organisation_id=:org ORDER BY name",
            {org={value=arguments.organisationId,cfsqltype="cf_sql_bigint"}},
            {datasource=variables.datasource}
        );
    }

    public struct function getFacility(required numeric organisationId, required numeric facilityId,
        required array permissions, required boolean isNetworkAdmin, required array assignedFacilities) output="false" {
        var permitted=false;
        var i=0;
        var q=queryNew("id");
        if (arguments.isNetworkAdmin && arrayFindNoCase(arguments.permissions,"NETWORK.FACILITIES.VIEW")) {
            permitted=true;
        } else {
            for (i=1;i LTE arrayLen(arguments.assignedFacilities);i=i+1) {
                if (val(arguments.assignedFacilities[i].id) EQ arguments.facilityId) permitted=true;
            }
            if (!permitted || arrayFindNoCase(arguments.permissions,"FACILITIES.SETTINGS.VIEW") EQ 0) {
                throw(type="CareBridge.Security.Forbidden",message="You are not authorised to view this facility.");
            }
        }
        q=queryExecute(
            "SELECT id, organisation_id, facility_code, name, facility_type, address_line_1, address_line_2, city, province, country_code, telephone, email, status, created_at, updated_at
             FROM facilities WHERE id=:facility AND organisation_id=:org LIMIT 1",
            {facility={value=arguments.facilityId,cfsqltype="cf_sql_bigint"},org={value=arguments.organisationId,cfsqltype="cf_sql_bigint"}},
            {datasource=variables.datasource}
        );
        if (q.recordCount NEQ 1) throw(type="CareBridge.Facility.NotFound",message="Facility not found.");
        return {
            id=q.id[1], organisationId=q.organisation_id[1], facilityCode=q.facility_code[1],
            name=q.name[1], facilityType=q.facility_type[1], addressLine1=q.address_line_1[1],
            addressLine2=q.address_line_2[1], city=q.city[1], province=q.province[1],
            countryCode=q.country_code[1], telephone=q.telephone[1], email=q.email[1], status=q.status[1]
        };
    }

    public numeric function saveFacility(required struct data, required numeric organisationId,
        required numeric userId, required array permissions, boolean isUpdate=false) output="false" {
        var facilityId=0;
        var idQuery=queryNew("new_id","bigint");
        var code=ucase(trim(arguments.data.facilityCode));
        var name=trim(arguments.data.name);
        var facilityType=ucase(trim(arguments.data.facilityType));
        var allowedTypes="HOSPITAL,CLINIC,MEDICAL_CENTRE";
        if (arrayFindNoCase(arguments.permissions, arguments.isUpdate ? "NETWORK.FACILITIES.UPDATE" : "NETWORK.FACILITIES.CREATE") EQ 0) {
            throw(type="CareBridge.Security.Forbidden",message="You are not authorised to manage network facilities.");
        }
        if (!len(code) || len(code) GT 30 || !len(name) || len(name) GT 180 || !listFindNoCase(allowedTypes,facilityType)) {
            throw(type="CareBridge.Validation.Facility",message="Enter a facility code, name and supported facility type.");
        }
        if (structKeyExists(arguments.data,"facilityId")) facilityId=val(arguments.data.facilityId);
        transaction {
            if (facilityId GT 0) {
                queryExecute(
                    "UPDATE facilities SET name=:name, facility_type=:type, address_line_1=:a1, address_line_2=:a2, city=:city, province=:province, country_code=:country, telephone=:telephone, email=:email, updated_at=CURRENT_TIMESTAMP(3)
                     WHERE id=:id AND organisation_id=:org",
                    {
                        name={value=name,cfsqltype="cf_sql_varchar"},type={value=facilityType,cfsqltype="cf_sql_varchar"},
                        a1={value=trim(arguments.data.addressLine1),null=!len(trim(arguments.data.addressLine1)),cfsqltype="cf_sql_varchar"},
                        a2={value=trim(arguments.data.addressLine2),null=!len(trim(arguments.data.addressLine2)),cfsqltype="cf_sql_varchar"},
                        city={value=trim(arguments.data.city),null=!len(trim(arguments.data.city)),cfsqltype="cf_sql_varchar"},
                        province={value=trim(arguments.data.province),null=!len(trim(arguments.data.province)),cfsqltype="cf_sql_varchar"},
                        country={value=ucase(trim(arguments.data.countryCode)),null=!len(trim(arguments.data.countryCode)),cfsqltype="cf_sql_char"},
                        telephone={value=trim(arguments.data.telephone),null=!len(trim(arguments.data.telephone)),cfsqltype="cf_sql_varchar"},
                        email={value=trim(arguments.data.email),null=!len(trim(arguments.data.email)),cfsqltype="cf_sql_varchar"},
                        id={value=facilityId,cfsqltype="cf_sql_bigint"},org={value=arguments.organisationId,cfsqltype="cf_sql_bigint"}
                    },{datasource=variables.datasource}
                );
                audit(organisationId=arguments.organisationId,userId=arguments.userId,action="FACILITY_UPDATED",entityType="FACILITY",facilityId=facilityId,entityId=facilityId,description="Facility details updated.");
            } else {
                queryExecute(
                    "INSERT INTO facilities (organisation_id,facility_code,name,facility_type,address_line_1,address_line_2,city,province,country_code,telephone,email,status)
                     VALUES (:org,:code,:name,:type,:a1,:a2,:city,:province,:country,:telephone,:email,'ACTIVE')",
                    {
                        org={value=arguments.organisationId,cfsqltype="cf_sql_bigint"},code={value=code,cfsqltype="cf_sql_varchar"},
                        name={value=name,cfsqltype="cf_sql_varchar"},type={value=facilityType,cfsqltype="cf_sql_varchar"},
                        a1={value=trim(arguments.data.addressLine1),null=!len(trim(arguments.data.addressLine1)),cfsqltype="cf_sql_varchar"},
                        a2={value=trim(arguments.data.addressLine2),null=!len(trim(arguments.data.addressLine2)),cfsqltype="cf_sql_varchar"},
                        city={value=trim(arguments.data.city),null=!len(trim(arguments.data.city)),cfsqltype="cf_sql_varchar"},
                        province={value=trim(arguments.data.province),null=!len(trim(arguments.data.province)),cfsqltype="cf_sql_varchar"},
                        country={value=ucase(trim(arguments.data.countryCode)),null=!len(trim(arguments.data.countryCode)),cfsqltype="cf_sql_char"},
                        telephone={value=trim(arguments.data.telephone),null=!len(trim(arguments.data.telephone)),cfsqltype="cf_sql_varchar"},
                        email={value=trim(arguments.data.email),null=!len(trim(arguments.data.email)),cfsqltype="cf_sql_varchar"}
                    },{datasource=variables.datasource}
                );
                idQuery=queryExecute("SELECT LAST_INSERT_ID() AS new_id",{},{datasource=variables.datasource});
                facilityId=idQuery.new_id[1];
                audit(organisationId=arguments.organisationId,userId=arguments.userId,action="FACILITY_CREATED",entityType="FACILITY",facilityId=facilityId,entityId=facilityId,description="Facility created.");
            }
        }
        return facilityId;
    }

    public void function setFacilityStatus(required numeric organisationId, required numeric facilityId,
        required numeric userId, required string status, required array permissions) output="false" {
        if (arrayFindNoCase(arguments.permissions,"NETWORK.FACILITIES.UPDATE") EQ 0)
            throw(type="CareBridge.Security.Forbidden",message="You are not authorised to change facility status.");
        if (!listFindNoCase("ACTIVE,INACTIVE,SUSPENDED",arguments.status))
            throw(type="CareBridge.Validation.Status",message="Invalid facility status.");
        transaction {
            queryExecute("UPDATE facilities SET status=:status, updated_at=CURRENT_TIMESTAMP(3) WHERE id=:id AND organisation_id=:org",
                {status={value=arguments.status,cfsqltype="cf_sql_varchar"},id={value=arguments.facilityId,cfsqltype="cf_sql_bigint"},org={value=arguments.organisationId,cfsqltype="cf_sql_bigint"}},
                {datasource=variables.datasource});
            audit(organisationId=arguments.organisationId,userId=arguments.userId,action="FACILITY_STATUS_CHANGED",entityType="FACILITY",facilityId=arguments.facilityId,entityId=arguments.facilityId,description="Facility status changed to " & arguments.status & ".");
        }
    }
}