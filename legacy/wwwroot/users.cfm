<cfscript>
message=""; errorMessage=""; users=queryNew("id,username,email,first_name,last_name,telephone,status,active_roles,active_facilities","integer,varchar,varchar,varchar,varchar,varchar,varchar,integer,integer");
facilityId=structKeyExists(session,"activeFacilityId") ? val(session.activeFacilityId) : 0;
isNetworkWorkspace=structKeyExists(session,"workspaceType") AND session.workspaceType EQ "NETWORK";
try {
    if (!structKeyExists(session,"authenticated") OR !session.authenticated OR !structKeyExists(session,"authToken")) { location(url="login.cfm",addtoken=false); abort; }
    ss=new components.SessionService().init("CareBridgeDSN",30); persisted=ss.validateSession(session.authToken);
    if (!persisted.valid) { sessionInvalidate(); location(url="login.cfm",addtoken=false); abort; }
    session.userId=persisted.userId; session.organisationId=persisted.organisationId;
    az=new components.AuthorizationService().init("CareBridgeDSN"); access=az.getUserAccess(session.userId,session.organisationId);
    session.permissions=access.permissions; session.facilities=access.facilities; session.isNetworkAdmin=access.isNetworkAdmin;
    if (access.isNetworkAdmin) {
        if (arrayFindNoCase(access.permissions,"NETWORK.USERS.VIEW") EQ 0) throw(type="CareBridge.Security.Forbidden",message="User directory access denied.");
    } else {
        if (arrayFindNoCase(access.permissions,"FACILITIES.USERS.VIEW") EQ 0) throw(type="CareBridge.Security.Forbidden",message="User directory access denied.");
        if (isNetworkWorkspace OR facilityId LTE 0 OR !az.canAccessFacility(access,facilityId)) throw(type="CareBridge.Security.Forbidden",message="Select an authorised facility workspace.");
    }
    us=new components.UserAdministrationService().init("CareBridgeDSN");
    if (cgi.request_method EQ "POST") {
        if (!structKeyExists(form,"csrfToken") OR compare(form.csrfToken,session.csrfToken) NEQ 0) throw(type="CareBridge.Security.CSRF",message="Request verification failed.");
        if (structKeyExists(form,"actionType") AND form.actionType EQ "status") {
            us.setUserStatus(session.organisationId,session.userId,val(form.targetUserId),form.newStatus,access.permissions,access.isNetworkAdmin,facilityId,access.facilities);
            message="User account status updated.";
        } else {
            newId=us.saveUser(
                organisationId=session.organisationId, actorId=session.userId,
                username=form.username,email=form.email,firstName=form.firstName,lastName=form.lastName,
                telephone=structKeyExists(form,"telephone") ? form.telephone : "",
                temporaryPassword=structKeyExists(form,"temporaryPassword") ? form.temporaryPassword : "",
                userId=0,permissions=access.permissions,isNetworkAdmin=access.isNetworkAdmin,
                facilityId=facilityId,assignedFacilities=access.facilities
            );
            if (structKeyExists(form,"initialFacilityId") AND isNumeric(form.initialFacilityId) AND val(form.initialFacilityId) GT 0) {
                us.assignFacility(session.organisationId,session.userId,newId,val(form.initialFacilityId),access.permissions,access.isNetworkAdmin,facilityId,access.facilities);
                if (structKeyExists(form,"initialRoleId") AND isNumeric(form.initialRoleId) AND val(form.initialRoleId) GT 0) {
                    us.assignRole(organisationId=session.organisationId,actorId=session.userId,targetUserId=newId,roleId=val(form.initialRoleId),permissions=access.permissions,facilityId=val(form.initialFacilityId),isNetworkAdmin=access.isNetworkAdmin,activeFacilityId=facilityId);
                }
            }
            message="User account created. Review and complete the user's access assignments.";
        }
    }
    users=us.listUsers(session.organisationId,access.permissions,access.isNetworkAdmin,facilityId,access.facilities);
    roleRows=us.listRoles(session.organisationId);
    facilityRows=us.listFacilities(session.organisationId,access.isNetworkAdmin,access.facilities,facilityId);
} catch(any e) {
    if (structKeyExists(e,"type") AND e.type EQ "CareBridge.Security.Forbidden") errorMessage=e.message;
    else { writeLog(file="carebridge",type="error",text="Users page failed: "&e.type&" | "&e.message); errorMessage=structKeyExists(e,"message") ? e.message : "User administration could not be loaded."; }
}
</cfscript>
<!DOCTYPE html><html lang="en"><head><meta charset="UTF-8"><meta name="viewport" content="width=device-width,initial-scale=1"><title>Users & access | CareBridge HIS</title><link rel="stylesheet" href="assets/css/carebridge.css"><style>
.ua-wrap{max-width:1280px;margin:auto}.ua-card{background:#fff;border:1px solid #e3e9f0;border-radius:12px;padding:22px;margin:18px 0}.ua-grid{display:grid;grid-template-columns:repeat(3,minmax(0,1fr));gap:14px;align-items:end}.ua-field label{display:block;font-size:12px;font-weight:700;color:#52647c;margin-bottom:7px}.ua-field input,.ua-field select{width:100%;padding:11px;border:1px solid #ccd5e0;border-radius:7px;background:#fff}.ua-btn{padding:10px 14px;border:0;border-radius:7px;background:#174ea6;color:#fff;text-decoration:none;font-weight:600;cursor:pointer;display:inline-block}.ua-btn.light{background:#edf2f8;color:#263b57}.ua-table{width:100%;border-collapse:collapse}.ua-table th,.ua-table td{padding:12px;text-align:left;border-bottom:1px solid #edf0f4;font-size:14px}.ua-table th{font-size:11px;color:#66758a;text-transform:uppercase}.ua-alert{padding:12px 15px;border-radius:8px;background:#eaf5ee;color:#216b3b;margin:15px 0}.ua-alert.error{background:#fff2ed;color:#9b352b}.ua-status{padding:5px 9px;border-radius:20px;background:#e7f5ec;color:#216b3b;font-size:11px;font-weight:700}.ua-status.suspended,.ua-status.inactive{background:#fcebea;color:#9b352b}.ua-inline{display:inline}.ua-actions{display:flex;gap:7px;flex-wrap:wrap}@media(max-width:850px){.ua-grid{grid-template-columns:1fr}.ua-card{overflow-x:auto}.ua-table{min-width:850px}}
</style></head><body><div class="app-shell"><aside class="sidebar"><a class="brand" href="index.cfm"><span class="brand-mark">CB</span><span><strong>CareBridge</strong><small>HEALTH INFORMATION SYSTEM</small></span></a><div class="sidebar-label">ADMINISTRATION</div><nav class="main-nav"><a class="nav-link" href="facilities.cfm">Facilities</a><a class="nav-link" href="departments.cfm">Departments</a><a class="nav-link active" href="users.cfm">Users & access</a></nav><div class="sidebar-bottom"><span class="environment-pill">DEVELOPMENT DEMO</span></div></aside><main class="main-area"><header class="topbar"><button class="icon-button mobile-menu" id="menuToggle" type="button">☰</button><div class="breadcrumb">CareBridge <span>/</span><strong>Users & access</strong></div><div class="topbar-actions"><a class="switch-link" href="workspace.cfm">Switch workspace</a><form method="post" action="logout.cfm" class="logout-form"><input type="hidden" name="csrfToken" value="<cfoutput>#encodeForHTMLAttribute(session.csrfToken)#</cfoutput>"><button class="text-button" type="submit">Sign out</button></form></div></header><section class="page-content"><div class="ua-wrap"><div class="page-heading"><div><div class="eyebrow">IDENTITY & ACCESS ADMINISTRATION</div><h1>Users & access</h1><p>Manage user accounts and their organisation, facility, role and department access.</p></div></div>
<cfif len(message)><div class="ua-alert"><cfoutput>#encodeForHTML(message)#</cfoutput></div></cfif><cfif len(errorMessage)><div class="ua-alert error"><cfoutput>#encodeForHTML(errorMessage)#</cfoutput></div></cfif>
<cfif !len(errorMessage)>
<div class="ua-card"><h2>Create user account</h2><form method="post" action="users.cfm"><input type="hidden" name="csrfToken" value="<cfoutput>#encodeForHTMLAttribute(session.csrfToken)#</cfoutput>"><div class="ua-grid">
<div class="ua-field"><label>Username *</label><input name="username" maxlength="80" required pattern="[A-Za-z0-9._-]{3,80}"></div>
<div class="ua-field"><label>Email *</label><input type="email" name="email" maxlength="180" required></div>
<div class="ua-field"><label>Temporary password * (minimum 12 characters)</label><input type="password" name="temporaryPassword" minlength="12" required autocomplete="new-password"></div>
<div class="ua-field"><label>First name *</label><input name="firstName" maxlength="100" required></div>
<div class="ua-field"><label>Last name *</label><input name="lastName" maxlength="100" required></div>
<div class="ua-field"><label>Telephone</label><input name="telephone" maxlength="40"></div>
<div class="ua-field"><label>Initial facility assignment</label><select name="initialFacilityId"><option value="0">Select facility</option><cfoutput query="facilityRows"><option value="#id#">#encodeForHTML(name)#</option></cfoutput></select></div>
<div class="ua-field"><label>Initial facility role</label><select name="initialRoleId"><option value="0">Select role</option><cfoutput query="roleRows"><cfif (access.isNetworkAdmin AND role_code NEQ "NETWORK_ADMIN") OR (!access.isNetworkAdmin AND !listFindNoCase("NETWORK_ADMIN,FACILITY_ADMIN",role_code))><option value="#id#">#encodeForHTML(role_name)#</option></cfif></cfoutput></select></div>
<div><button class="ua-btn" type="submit">Create user</button></div>
</div><p class="muted-small">New accounts are created as ACTIVE. Facility and role assignments can be completed or changed from the user's access page. Network Administrator assignments are managed separately and cannot be created through this facility-role form.</p></form></div>
<div class="ua-card"><div class="table-wrap"><table class="ua-table"><thead><tr><th>User</th><th>Username</th><th>Email</th><th>Status</th><th>Roles</th><th>Facilities</th><th>Last login</th><th>Actions</th></tr></thead><tbody>
<cfoutput query="users"><tr><td><strong>#encodeForHTML(first_name)# #encodeForHTML(last_name)#</strong></td><td>#encodeForHTML(username)#</td><td>#encodeForHTML(email)#</td><td><span class="ua-status #lCase(status)#">#encodeForHTML(status)#</span></td><td>#active_roles#</td><td>#active_facilities#</td><td>#isDate(last_login_at) ? dateTimeFormat(last_login_at,"dd mmm yyyy HH:nn") : "Never"#</td><td><div class="ua-actions"><a class="ua-btn light" href="user-access.cfm?id=#id#">Manage access</a><cfif id NEQ session.userId><form class="ua-inline" method="post" action="users.cfm"><input type="hidden" name="csrfToken" value="#encodeForHTMLAttribute(session.csrfToken)#"><input type="hidden" name="actionType" value="status"><input type="hidden" name="targetUserId" value="#id#"><input type="hidden" name="newStatus" value="#status EQ 'ACTIVE' ? 'SUSPENDED' : 'ACTIVE'#"><button class="ua-btn light" type="submit">#status EQ 'ACTIVE' ? 'Suspend' : 'Activate'#</button></form></cfif></div></td></tr></cfoutput>
<cfif users.recordCount EQ 0><tr><td colspan="8">No user accounts found.</td></tr></cfif></tbody></table></div></div>
</cfif><div class="disclaimer">User account and access changes are recorded in the audit log. Use synthetic accounts only in this demonstration environment.</div></div></section></main></div><script src="assets/js/carebridge.js"></script></body></html>