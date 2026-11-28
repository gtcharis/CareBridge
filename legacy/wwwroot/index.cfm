<cfscript>
message = "";

if (
    !structKeyExists(session, "authenticated") ||
    !session.authenticated ||
    !structKeyExists(session, "authToken") ||
    !len(trim(session.authToken))
) {
    location(url = "login.cfm", addtoken = false);
    abort;
}

try {
    sessionService = new components.SessionService().init("CareBridgeDSN", 30);
    authorizationService = new components.AuthorizationService().init("CareBridgeDSN");
    dashboardService = new components.DashboardService().init("CareBridgeDSN");
    navigationService = new components.NavigationService().init();

    persistedSession = sessionService.validateSession(session.authToken);
    if (!persistedSession.valid) {
        sessionInvalidate();
        location(url = "login.cfm", addtoken = false);
        abort;
    }

    session.userId = persistedSession.userId;
    session.organisationId = persistedSession.organisationId;
    session.username = persistedSession.username;

    access = authorizationService.getUserAccess(
        userId = session.userId,
        organisationId = session.organisationId
    );

    session.roles = access.roles;
    session.permissions = access.permissions;
    session.facilities = access.facilities;
    session.isNetworkAdmin = access.isNetworkAdmin;

    if (!structKeyExists(session, "workspaceType") || !len(session.workspaceType)) {
        location(url = "workspace.cfm", addtoken = false);
        abort;
    }

    isNetworkWorkspace = (session.workspaceType EQ "NETWORK");
    if (isNetworkWorkspace && !session.isNetworkAdmin) {
        sessionInvalidate();
        location(url = "login.cfm", addtoken = false);
        abort;
    }

    activeFacilityId = 0;
    if (!isNetworkWorkspace) {
        activeFacilityId = val(session.activeFacilityId);
        if (!authorizationService.canAccessFacility(access, activeFacilityId)) {
            session.workspaceType = "";
            session.activeFacilityId = 0;
            location(url = "workspace.cfm", addtoken = false);
            abort;
        }
    }

    dashboard = dashboardService.getDashboard(
        organisationId = session.organisationId,
        facilityId = activeFacilityId,
        networkWorkspace = isNetworkWorkspace
    );
    navigationItems = navigationService.getItems(
        permissions = session.permissions,
        isNetworkAdmin = session.isNetworkAdmin,
        workspaceType = session.workspaceType
    );
    if (isNetworkWorkspace) {
        facilityRows = dashboard.facilities;
    } else {
        departmentRows = dashboard.departments;
    }
    session.lastActivityAt = now();

} catch (any exception) {
    errorType = "Unknown";
    errorDetail = "";
    errorMessage = "Dashboard request failed.";
    if (structKeyExists(exception, "type")) errorType = exception.type;
    if (structKeyExists(exception, "detail")) errorDetail = exception.detail;
    if (structKeyExists(exception, "message")) errorMessage = exception.message;
    loggedUserId = 0;
    if (structKeyExists(session, "userId")) loggedUserId = session.userId;
    writeLog(
        file = "carebridge",
        type = "error",
        text = "Dashboard request failed. User ID: #loggedUserId# | Type: #errorType# | Message: #errorMessage# | Detail: #errorDetail#"
    );
    message = "The dashboard could not be loaded. Please refresh or contact the system administrator.";
}
</cfscript>

<cfif NOT structKeyExists(variables, "dashboard")>
    <cfoutput>
    <!DOCTYPE html><html lang="en"><head><meta charset="UTF-8"><meta name="viewport" content="width=device-width, initial-scale=1"><title>CareBridge HIS</title><link rel="stylesheet" href="assets/css/carebridge.css"></head>
    <body class="error-page"><main class="error-card"><div class="brand-mark">CB</div><h1>CareBridge HIS</h1><p>#encodeForHTML(message)#</p><a class="button" href="workspace.cfm">Return to workspace</a></main></body></html>
    </cfoutput>
    <cfabort>
</cfif>

<!DOCTYPE html>
<html lang="en">
<head>
    <meta charset="UTF-8">
    <meta name="viewport" content="width=device-width, initial-scale=1.0">
    <title>Dashboard | CareBridge HIS</title>
    <link rel="stylesheet" href="assets/css/carebridge.css">
</head>
<body>
<div class="app-shell">
    <aside class="sidebar" id="sidebar">
        <a class="brand" href="index.cfm"><span class="brand-mark">CB</span><span><strong>CareBridge</strong><small>HEALTH INFORMATION SYSTEM</small></span></a>
        <div class="sidebar-label">WORKSPACE</div>
        <div class="workspace-chip">
            <span class="workspace-dot"></span>
            <span><strong><cfoutput>#dashboard.workspaceType EQ "NETWORK" ? "Network workspace" : encodeForHTML(dashboard.facility.name)#</cfoutput></strong><small><cfoutput>#dashboard.workspaceType EQ "NETWORK" ? "CareBridge Demonstration Network" : encodeForHTML(dashboard.facility.code)#</cfoutput></small></span>
        </div>
        <nav class="main-nav" aria-label="Main navigation">
            <cfoutput>
            <cfset currentSection = "">
            <cfloop array="#navigationItems#" index="navItem">
                <cfif structKeyExists(navItem, "section") AND navItem.section NEQ currentSection>
                    <cfset currentSection = navItem.section>
                    <div class="nav-section">#encodeForHTML(currentSection)#</div>
                </cfif>
                <cfif navItem.enabled>
                    <a class="nav-link #navItem.active ? 'active' : ''#" href="#encodeForHTMLAttribute(navItem.url)#"><span class="nav-symbol">#left(navItem.icon, 1)#</span>#encodeForHTML(navItem.label)#</a>
                <cfelse>
                    <span class="nav-link disabled" title="This module is scheduled for the next implementation batch"><span class="nav-symbol">#left(navItem.icon, 1)#</span>#encodeForHTML(navItem.label)#<span class="nav-soon">Soon</span></span>
                </cfif>
            </cfloop>
            </cfoutput>
        </nav>
        <div class="sidebar-bottom"><span class="environment-pill">DEVELOPMENT DEMO</span><small>CareBridge HIS v0.1.0</small></div>
    </aside>

    <main class="main-area">
        <header class="topbar">
            <button class="icon-button mobile-menu" id="menuToggle" type="button" aria-label="Toggle navigation">☰</button>
            <div class="breadcrumb">CareBridge <span>/</span> <strong>Dashboard</strong></div>
            <div class="topbar-actions">
                <a class="switch-link" href="workspace.cfm">Switch workspace</a>
                <div class="user-menu"><span class="avatar"><cfoutput>#left(session.firstName, 1) & left(session.lastName, 1)#</cfoutput></span><span class="user-name"><strong><cfoutput>#encodeForHTML(session.firstName)# #encodeForHTML(session.lastName)#</cfoutput></strong><small><cfoutput>#arrayLen(session.roles)# active role(s)</cfoutput></small></span></div>
                <form method="post" action="logout.cfm" class="logout-form"><input type="hidden" name="csrfToken" value="<cfoutput>#encodeForHTMLAttribute(session.csrfToken)#</cfoutput>"><button class="text-button" type="submit">Sign out</button></form>
            </div>
        </header>

        <section class="page-content">
            <div class="page-heading"><div><div class="eyebrow">OVERVIEW</div><h1>Good day, <cfoutput>#encodeForHTML(session.firstName)#</cfoutput></h1><p>Here is the latest operational overview for your selected workspace.</p></div><div class="date-stamp"><span>REPORTING DATE</span><strong><cfoutput>#dateFormat(now(), "dd mmm yyyy")#</cfoutput></strong></div></div>

            <cfif dashboard.workspaceType EQ "NETWORK">
                <div class="section-heading"><div><h2>Network at a glance</h2><p>Live totals across the CareBridge demonstration network.</p></div><span class="live-label"><i></i> DATABASE CONNECTED</span></div>
                <div class="metric-grid four">
                    <div class="metric-card"><div class="metric-top"><span>Active facilities</span><span class="metric-icon blue">F</span></div><strong class="metric-value"><cfoutput>#numberFormat(dashboard.metrics.facilities)#</cfoutput></strong><small>Registered network facilities</small></div>
                    <div class="metric-card"><div class="metric-top"><span>Active users</span><span class="metric-icon violet">U</span></div><strong class="metric-value"><cfoutput>#numberFormat(dashboard.metrics.users)#</cfoutput></strong><small>Enabled user accounts</small></div>
                    <div class="metric-card"><div class="metric-top"><span>Registered patients</span><span class="metric-icon teal">P</span></div><strong class="metric-value"><cfoutput>#numberFormat(dashboard.metrics.patients)#</cfoutput></strong><small>Network patient records</small></div>
                    <div class="metric-card"><div class="metric-top"><span>Appointments today</span><span class="metric-icon amber">A</span></div><strong class="metric-value"><cfoutput>#numberFormat(dashboard.metrics.appointmentsToday)#</cfoutput></strong><small>Excluding cancelled and no-shows</small></div>
                </div>
                <div class="metric-grid two secondary-metrics">
                    <div class="metric-card compact"><div><small>Open encounters</small><strong><cfoutput>#numberFormat(dashboard.metrics.openEncounters)#</cfoutput></strong></div><span class="metric-icon teal">C</span></div>
                    <div class="metric-card compact"><div><small>Patients waiting</small><strong><cfoutput>#numberFormat(dashboard.metrics.waitingPatients)#</cfoutput></strong></div><span class="metric-icon amber">Q</span></div>
                </div>
                <div class="panel">
                    <div class="panel-heading"><div><h2>Facility activity</h2><p>Current activity by active facility.</p></div><span class="subtle-tag"><cfoutput>#dashboard.facilities.recordCount#</cfoutput> FACILITIES</span></div>
                    <div class="table-wrap"><table><thead><tr><th>Facility</th><th>Type</th><th>Appointments today</th><th>Open encounters</th><th>Waiting</th><th>Status</th></tr></thead><tbody>
                    <cfoutput query="facilityRows"><tr><td><strong>#encodeForHTML(name)#</strong><small class="table-sub">#encodeForHTML(facility_code)#</small></td><td>#replace(facility_type, "_", " ", "all")#</td><td>#numberFormat(appointments_today)#</td><td>#numberFormat(open_encounters)#</td><td>#numberFormat(waiting_patients)#</td><td><span class="status active">#encodeForHTML(status)#</span></td></tr></cfoutput>
                    <cfif facilityRows.recordCount EQ 0><tr><td colspan="6" class="empty-state">No active facilities found.</td></tr></cfif>
                    </tbody></table></div>
                </div>
            <cfelse>
                <div class="section-heading"><div><h2>Facility overview</h2><p><cfoutput>#encodeForHTML(dashboard.facility.name)#</cfoutput> · Operational activity for today.</p></div><span class="live-label"><i></i> DATABASE CONNECTED</span></div>
                <div class="metric-grid three">
                    <div class="metric-card"><div class="metric-top"><span>Appointments today</span><span class="metric-icon blue">A</span></div><strong class="metric-value"><cfoutput>#numberFormat(dashboard.metrics.appointmentsToday)#</cfoutput></strong><small>Scheduled appointments</small></div>
                    <div class="metric-card"><div class="metric-top"><span>Open encounters</span><span class="metric-icon teal">C</span></div><strong class="metric-value"><cfoutput>#numberFormat(dashboard.metrics.openEncounters)#</cfoutput></strong><small>Currently open encounters</small></div>
                    <div class="metric-card"><div class="metric-top"><span>Patients waiting</span><span class="metric-icon amber">Q</span></div><strong class="metric-value"><cfoutput>#numberFormat(dashboard.metrics.waitingPatients)#</cfoutput></strong><small>Waiting or called in queues</small></div>
                    <div class="metric-card"><div class="metric-top"><span>Pending lab orders</span><span class="metric-icon violet">L</span></div><strong class="metric-value"><cfoutput>#numberFormat(dashboard.metrics.pendingLabOrders)#</cfoutput></strong><small>Awaiting completion</small></div>
                    <div class="metric-card"><div class="metric-top"><span>Active prescriptions</span><span class="metric-icon teal">R</span></div><strong class="metric-value"><cfoutput>#numberFormat(dashboard.metrics.activePrescriptions)#</cfoutput></strong><small>Active prescription records</small></div>
                    <div class="metric-card"><div class="metric-top"><span>Patients seen</span><span class="metric-icon blue">P</span></div><strong class="metric-value"><cfoutput>#numberFormat(dashboard.metrics.patientsSeen)#</cfoutput></strong><small>Distinct patients with encounters</small></div>
                </div>
                <div class="panel">
                    <div class="panel-heading"><div><h2>Department activity</h2><p>Appointments and open encounters by department.</p></div><span class="subtle-tag"><cfoutput>#dashboard.departments.recordCount#</cfoutput> DEPARTMENTS</span></div>
                    <div class="table-wrap"><table><thead><tr><th>Department</th><th>Code</th><th>Appointments today</th><th>Open encounters</th><th>Status</th></tr></thead><tbody>
                    <cfoutput query="departmentRows"><tr><td><strong>#encodeForHTML(name)#</strong></td><td>#encodeForHTML(department_code)#</td><td>#numberFormat(appointments_today)#</td><td>#numberFormat(open_encounters)#</td><td><span class="status active">#encodeForHTML(status)#</span></td></tr></cfoutput>
                    <cfif departmentRows.recordCount EQ 0><tr><td colspan="5" class="empty-state">No active departments configured.</td></tr></cfif>
                    </tbody></table></div>
                </div>
            </cfif>
            <div class="disclaimer">CareBridge HIS is a demonstration system using synthetic data. Dashboard figures reflect records currently stored in the demonstration database and are not clinical performance indicators.</div>
        </section>
    </main>
</div>
<script src="assets/js/carebridge.js"></script>
</body>
</html>
