<cfscript>
message="";
facilities=queryNew("id,facility_code,name,facility_type,city,province,status","integer,varchar,varchar,varchar,varchar,varchar,varchar");
try {
    if (!structKeyExists(session,"authenticated") || !session.authenticated || !structKeyExists(session,"authToken")) { location(url="login.cfm",addtoken=false); abort; }
    ss=new components.SessionService().init("CareBridgeDSN",30);
    ps=ss.validateSession(session.authToken);
    if (!ps.valid) { sessionInvalidate(); location(url="login.cfm",addtoken=false); abort; }
    session.userId=ps.userId; session.organisationId=ps.organisationId;
    authz=new components.AuthorizationService().init("CareBridgeDSN");
    access=authz.getUserAccess(session.userId,session.organisationId);
    session.permissions=access.permissions; session.facilities=access.facilities; session.isNetworkAdmin=access.isNetworkAdmin;
    fs=new components.FacilityService().init("CareBridgeDSN");
    facilities=fs.listFacilities(session.organisationId,session.permissions);
} catch(any e) {
    writeLog(file="carebridge",type="error",text="Facilities page failed: "&e.type&" | "&e.message);
    message="The facility directory could not be loaded. Check your access or try again.";
}
</cfscript>
<!DOCTYPE html><html lang="en"><head><meta charset="UTF-8"><meta name="viewport" content="width=device-width,initial-scale=1"><title>Facilities | CareBridge HIS</title><link rel="stylesheet" href="assets/css/carebridge.css"><style>
.admin-wrap{max-width:1240px;margin:0 auto}.admin-toolbar{display:flex;justify-content:space-between;align-items:center;gap:16px;margin:22px 0}.admin-card{background:#fff;border:1px solid #e3e9f0;border-radius:12px;padding:22px;margin-bottom:20px}.admin-table{width:100%;border-collapse:collapse}.admin-table th,.admin-table td{text-align:left;padding:13px 12px;border-bottom:1px solid #edf0f4;font-size:14px}.admin-table th{color:#66758a;font-size:11px;text-transform:uppercase;letter-spacing:.05em}.admin-actions{display:flex;gap:8px;flex-wrap:wrap}.admin-btn{display:inline-block;padding:9px 13px;border-radius:7px;background:#174ea6;color:#fff;text-decoration:none;border:0;font-weight:600;cursor:pointer}.admin-btn.light{background:#edf2f8;color:#233b5b}.admin-alert{padding:13px 15px;border-radius:8px;background:#fff2ed;color:#9b352b;margin:16px 0}.status-pill{padding:5px 9px;border-radius:20px;background:#e7f5ec;color:#216b3b;font-size:11px;font-weight:700}.status-pill.inactive,.status-pill.suspended{background:#fcebea;color:#9b352b}.muted-small{color:#748196;font-size:13px}@media(max-width:760px){.admin-table{min-width:760px}.admin-card{overflow-x:auto}.admin-toolbar{align-items:flex-start;flex-direction:column}}
</style></head><body>
<div class="app-shell"><aside class="sidebar" id="sidebar"><a class="brand" href="index.cfm"><span class="brand-mark">CB</span><span><strong>CareBridge</strong><small>HEALTH INFORMATION SYSTEM</small></span></a><div class="sidebar-label">WORKSPACE</div><div class="workspace-chip"><span class="workspace-dot"></span><span><strong>Administration</strong><small>Facility directory</small></span></div><nav class="main-nav"><a class="nav-link" href="index.cfm">Dashboard</a><a class="nav-link active" href="facilities.cfm">Facilities</a><a class="nav-link" href="departments.cfm">Departments</a></nav><div class="sidebar-bottom"><span class="environment-pill">DEVELOPMENT DEMO</span><small>CareBridge HIS v0.1.0</small></div></aside>
<main class="main-area"><header class="topbar"><button class="icon-button mobile-menu" id="menuToggle" type="button">☰</button><div class="breadcrumb">CareBridge <span>/</span><strong>Facilities</strong></div><div class="topbar-actions"><a class="switch-link" href="workspace.cfm">Switch workspace</a><form method="post" action="logout.cfm" class="logout-form"><input type="hidden" name="csrfToken" value="<cfoutput>#encodeForHTMLAttribute(session.csrfToken)#</cfoutput>"><button class="text-button" type="submit">Sign out</button></form></div></header>
<section class="page-content"><div class="admin-wrap"><div class="page-heading"><div><div class="eyebrow">NETWORK ADMINISTRATION</div><h1>Facilities</h1><p>Manage healthcare facilities registered within this organisation.</p></div></div>
<cfif len(message)><div class="admin-alert"><cfoutput>#encodeForHTML(message)#</cfoutput></div></cfif>
<div class="admin-toolbar"><span class="muted-small"><cfoutput>#facilities.recordCount#</cfoutput> registered facilities</span><cfif arrayFindNoCase(session.permissions,"NETWORK.FACILITIES.CREATE") GT 0><a class="admin-btn" href="facility.cfm">+ Add facility</a></cfif></div>
<div class="admin-card"><div class="table-wrap"><table class="admin-table"><thead><tr><th>Facility</th><th>Code</th><th>Type</th><th>Location</th><th>Status</th><th>Actions</th></tr></thead><tbody>
<cfoutput query="facilities"><tr><td><strong>#encodeForHTML(name)#</strong></td><td>#encodeForHTML(facility_code)#</td><td>#replace(encodeForHTML(facility_type),"_"," ","all")#</td><td>#encodeForHTML(city)#<cfif len(province)>, #encodeForHTML(province)#</cfif></td><td><span class="status-pill #lCase(status)#">#encodeForHTML(status)#</span></td><td><div class="admin-actions"><a class="admin-btn light" href="facility.cfm?id=#id#">Manage</a><a class="admin-btn light" href="departments.cfm?facilityId=#id#">Departments</a></div></td></tr></cfoutput>
<cfif facilities.recordCount EQ 0><tr><td colspan="6">No facilities are registered.</td></tr></cfif>
</tbody></table></div></div><div class="disclaimer">CareBridge HIS uses synthetic demonstration data. Facility changes are recorded in the audit log.</div></div></section></main></div><script src="assets/js/carebridge.js"></script></body></html>