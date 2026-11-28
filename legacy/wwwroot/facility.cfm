<cfscript>
message=""; saved=false; facilityId=0; access={isNetworkAdmin=false}; facilityData={facilityCode="",name="",facilityType="CLINIC",addressLine1="",addressLine2="",city="",province="",countryCode="ZW",telephone="",email="",status="ACTIVE"};
try {
    if (!structKeyExists(session,"authenticated") || !session.authenticated || !structKeyExists(session,"authToken")) { location(url="login.cfm",addtoken=false); abort; }
    ss=new components.SessionService().init("CareBridgeDSN",30); ps=ss.validateSession(session.authToken);
    if (!ps.valid) { sessionInvalidate(); location(url="login.cfm",addtoken=false); abort; }
    session.userId=ps.userId; session.organisationId=ps.organisationId;
    az=new components.AuthorizationService().init("CareBridgeDSN"); access=az.getUserAccess(session.userId,session.organisationId);
    session.permissions=access.permissions; session.facilities=access.facilities; session.isNetworkAdmin=access.isNetworkAdmin;
    if (cgi.request_method EQ "POST" && (!structKeyExists(form,"csrfToken") || compare(form.csrfToken,session.csrfToken) NEQ 0))
        throw(type="CareBridge.Security.CSRF",message="Request verification failed. Refresh and try again.");
    fs=new components.FacilityService().init("CareBridgeDSN");
    facilityId=structKeyExists(url,"id") && isNumeric(url.id) ? val(url.id) : 0;
    if (facilityId GT 0) {
        if (cgi.request_method EQ "POST" && structKeyExists(form,"actionType") && form.actionType EQ "status") {
            fs.setFacilityStatus(session.organisationId,facilityId,session.userId,form.newStatus,session.permissions);
            facilityData=fs.getFacility(session.organisationId,facilityId,session.permissions,access.isNetworkAdmin,access.facilities);
            message="Facility status updated."; saved=true;
        } else if (cgi.request_method EQ "POST") {
            facilityData={facilityId=facilityId,facilityCode=trim(form.facilityCode),name=trim(form.name),facilityType=form.facilityType,
                addressLine1=trim(form.addressLine1),addressLine2=trim(form.addressLine2),city=trim(form.city),province=trim(form.province),
                countryCode=trim(form.countryCode),telephone=trim(form.telephone),email=trim(form.email)};
            fs.saveFacility(facilityData,session.organisationId,session.userId,session.permissions,true);
            facilityData=fs.getFacility(session.organisationId,facilityId,session.permissions,access.isNetworkAdmin,access.facilities);
            saved=true; message="Facility details saved.";
        } else {
            facilityData=fs.getFacility(session.organisationId,facilityId,session.permissions,access.isNetworkAdmin,access.facilities);
        }
    } else if (cgi.request_method EQ "POST") {
        facilityData={facilityCode=trim(form.facilityCode),name=trim(form.name),facilityType=form.facilityType,
            addressLine1=trim(form.addressLine1),addressLine2=trim(form.addressLine2),city=trim(form.city),province=trim(form.province),
            countryCode=trim(form.countryCode),telephone=trim(form.telephone),email=trim(form.email)};
        facilityId=fs.saveFacility(facilityData,session.organisationId,session.userId,session.permissions,false);
        facilityData=fs.getFacility(session.organisationId,facilityId,session.permissions,access.isNetworkAdmin,access.facilities);
        saved=true; message="Facility created successfully.";
    }
    if (!access.isNetworkAdmin) throw(type="CareBridge.Security.Forbidden",message="Network facility administration is restricted to network administrators.");
} catch(any e) {
    if (structKeyExists(e,"type") && e.type EQ "CareBridge.Security.Forbidden") message="You are not authorised to manage network facilities.";
    else {
        writeLog(file="carebridge",type="error",text="Facility form failed: "&e.type&" | "&e.message);
        message="The facility could not be saved. Check the fields and ensure its code is unique.";
    }
}
</cfscript>
<!DOCTYPE html><html lang="en"><head><meta charset="UTF-8"><meta name="viewport" content="width=device-width,initial-scale=1"><title><cfoutput>#facilityId GT 0 ? "Edit" : "Add"#</cfoutput> facility | CareBridge HIS</title><link rel="stylesheet" href="assets/css/carebridge.css"><style>
.form-card{max-width:900px;background:#fff;border:1px solid #e3e9f0;border-radius:12px;padding:26px}.form-grid{display:grid;grid-template-columns:1fr 1fr;gap:17px}.field label{display:block;font-size:12px;font-weight:700;color:#52647c;margin-bottom:7px}.field input,.field select{width:100%;padding:11px 12px;border:1px solid #ccd5e0;border-radius:7px;background:#fff;font:inherit}.field.full{grid-column:1/-1}.form-actions{display:flex;gap:10px;margin-top:22px}.admin-btn{display:inline-block;padding:10px 15px;border:0;border-radius:7px;background:#174ea6;color:white;text-decoration:none;font-weight:600;cursor:pointer}.admin-btn.light{background:#edf2f8;color:#263b57}.admin-alert{padding:12px;background:#fff2ed;color:#9b352b;border-radius:8px;margin:16px 0}@media(max-width:650px){.form-grid{grid-template-columns:1fr}.field.full{grid-column:auto}}
</style></head><body><div class="app-shell"><aside class="sidebar"><a class="brand" href="index.cfm"><span class="brand-mark">CB</span><span><strong>CareBridge</strong><small>HEALTH INFORMATION SYSTEM</small></span></a><div class="sidebar-label">ADMINISTRATION</div><nav class="main-nav"><a class="nav-link" href="facilities.cfm">Facilities</a><a class="nav-link" href="departments.cfm">Departments</a></nav><div class="sidebar-bottom"><span class="environment-pill">DEVELOPMENT DEMO</span></div></aside><main class="main-area"><header class="topbar"><button class="icon-button mobile-menu" id="menuToggle" type="button">☰</button><div class="breadcrumb">CareBridge <span>/</span><a href="facilities.cfm">Facilities</a> <span>/</span><strong>Manage</strong></div><form method="post" action="logout.cfm" class="logout-form"><input type="hidden" name="csrfToken" value="<cfoutput>#encodeForHTMLAttribute(session.csrfToken)#</cfoutput>"><button class="text-button" type="submit">Sign out</button></form></header><section class="page-content"><div class="page-heading"><div><div class="eyebrow">NETWORK ADMINISTRATION</div><h1><cfoutput>#facilityId GT 0 ? "Edit facility" : "Register facility"#</cfoutput></h1><p>Maintain the organisation's facility directory.</p></div></div>
<cfif len(message)><div class="admin-alert"><cfoutput>#encodeForHTML(message)#</cfoutput></div></cfif>
<cfif NOT saved OR cgi.request_method NEQ "POST"><div class="form-card"><form method="post" action="facility.cfm<cfoutput>#facilityId GT 0 ? "?id=" & facilityId : ""#</cfoutput>"><input type="hidden" name="csrfToken" value="<cfoutput>#encodeForHTMLAttribute(session.csrfToken)#</cfoutput>">
<div class="form-grid">
<div class="field"><label for="facilityCode">Facility code *</label><input id="facilityCode" name="facilityCode" maxlength="30" required value="<cfoutput>#encodeForHTMLAttribute(facilityData.facilityCode)#</cfoutput>" <cfif facilityId GT 0>readonly</cfif>></div>
<div class="field"><label for="name">Facility name *</label><input id="name" name="name" maxlength="180" required value="<cfoutput>#encodeForHTMLAttribute(facilityData.name)#</cfoutput>"></div>
<div class="field"><label for="facilityType">Facility type *</label><select id="facilityType" name="facilityType"><cfoutput><option value="HOSPITAL" #facilityData.facilityType EQ "HOSPITAL" ? "selected" : ""#>Hospital</option><option value="CLINIC" #facilityData.facilityType EQ "CLINIC" ? "selected" : ""#>Clinic</option><option value="MEDICAL_CENTRE" #facilityData.facilityType EQ "MEDICAL_CENTRE" ? "selected" : ""#>Medical centre</option></cfoutput></select></div>
<div class="field"><label for="telephone">Telephone</label><input id="telephone" name="telephone" maxlength="40" value="<cfoutput>#encodeForHTMLAttribute(facilityData.telephone)#</cfoutput>"></div>
<div class="field"><label for="email">Email</label><input id="email" type="email" name="email" maxlength="180" value="<cfoutput>#encodeForHTMLAttribute(facilityData.email)#</cfoutput>"></div>
<div class="field"><label for="addressLine1">Address line 1</label><input id="addressLine1" name="addressLine1" maxlength="180" value="<cfoutput>#encodeForHTMLAttribute(facilityData.addressLine1)#</cfoutput>"></div>
<div class="field"><label for="addressLine2">Address line 2</label><input id="addressLine2" name="addressLine2" maxlength="180" value="<cfoutput>#encodeForHTMLAttribute(facilityData.addressLine2)#</cfoutput>"></div>
<div class="field"><label for="city">City</label><input id="city" name="city" maxlength="100" value="<cfoutput>#encodeForHTMLAttribute(facilityData.city)#</cfoutput>"></div>
<div class="field"><label for="province">Province</label><input id="province" name="province" maxlength="100" value="<cfoutput>#encodeForHTMLAttribute(facilityData.province)#</cfoutput>"></div>
<div class="field"><label for="countryCode">Country code (ISO alpha-2)</label><input id="countryCode" name="countryCode" maxlength="2" value="<cfoutput>#encodeForHTMLAttribute(facilityData.countryCode)#</cfoutput>"></div>
</div><div class="form-actions"><button class="admin-btn" type="submit">Save facility</button><a class="admin-btn light" href="facilities.cfm">Cancel</a></div></form></div></cfif>
<cfif facilityId GT 0 AND access.isNetworkAdmin><div class="form-card" style="margin-top:18px"><h2>Facility status</h2><p>Current status: <strong><cfoutput>#encodeForHTML(facilityData.status)#</cfoutput></strong></p><form method="post" action="facility.cfm?id=<cfoutput>#facilityId#</cfoutput>"><input type="hidden" name="csrfToken" value="<cfoutput>#encodeForHTMLAttribute(session.csrfToken)#</cfoutput>"><input type="hidden" name="actionType" value="status"><select name="newStatus"><option value="ACTIVE">Active</option><option value="INACTIVE">Inactive</option><option value="SUSPENDED">Suspended</option></select> <button class="admin-btn" type="submit">Update status</button></form></div></cfif>
<div class="disclaimer">Facility codes are organisation-wide unique and cannot be changed after registration. Facility records are retained; use status controls rather than deleting operational records.</div></section></main></div><script src="assets/js/carebridge.js"></script></body></html>