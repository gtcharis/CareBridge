component output="false" {

    variables.datasource = "CareBridgeDSN";
    variables.passwordService = "";

    public any function init(string datasource="CareBridgeDSN") output="false" {
        variables.datasource = arguments.datasource;
        variables.passwordService = new components.PasswordService();
        return this;
    }

    private void function requirePermission(required array permissions, required string permissionCode) output="false" {
        if (arrayFindNoCase(arguments.permissions, arguments.permissionCode) EQ 0) {
            throw(type="CareBridge.Security.Forbidden", message="You are not authorised to perform this user administration action.");
        }
    }

    private void function audit(required numeric organisationId, required numeric actorId,
        required string action, required numeric targetUserId, required string description,
        numeric facilityId=0, struct beforeData={}, struct afterData={}) output="false" {
        var remoteAddress="";
        if (structKeyExists(cgi,"remote_addr")) remoteAddress=cgi.remote_addr;
        queryExecute(
            "INSERT INTO audit_logs (organisation_id, facility_id, user_id, action, entity_type, entity_id, description, before_data, after_data, ip_address)
             VALUES (:org, :facility, :actor, :action, 'USER', :target, :description, :beforeData, :afterData, :ip)",
            {
                org={value=arguments.organisationId,cfsqltype="cf_sql_bigint"},
                facility={value=arguments.facilityId,null=(arguments.facilityId LTE 0),cfsqltype="cf_sql_bigint"},
                actor={value=arguments.actorId,cfsqltype="cf_sql_bigint"},
                action={value=arguments.action,cfsqltype="cf_sql_varchar"},
                target={value=arguments.targetUserId,cfsqltype="cf_sql_bigint"},
                description={value=arguments.description,cfsqltype="cf_sql_varchar"},
                beforeData={value=serializeJSON(arguments.beforeData),null=(structIsEmpty(arguments.beforeData)),cfsqltype="cf_sql_longvarchar"},
                afterData={value=serializeJSON(arguments.afterData),null=(structIsEmpty(arguments.afterData)),cfsqltype="cf_sql_longvarchar"},
                ip={value=remoteAddress,null=!len(remoteAddress),cfsqltype="cf_sql_varchar"}
            },
            {datasource=variables.datasource}
        );
    }

    private void function assertUserScope(required numeric organisationId, required numeric targetUserId,
        required boolean isNetworkAdmin, required array assignedFacilities, numeric facilityId=0) output="false" {
        var q = queryExecute(
            "SELECT id FROM users WHERE id=:uid AND organisation_id=:org",
            {uid={value=arguments.targetUserId,cfsqltype="cf_sql_bigint"},org={value=arguments.organisationId,cfsqltype="cf_sql_bigint"}},
            {datasource=variables.datasource}
        );
        if (q.recordCount NEQ 1) throw(type="CareBridge.User.NotFound",message="The selected user was not found.");
        if (!arguments.isNetworkAdmin) {
            if (arguments.facilityId LTE 0) throw(type="CareBridge.Security.Forbidden",message="A facility context is required.");
            var allowed=false;
            for (var f in arguments.assignedFacilities) {
                if (val(f.id) EQ arguments.facilityId) allowed=true;
            }
            if (!allowed) throw(type="CareBridge.Security.Forbidden",message="You cannot administer users outside your assigned facilities.");
            var qMembership=queryExecute(
                "SELECT id FROM user_facility_assignments WHERE user_id=:uid AND organisation_id=:org AND facility_id=:fid AND revoked_at IS NULL LIMIT 1",
                {uid={value=arguments.targetUserId,cfsqltype="cf_sql_bigint"},org={value=arguments.organisationId,cfsqltype="cf_sql_bigint"},fid={value=arguments.facilityId,cfsqltype="cf_sql_bigint"}},
                {datasource=variables.datasource}
            );
            if (qMembership.recordCount EQ 0) throw(type="CareBridge.Security.Forbidden",message="The selected user is not assigned to this facility.");
        }
    }

    public query function listUsers(required numeric organisationId, required array permissions,
        boolean isNetworkAdmin=false, numeric facilityId=0, array assignedFacilities=[]) output="false" {
        if (arguments.isNetworkAdmin) {
            requirePermission(arguments.permissions,"NETWORK.USERS.VIEW");
            return queryExecute(
                "SELECT u.id,u.username,u.email,u.first_name,u.last_name,u.telephone,u.status,u.failed_login_count,u.locked_until,u.last_login_at,u.created_at,
                    (SELECT COUNT(*) FROM user_role_assignments ura WHERE ura.user_id=u.id AND ura.organisation_id=u.organisation_id AND ura.revoked_at IS NULL) AS active_roles,
                    (SELECT COUNT(*) FROM user_facility_assignments ufa WHERE ufa.user_id=u.id AND ufa.organisation_id=u.organisation_id AND ufa.revoked_at IS NULL) AS active_facilities
                 FROM users u WHERE u.organisation_id=:org ORDER BY u.last_name,u.first_name",
                {org={value=arguments.organisationId,cfsqltype="cf_sql_bigint"}},
                {datasource=variables.datasource}
            );
        }
        requirePermission(arguments.permissions,"FACILITIES.USERS.VIEW");
        if (arguments.facilityId LTE 0) throw(type="CareBridge.Security.Forbidden",message="Select a facility workspace to manage facility users.");
        var permitted=false;
        for (var f in arguments.assignedFacilities) if (val(f.id) EQ arguments.facilityId) permitted=true;
        if (!permitted) throw(type="CareBridge.Security.Forbidden",message="Facility access denied.");
        return queryExecute(
            "SELECT DISTINCT u.id,u.username,u.email,u.first_name,u.last_name,u.telephone,u.status,u.failed_login_count,u.locked_until,u.last_login_at,u.created_at,
                (SELECT COUNT(*) FROM user_role_assignments ura WHERE ura.user_id=u.id AND ura.organisation_id=u.organisation_id AND ura.revoked_at IS NULL) AS active_roles,
                (SELECT COUNT(*) FROM user_facility_assignments ufa WHERE ufa.user_id=u.id AND ufa.organisation_id=u.organisation_id AND ufa.revoked_at IS NULL) AS active_facilities
             FROM users u INNER JOIN user_facility_assignments ufa ON ufa.user_id=u.id AND ufa.organisation_id=u.organisation_id
             WHERE u.organisation_id=:org AND ufa.facility_id=:fid AND ufa.revoked_at IS NULL ORDER BY u.last_name,u.first_name",
            {org={value=arguments.organisationId,cfsqltype="cf_sql_bigint"},fid={value=arguments.facilityId,cfsqltype="cf_sql_bigint"}},
            {datasource=variables.datasource}
        );
    }

    public query function listRoles(required numeric organisationId) output="false" {
        return queryExecute(
            "SELECT id,role_code,role_name,description FROM roles WHERE organisation_id=:org AND status='ACTIVE' ORDER BY role_name",
            {org={value=arguments.organisationId,cfsqltype="cf_sql_bigint"}},
            {datasource=variables.datasource}
        );
    }

    public query function listFacilities(required numeric organisationId, required boolean isNetworkAdmin, required array assignedFacilities, numeric activeFacilityId=0) output="false" {
        if (arguments.isNetworkAdmin) {
            return queryExecute("SELECT id,facility_code,name FROM facilities WHERE organisation_id=:org AND status='ACTIVE' ORDER BY name",
                {org={value=arguments.organisationId,cfsqltype="cf_sql_bigint"}},{datasource=variables.datasource});
        }
        if (arguments.activeFacilityId LTE 0) return queryNew("id,facility_code,name","integer,varchar,varchar");
        var permitted=false;
        for (var f in arguments.assignedFacilities) if (val(f.id) EQ arguments.activeFacilityId) permitted=true;
        if (!permitted) throw(type="CareBridge.Security.Forbidden",message="Facility access denied.");
        return queryExecute("SELECT id,facility_code,name FROM facilities WHERE organisation_id=:org AND status='ACTIVE' AND id=:fid ORDER BY name",
            {org={value=arguments.organisationId,cfsqltype="cf_sql_bigint"},fid={value=arguments.activeFacilityId,cfsqltype="cf_sql_bigint"}},{datasource=variables.datasource});
    }

    public query function listDepartments(required numeric organisationId, required numeric facilityId) output="false" {
        return queryExecute("SELECT id,department_code,name FROM departments WHERE organisation_id=:org AND facility_id=:fid AND status='ACTIVE' ORDER BY name",
            {org={value=arguments.organisationId,cfsqltype="cf_sql_bigint"},fid={value=arguments.facilityId,cfsqltype="cf_sql_bigint"}},{datasource=variables.datasource});
    }

    public query function getUserRoles(required numeric organisationId, required numeric userId, numeric facilityScope=0, boolean networkScope=true) output="false" {
        return queryExecute(
            "SELECT ura.id AS assignment_id, r.id AS role_id, r.role_code,r.role_name,ura.facility_id,f.name AS facility_name,ura.assigned_at
             FROM user_role_assignments ura INNER JOIN roles r ON r.id=ura.role_id AND r.organisation_id=ura.organisation_id
             LEFT JOIN facilities f ON f.id=ura.facility_id AND f.organisation_id=ura.organisation_id
             WHERE ura.organisation_id=:org AND ura.user_id=:uid AND ura.revoked_at IS NULL AND (:scopeAll=1 OR ura.facility_id=:scopeFacility) ORDER BY r.role_name,f.name",
            {org={value=arguments.organisationId,cfsqltype="cf_sql_bigint"},uid={value=arguments.userId,cfsqltype="cf_sql_bigint"},scopeAll={value=arguments.networkScope ? 1 : 0,cfsqltype="cf_sql_integer"},scopeFacility={value=arguments.facilityScope,null=(arguments.facilityScope LTE 0),cfsqltype="cf_sql_bigint"}},
            {datasource=variables.datasource}
        );
    }

    public query function getUserFacilities(required numeric organisationId, required numeric userId, numeric facilityScope=0, boolean networkScope=true) output="false" {
        return queryExecute(
            "SELECT ufa.id AS assignment_id,f.id AS facility_id,f.facility_code,f.name,ufa.assigned_at
             FROM user_facility_assignments ufa INNER JOIN facilities f ON f.id=ufa.facility_id AND f.organisation_id=ufa.organisation_id
             WHERE ufa.organisation_id=:org AND ufa.user_id=:uid AND ufa.revoked_at IS NULL AND (:scopeAll=1 OR ufa.facility_id=:scopeFacility) ORDER BY f.name",
            {org={value=arguments.organisationId,cfsqltype="cf_sql_bigint"},uid={value=arguments.userId,cfsqltype="cf_sql_bigint"},scopeAll={value=arguments.networkScope ? 1 : 0,cfsqltype="cf_sql_integer"},scopeFacility={value=arguments.facilityScope,null=(arguments.facilityScope LTE 0),cfsqltype="cf_sql_bigint"}},
            {datasource=variables.datasource}
        );
    }

    public query function getUserDepartments(required numeric organisationId, required numeric userId, numeric facilityScope=0, boolean networkScope=true) output="false" {
        return queryExecute(
            "SELECT uda.id AS assignment_id,d.id AS department_id,d.department_code,d.name AS department_name,f.id AS facility_id,f.name AS facility_name,uda.assigned_at
             FROM user_department_assignments uda
             INNER JOIN departments d ON d.id=uda.department_id AND d.facility_id=uda.facility_id AND d.organisation_id=uda.organisation_id
             INNER JOIN facilities f ON f.id=uda.facility_id AND f.organisation_id=uda.organisation_id
             WHERE uda.organisation_id=:org AND uda.user_id=:uid AND uda.revoked_at IS NULL AND (:scopeAll=1 OR uda.facility_id=:scopeFacility) ORDER BY f.name,d.name",
            {org={value=arguments.organisationId,cfsqltype="cf_sql_bigint"},uid={value=arguments.userId,cfsqltype="cf_sql_bigint"},scopeAll={value=arguments.networkScope ? 1 : 0,cfsqltype="cf_sql_integer"},scopeFacility={value=arguments.facilityScope,null=(arguments.facilityScope LTE 0),cfsqltype="cf_sql_bigint"}},
            {datasource=variables.datasource}
        );
    }

    public numeric function saveUser(required numeric organisationId, required numeric actorId,
        required string username, required string email, required string firstName, required string lastName,
        required array permissions, string telephone="", string temporaryPassword="", numeric userId=0,
        boolean isNetworkAdmin=false, numeric facilityId=0, array assignedFacilities=[]) output="false" {

        if (arguments.isNetworkAdmin) requirePermission(arguments.permissions,"NETWORK.USERS.MANAGE");
        else {
            requirePermission(arguments.permissions,"FACILITIES.USERS.MANAGE");
            if (arguments.facilityId LTE 0) throw(type="CareBridge.Security.Forbidden",message="A facility workspace is required.");
        }
        if (!reFind("^[A-Za-z0-9._-]{3,80}$",trim(arguments.username))) throw(type="CareBridge.Validation.Username",message="Username must be 3-80 characters and use letters, numbers, dots, underscores or hyphens.");
        if (!isValid("email",trim(arguments.email))) throw(type="CareBridge.Validation.Email",message="Enter a valid email address.");
        if (!len(trim(arguments.firstName)) OR !len(trim(arguments.lastName))) throw(type="CareBridge.Validation.Name",message="First and last names are required.");
        if (arguments.userId GT 0) {
            if (arguments.userId EQ arguments.actorId) throw(type="CareBridge.Security.SelfChange",message="You cannot edit your own account through user administration.");
            assertUserScope(arguments.organisationId,arguments.userId,arguments.isNetworkAdmin,arguments.assignedFacilities,arguments.facilityId);
            queryExecute(
                "UPDATE users SET username=:username,email=:email,first_name=:first,last_name=:last,telephone=:telephone,updated_at=CURRENT_TIMESTAMP(3)
                 WHERE id=:uid AND organisation_id=:org",
                {username={value=trim(arguments.username),cfsqltype="cf_sql_varchar"},email={value=trim(arguments.email),cfsqltype="cf_sql_varchar"},
                 first={value=trim(arguments.firstName),cfsqltype="cf_sql_varchar"},last={value=trim(arguments.lastName),cfsqltype="cf_sql_varchar"},
                 telephone={value=trim(arguments.telephone),null=!len(trim(arguments.telephone)),cfsqltype="cf_sql_varchar"},
                 uid={value=arguments.userId,cfsqltype="cf_sql_bigint"},org={value=arguments.organisationId,cfsqltype="cf_sql_bigint"}},
                {datasource=variables.datasource}
            );
            audit(arguments.organisationId,arguments.actorId,"USER_PROFILE_UPDATED",arguments.userId,"User profile updated.",arguments.facilityId,{}, {username=trim(arguments.username),email=trim(arguments.email),firstName=trim(arguments.firstName),lastName=trim(arguments.lastName)});
            return arguments.userId;
        }
        if (len(arguments.temporaryPassword) LT 12) throw(type="CareBridge.Validation.Password",message="Temporary password must contain at least 12 characters.");
        var hash=variables.passwordService.hashPassword(arguments.temporaryPassword);
        var newId=0;
        transaction {
            queryExecute(
                "INSERT INTO users (organisation_id,username,email,password_hash,first_name,last_name,telephone,status)
                 VALUES (:org,:username,:email,:hash,:first,:last,:telephone,'ACTIVE')",
                {org={value=arguments.organisationId,cfsqltype="cf_sql_bigint"},username={value=trim(arguments.username),cfsqltype="cf_sql_varchar"},
                 email={value=trim(arguments.email),cfsqltype="cf_sql_varchar"},hash={value=hash,cfsqltype="cf_sql_varchar"},
                 first={value=trim(arguments.firstName),cfsqltype="cf_sql_varchar"},last={value=trim(arguments.lastName),cfsqltype="cf_sql_varchar"},
                 telephone={value=trim(arguments.telephone),null=!len(trim(arguments.telephone)),cfsqltype="cf_sql_varchar"}},
                {datasource=variables.datasource}
            );
            var qid=queryExecute("SELECT LAST_INSERT_ID() AS id",{},{datasource=variables.datasource});
            newId=qid.id[1];
            audit(arguments.organisationId,arguments.actorId,"USER_CREATED",newId,"User account created.",arguments.facilityId,{}, {username=trim(arguments.username),email=trim(arguments.email)});
        }
        return newId;
    }


    private void function protectLastNetworkAdmin(required numeric organisationId, required numeric targetUserId) output="false" {
        queryExecute("SELECT id FROM organisations WHERE id=:org FOR UPDATE",
            {org={value=arguments.organisationId,cfsqltype="cf_sql_bigint"}},
            {datasource=variables.datasource}
        );
        var qTarget=queryExecute(
            "SELECT COUNT(*) AS total FROM user_role_assignments ura
             INNER JOIN roles r ON r.id=ura.role_id AND r.organisation_id=ura.organisation_id
             WHERE ura.organisation_id=:org AND ura.user_id=:uid AND ura.revoked_at IS NULL
               AND ura.facility_id IS NULL AND r.role_code='NETWORK_ADMIN'",
            {org={value=arguments.organisationId,cfsqltype="cf_sql_bigint"},uid={value=arguments.targetUserId,cfsqltype="cf_sql_bigint"}},
            {datasource=variables.datasource}
        );
        if (qTarget.total[1] GT 0) {
            var qCount=queryExecute(
                "SELECT COUNT(DISTINCT ura.user_id) AS total FROM user_role_assignments ura
                 INNER JOIN roles r ON r.id=ura.role_id AND r.organisation_id=ura.organisation_id
                 INNER JOIN users u ON u.id=ura.user_id AND u.organisation_id=ura.organisation_id
                 WHERE ura.organisation_id=:org AND ura.revoked_at IS NULL AND ura.facility_id IS NULL
                   AND r.role_code='NETWORK_ADMIN' AND r.status='ACTIVE' AND u.status='ACTIVE'",
                {org={value=arguments.organisationId,cfsqltype="cf_sql_bigint"}},
                {datasource=variables.datasource}
            );
            if (qCount.total[1] LTE 1) throw(type="CareBridge.Security.LastNetworkAdmin",message="The organisation must retain at least one active Network Administrator.");
        }
    }

    public void function setUserStatus(required numeric organisationId, required numeric actorId, required numeric targetUserId,
        required string status, required array permissions, boolean isNetworkAdmin=false, numeric facilityId=0, array assignedFacilities=[]) output="false" {
        if (arguments.targetUserId EQ arguments.actorId) throw(type="CareBridge.Security.SelfChange",message="You cannot suspend or deactivate your own account.");
        if (arguments.isNetworkAdmin) requirePermission(arguments.permissions,"NETWORK.USERS.MANAGE");
        else { requirePermission(arguments.permissions,"FACILITIES.USERS.MANAGE"); assertUserScope(arguments.organisationId,arguments.targetUserId,false,arguments.assignedFacilities,arguments.facilityId); }
        if (!listFindNoCase("ACTIVE,INACTIVE,SUSPENDED",arguments.status)) throw(type="CareBridge.Validation.Status",message="Invalid account status.");
        transaction {
            if (arguments.status NEQ "ACTIVE") protectLastNetworkAdmin(arguments.organisationId,arguments.targetUserId);
            queryExecute("UPDATE users SET status=:status,failed_login_count=0,locked_until=NULL,updated_at=CURRENT_TIMESTAMP(3) WHERE id=:uid AND organisation_id=:org",
                {status={value=arguments.status,cfsqltype="cf_sql_varchar"},uid={value=arguments.targetUserId,cfsqltype="cf_sql_bigint"},org={value=arguments.organisationId,cfsqltype="cf_sql_bigint"}},
                {datasource=variables.datasource});
            if (arguments.status NEQ "ACTIVE") {
                queryExecute("UPDATE user_sessions SET revoked_at=CURRENT_TIMESTAMP(3) WHERE user_id=:uid AND revoked_at IS NULL",
                    {uid={value=arguments.targetUserId,cfsqltype="cf_sql_bigint"}},{datasource=variables.datasource});
            }
            audit(arguments.organisationId,arguments.actorId,"USER_STATUS_CHANGED",arguments.targetUserId,"User status changed to "&arguments.status&".",arguments.facilityId);
        }
    }

    public void function assignFacility(required numeric organisationId, required numeric actorId, required numeric targetUserId,
        required numeric facilityId, required array permissions, boolean isNetworkAdmin=false, numeric activeFacilityId=0, array assignedFacilities=[]) output="false" {
        if (arguments.isNetworkAdmin) requirePermission(arguments.permissions,"NETWORK.USERS.MANAGE");
        else { requirePermission(arguments.permissions,"FACILITIES.USERS.MANAGE"); if (arguments.facilityId NEQ arguments.activeFacilityId) throw(type="CareBridge.Security.Forbidden",message="Facility administrators may only assign users to their active facility."); }
        if (arguments.targetUserId EQ arguments.actorId) throw(type="CareBridge.Security.SelfChange",message="You cannot change your own facility assignments.");
        var qf=queryExecute("SELECT id FROM facilities WHERE id=:fid AND organisation_id=:org AND status='ACTIVE'",
            {fid={value=arguments.facilityId,cfsqltype="cf_sql_bigint"},org={value=arguments.organisationId,cfsqltype="cf_sql_bigint"}},{datasource=variables.datasource});
        if (qf.recordCount NEQ 1) throw(type="CareBridge.Facility.NotFound",message="Facility not found.");
        var qu=queryExecute("SELECT id FROM users WHERE id=:uid AND organisation_id=:org",
            {uid={value=arguments.targetUserId,cfsqltype="cf_sql_bigint"},org={value=arguments.organisationId,cfsqltype="cf_sql_bigint"}},{datasource=variables.datasource});
        if (qu.recordCount NEQ 1) throw(type="CareBridge.User.NotFound",message="User not found.");
        var qa=queryExecute("SELECT id FROM user_facility_assignments WHERE user_id=:uid AND facility_id=:fid AND organisation_id=:org AND revoked_at IS NULL",
            {uid={value=arguments.targetUserId,cfsqltype="cf_sql_bigint"},fid={value=arguments.facilityId,cfsqltype="cf_sql_bigint"},org={value=arguments.organisationId,cfsqltype="cf_sql_bigint"}},{datasource=variables.datasource});
        if (!qa.recordCount) {
            transaction {
                queryExecute("INSERT INTO user_facility_assignments (organisation_id,user_id,facility_id,assigned_by) VALUES (:org,:uid,:fid,:actor)",
                    {org={value=arguments.organisationId,cfsqltype="cf_sql_bigint"},uid={value=arguments.targetUserId,cfsqltype="cf_sql_bigint"},fid={value=arguments.facilityId,cfsqltype="cf_sql_bigint"},actor={value=arguments.actorId,cfsqltype="cf_sql_bigint"}},{datasource=variables.datasource});
                audit(arguments.organisationId,arguments.actorId,"USER_FACILITY_ASSIGNED",arguments.targetUserId,"User assigned to facility.",arguments.facilityId);
            }
        }
    }

    public void function revokeFacility(required numeric organisationId, required numeric actorId, required numeric targetUserId,
        required numeric facilityId, required array permissions, boolean isNetworkAdmin=false, numeric activeFacilityId=0) output="false" {
        if (arguments.targetUserId EQ arguments.actorId) throw(type="CareBridge.Security.SelfChange",message="You cannot change your own facility assignments.");
        if (arguments.isNetworkAdmin) requirePermission(arguments.permissions,"NETWORK.USERS.MANAGE");
        else { requirePermission(arguments.permissions,"FACILITIES.USERS.MANAGE"); if (arguments.facilityId NEQ arguments.activeFacilityId OR arguments.activeFacilityId LTE 0) throw(type="CareBridge.Security.Forbidden",message="Facility scope mismatch."); }
        transaction {
            queryExecute("UPDATE user_facility_assignments SET revoked_at=CURRENT_TIMESTAMP(3) WHERE user_id=:uid AND facility_id=:fid AND organisation_id=:org AND revoked_at IS NULL",
                {uid={value=arguments.targetUserId,cfsqltype="cf_sql_bigint"},fid={value=arguments.facilityId,cfsqltype="cf_sql_bigint"},org={value=arguments.organisationId,cfsqltype="cf_sql_bigint"}},{datasource=variables.datasource});
            queryExecute("UPDATE user_department_assignments SET revoked_at=CURRENT_TIMESTAMP(3) WHERE user_id=:uid AND facility_id=:fid AND organisation_id=:org AND revoked_at IS NULL",
                {uid={value=arguments.targetUserId,cfsqltype="cf_sql_bigint"},fid={value=arguments.facilityId,cfsqltype="cf_sql_bigint"},org={value=arguments.organisationId,cfsqltype="cf_sql_bigint"}},{datasource=variables.datasource});
            queryExecute("UPDATE user_role_assignments SET revoked_at=CURRENT_TIMESTAMP(3),revoked_by=:actor WHERE user_id=:uid AND facility_id=:fid AND organisation_id=:org AND revoked_at IS NULL",
                {actor={value=arguments.actorId,cfsqltype="cf_sql_bigint"},uid={value=arguments.targetUserId,cfsqltype="cf_sql_bigint"},fid={value=arguments.facilityId,cfsqltype="cf_sql_bigint"},org={value=arguments.organisationId,cfsqltype="cf_sql_bigint"}},{datasource=variables.datasource});
            audit(arguments.organisationId,arguments.actorId,"USER_FACILITY_REVOKED",arguments.targetUserId,"Facility access revoked.",arguments.facilityId);
        }
    }

    public void function assignRole(required numeric organisationId, required numeric actorId, required numeric targetUserId,
        required numeric roleId, required array permissions, numeric facilityId=0, boolean isNetworkAdmin=false, numeric activeFacilityId=0) output="false" {
        if (arguments.targetUserId EQ arguments.actorId) throw(type="CareBridge.Security.SelfChange",message="You cannot change your own role assignments.");
        if (arguments.isNetworkAdmin) requirePermission(arguments.permissions,"NETWORK.USERS.MANAGE");
        else { requirePermission(arguments.permissions,"FACILITIES.USERS.MANAGE"); if (arguments.facilityId LTE 0 OR arguments.facilityId NEQ arguments.activeFacilityId) throw(type="CareBridge.Security.Forbidden",message="Facility scope mismatch."); }
        var qr=queryExecute("SELECT id,role_code FROM roles WHERE id=:rid AND organisation_id=:org AND status='ACTIVE'",
            {rid={value=arguments.roleId,cfsqltype="cf_sql_bigint"},org={value=arguments.organisationId,cfsqltype="cf_sql_bigint"}},{datasource=variables.datasource});
        if (qr.recordCount NEQ 1) throw(type="CareBridge.Role.NotFound",message="Role not found.");
        if (qr.role_code[1] EQ "NETWORK_ADMIN" AND (!arguments.isNetworkAdmin OR arguments.facilityId GT 0))
            throw(type="CareBridge.Security.Forbidden",message="Network Administrator can only be assigned by a Network Administrator as a network-scoped role.");
        if (qr.role_code[1] NEQ "NETWORK_ADMIN" AND arguments.facilityId LTE 0)
            throw(type="CareBridge.Validation.RoleScope",message="Select a facility for this role assignment.");
        if (!arguments.isNetworkAdmin AND listFindNoCase("NETWORK_ADMIN,FACILITY_ADMIN",qr.role_code[1]))
            throw(type="CareBridge.Security.Forbidden",message="Facility administrators cannot assign administrative roles.");
        var qu=queryExecute("SELECT id FROM users WHERE id=:uid AND organisation_id=:org",
            {uid={value=arguments.targetUserId,cfsqltype="cf_sql_bigint"},org={value=arguments.organisationId,cfsqltype="cf_sql_bigint"}},{datasource=variables.datasource});
        if (!qu.recordCount) throw(type="CareBridge.User.NotFound",message="User not found.");
        if (arguments.facilityId GT 0) {
            var qf=queryExecute("SELECT id FROM user_facility_assignments WHERE user_id=:uid AND facility_id=:fid AND organisation_id=:org AND revoked_at IS NULL",
                {uid={value=arguments.targetUserId,cfsqltype="cf_sql_bigint"},fid={value=arguments.facilityId,cfsqltype="cf_sql_bigint"},org={value=arguments.organisationId,cfsqltype="cf_sql_bigint"}},{datasource=variables.datasource});
            if (!qf.recordCount) throw(type="CareBridge.Validation.FacilityAssignment",message="Assign the user to this facility before assigning a facility role.");
        }
        var qdup=queryExecute("SELECT id FROM user_role_assignments WHERE user_id=:uid AND role_id=:rid AND organisation_id=:org AND ((facility_id=:fid) OR (facility_id IS NULL AND :fidNull=0)) AND revoked_at IS NULL",
            {uid={value=arguments.targetUserId,cfsqltype="cf_sql_bigint"},rid={value=arguments.roleId,cfsqltype="cf_sql_bigint"},org={value=arguments.organisationId,cfsqltype="cf_sql_bigint"},fid={value=arguments.facilityId,null=(arguments.facilityId LTE 0),cfsqltype="cf_sql_bigint"},fidNull={value=arguments.facilityId,cfsqltype="cf_sql_integer"}},
            {datasource=variables.datasource});
        if (!qdup.recordCount) {
            transaction {
                queryExecute("INSERT INTO user_role_assignments (organisation_id,user_id,role_id,facility_id,assigned_by) VALUES (:org,:uid,:rid,:fid,:actor)",
                    {org={value=arguments.organisationId,cfsqltype="cf_sql_bigint"},uid={value=arguments.targetUserId,cfsqltype="cf_sql_bigint"},rid={value=arguments.roleId,cfsqltype="cf_sql_bigint"},fid={value=arguments.facilityId,null=(arguments.facilityId LTE 0),cfsqltype="cf_sql_bigint"},actor={value=arguments.actorId,cfsqltype="cf_sql_bigint"}},{datasource=variables.datasource});
                audit(arguments.organisationId,arguments.actorId,"USER_ROLE_ASSIGNED",arguments.targetUserId,"Role "&qr.role_code[1]&" assigned.",arguments.facilityId);
            }
        }
    }

    public void function revokeRole(required numeric organisationId, required numeric actorId, required numeric assignmentId,
        required numeric targetUserId, required array permissions, boolean isNetworkAdmin=false, numeric activeFacilityId=0) output="false" {
        if (arguments.targetUserId EQ arguments.actorId) throw(type="CareBridge.Security.SelfChange",message="You cannot revoke your own role assignments.");
        if (arguments.isNetworkAdmin) requirePermission(arguments.permissions,"NETWORK.USERS.MANAGE");
        else requirePermission(arguments.permissions,"FACILITIES.USERS.MANAGE");
        var q=queryExecute("SELECT ura.id,ura.facility_id,r.role_code FROM user_role_assignments ura INNER JOIN roles r ON r.id=ura.role_id AND r.organisation_id=ura.organisation_id WHERE ura.id=:aid AND ura.user_id=:uid AND ura.organisation_id=:org AND ura.revoked_at IS NULL",
            {aid={value=arguments.assignmentId,cfsqltype="cf_sql_bigint"},uid={value=arguments.targetUserId,cfsqltype="cf_sql_bigint"},org={value=arguments.organisationId,cfsqltype="cf_sql_bigint"}},{datasource=variables.datasource});
        if (!q.recordCount) throw(type="CareBridge.Role.NotFound",message="Active role assignment not found.");
        if (!arguments.isNetworkAdmin AND (isNull(q.facility_id[1]) OR val(q.facility_id[1]) NEQ arguments.activeFacilityId OR listFindNoCase("NETWORK_ADMIN,FACILITY_ADMIN",q.role_code[1])))
            throw(type="CareBridge.Security.Forbidden",message="You cannot revoke this role assignment.");
        transaction {
            if (q.role_code[1] EQ "NETWORK_ADMIN") protectLastNetworkAdmin(arguments.organisationId,arguments.targetUserId);
            queryExecute("UPDATE user_role_assignments SET revoked_at=CURRENT_TIMESTAMP(3),revoked_by=:actor WHERE id=:id AND revoked_at IS NULL",
                {actor={value=arguments.actorId,cfsqltype="cf_sql_bigint"},id={value=arguments.assignmentId,cfsqltype="cf_sql_bigint"}},{datasource=variables.datasource});
            audit(arguments.organisationId,arguments.actorId,"USER_ROLE_REVOKED",arguments.targetUserId,"Role "&q.role_code[1]&" revoked.",arguments.activeFacilityId);
        }
    }

    public void function assignDepartment(required numeric organisationId, required numeric actorId, required numeric targetUserId,
        required numeric facilityId, required numeric departmentId, required array permissions, boolean isNetworkAdmin=false, numeric activeFacilityId=0) output="false" {
        if (arguments.isNetworkAdmin) requirePermission(arguments.permissions,"NETWORK.USERS.MANAGE");
        else { requirePermission(arguments.permissions,"FACILITIES.USERS.MANAGE"); if (arguments.facilityId NEQ arguments.activeFacilityId) throw(type="CareBridge.Security.Forbidden",message="Facility scope mismatch."); }
        if (arguments.targetUserId EQ arguments.actorId) throw(type="CareBridge.Security.SelfChange",message="You cannot change your own department assignments.");
        var qd=queryExecute("SELECT id FROM departments WHERE id=:did AND facility_id=:fid AND organisation_id=:org AND status='ACTIVE'",
            {did={value=arguments.departmentId,cfsqltype="cf_sql_bigint"},fid={value=arguments.facilityId,cfsqltype="cf_sql_bigint"},org={value=arguments.organisationId,cfsqltype="cf_sql_bigint"}},{datasource=variables.datasource});
        if (!qd.recordCount) throw(type="CareBridge.Department.NotFound",message="Department not found in this facility.");
        var qf=queryExecute("SELECT id FROM user_facility_assignments WHERE user_id=:uid AND facility_id=:fid AND organisation_id=:org AND revoked_at IS NULL",
            {uid={value=arguments.targetUserId,cfsqltype="cf_sql_bigint"},fid={value=arguments.facilityId,cfsqltype="cf_sql_bigint"},org={value=arguments.organisationId,cfsqltype="cf_sql_bigint"}},{datasource=variables.datasource});
        if (!qf.recordCount) throw(type="CareBridge.Validation.FacilityAssignment",message="Assign the user to this facility first.");
        var qa=queryExecute("SELECT id FROM user_department_assignments WHERE user_id=:uid AND facility_id=:fid AND department_id=:did AND organisation_id=:org AND revoked_at IS NULL",
            {uid={value=arguments.targetUserId,cfsqltype="cf_sql_bigint"},fid={value=arguments.facilityId,cfsqltype="cf_sql_bigint"},did={value=arguments.departmentId,cfsqltype="cf_sql_bigint"},org={value=arguments.organisationId,cfsqltype="cf_sql_bigint"}},{datasource=variables.datasource});
        if (!qa.recordCount) {
            transaction {
                queryExecute("INSERT INTO user_department_assignments (organisation_id,facility_id,user_id,department_id,assigned_by) VALUES (:org,:fid,:uid,:did,:actor)",
                    {org={value=arguments.organisationId,cfsqltype="cf_sql_bigint"},fid={value=arguments.facilityId,cfsqltype="cf_sql_bigint"},uid={value=arguments.targetUserId,cfsqltype="cf_sql_bigint"},did={value=arguments.departmentId,cfsqltype="cf_sql_bigint"},actor={value=arguments.actorId,cfsqltype="cf_sql_bigint"}},{datasource=variables.datasource});
                audit(arguments.organisationId,arguments.actorId,"USER_DEPARTMENT_ASSIGNED",arguments.targetUserId,"Department assignment created.",arguments.facilityId);
            }
        }
    }

    public void function revokeDepartment(required numeric organisationId, required numeric actorId, required numeric assignmentId,
        required numeric targetUserId, required array permissions, boolean isNetworkAdmin=false, numeric activeFacilityId=0) output="false" {
        if (arguments.targetUserId EQ arguments.actorId) throw(type="CareBridge.Security.SelfChange",message="You cannot change your own department assignments.");
        if (arguments.isNetworkAdmin) requirePermission(arguments.permissions,"NETWORK.USERS.MANAGE");
        else { requirePermission(arguments.permissions,"FACILITIES.USERS.MANAGE"); if (arguments.activeFacilityId LTE 0) throw(type="CareBridge.Security.Forbidden",message="Facility context required."); }
        var q=queryExecute("SELECT id,facility_id FROM user_department_assignments WHERE id=:aid AND user_id=:uid AND organisation_id=:org AND revoked_at IS NULL",
            {aid={value=arguments.assignmentId,cfsqltype="cf_sql_bigint"},uid={value=arguments.targetUserId,cfsqltype="cf_sql_bigint"},org={value=arguments.organisationId,cfsqltype="cf_sql_bigint"}},{datasource=variables.datasource});
        if (!q.recordCount) throw(type="CareBridge.Department.NotFound",message="Active department assignment not found.");
        if (!arguments.isNetworkAdmin AND val(q.facility_id[1]) NEQ arguments.activeFacilityId) throw(type="CareBridge.Security.Forbidden",message="Facility scope mismatch.");
        transaction {
            queryExecute("UPDATE user_department_assignments SET revoked_at=CURRENT_TIMESTAMP(3) WHERE id=:aid AND revoked_at IS NULL",
                {aid={value=arguments.assignmentId,cfsqltype="cf_sql_bigint"}},{datasource=variables.datasource});
            audit(arguments.organisationId,arguments.actorId,"USER_DEPARTMENT_REVOKED",arguments.targetUserId,"Department assignment revoked.",val(q.facility_id[1]));
        }
    }

    public void function updateUserProfile(required numeric organisationId, required numeric actorId, required numeric targetUserId,
        required string email, required string firstName, required string lastName, required array permissions,
        string telephone="", boolean isNetworkAdmin=false, numeric facilityId=0, array assignedFacilities=[]) output="false" {
        if (arguments.targetUserId EQ arguments.actorId) throw(type="CareBridge.Security.SelfChange",message="You cannot edit your own account through user administration.");
        if (arguments.isNetworkAdmin) requirePermission(arguments.permissions,"NETWORK.USERS.MANAGE");
        else { requirePermission(arguments.permissions,"FACILITIES.USERS.MANAGE"); assertUserScope(arguments.organisationId,arguments.targetUserId,false,arguments.assignedFacilities,arguments.facilityId); }
        if (!isValid("email",trim(arguments.email)) OR !len(trim(arguments.firstName)) OR !len(trim(arguments.lastName)))
            throw(type="CareBridge.Validation.Profile",message="Provide a valid email address, first name and last name.");
        queryExecute("UPDATE users SET email=:email,first_name=:first,last_name=:last,telephone=:telephone,updated_at=CURRENT_TIMESTAMP(3) WHERE id=:uid AND organisation_id=:org",
            {email={value=trim(arguments.email),cfsqltype="cf_sql_varchar"},first={value=trim(arguments.firstName),cfsqltype="cf_sql_varchar"},last={value=trim(arguments.lastName),cfsqltype="cf_sql_varchar"},telephone={value=trim(arguments.telephone),null=!len(trim(arguments.telephone)),cfsqltype="cf_sql_varchar"},uid={value=arguments.targetUserId,cfsqltype="cf_sql_bigint"},org={value=arguments.organisationId,cfsqltype="cf_sql_bigint"}},
            {datasource=variables.datasource});
        audit(arguments.organisationId,arguments.actorId,"USER_PROFILE_UPDATED",arguments.targetUserId,"User profile updated.",arguments.facilityId);
    }

    public void function resetUserPassword(required numeric organisationId, required numeric actorId, required numeric targetUserId,
        required string newPassword, required array permissions, boolean isNetworkAdmin=false, numeric facilityId=0, array assignedFacilities=[]) output="false" {
        if (arguments.targetUserId EQ arguments.actorId) throw(type="CareBridge.Security.SelfChange",message="Use your own account password workflow to change your password.");
        if (arguments.isNetworkAdmin) requirePermission(arguments.permissions,"NETWORK.USERS.MANAGE");
        else { requirePermission(arguments.permissions,"FACILITIES.USERS.MANAGE"); assertUserScope(arguments.organisationId,arguments.targetUserId,false,arguments.assignedFacilities,arguments.facilityId); }
        if (len(arguments.newPassword) LT 12) throw(type="CareBridge.Validation.Password",message="New password must contain at least 12 characters.");
        var newHash=variables.passwordService.hashPassword(arguments.newPassword);
        transaction {
            queryExecute("UPDATE users SET password_hash=:hash,failed_login_count=0,locked_until=NULL,updated_at=CURRENT_TIMESTAMP(3) WHERE id=:uid AND organisation_id=:org",
                {hash={value=newHash,cfsqltype="cf_sql_varchar"},uid={value=arguments.targetUserId,cfsqltype="cf_sql_bigint"},org={value=arguments.organisationId,cfsqltype="cf_sql_bigint"}},
                {datasource=variables.datasource});
            queryExecute("UPDATE user_sessions SET revoked_at=CURRENT_TIMESTAMP(3) WHERE user_id=:uid AND revoked_at IS NULL",
                {uid={value=arguments.targetUserId,cfsqltype="cf_sql_bigint"}},{datasource=variables.datasource});
            audit(arguments.organisationId,arguments.actorId,"USER_PASSWORD_RESET",arguments.targetUserId,"User password reset by an authorised administrator.",arguments.facilityId);
        }
    }

    public void function unlockUser(required numeric organisationId, required numeric actorId, required numeric targetUserId,
        required array permissions, boolean isNetworkAdmin=false, numeric facilityId=0, array assignedFacilities=[]) output="false" {
        if (arguments.targetUserId EQ arguments.actorId) throw(type="CareBridge.Security.SelfChange",message="You cannot unlock your own account through user administration.");
        if (arguments.isNetworkAdmin) requirePermission(arguments.permissions,"NETWORK.USERS.MANAGE");
        else { requirePermission(arguments.permissions,"FACILITIES.USERS.MANAGE"); assertUserScope(arguments.organisationId,arguments.targetUserId,false,arguments.assignedFacilities,arguments.facilityId); }
        queryExecute("UPDATE users SET failed_login_count=0,locked_until=NULL,updated_at=CURRENT_TIMESTAMP(3) WHERE id=:uid AND organisation_id=:org AND status='ACTIVE'",
            {uid={value=arguments.targetUserId,cfsqltype="cf_sql_bigint"},org={value=arguments.organisationId,cfsqltype="cf_sql_bigint"}},
            {datasource=variables.datasource});
        audit(arguments.organisationId,arguments.actorId,"USER_UNLOCKED",arguments.targetUserId,"User login lockout cleared.",arguments.facilityId);
    }

}
