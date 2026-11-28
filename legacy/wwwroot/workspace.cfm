
<cfscript>
message = "";

if (
    !structKeyExists(session, "authenticated") ||
    !session.authenticated ||
    !structKeyExists(session, "authToken")
) {
    location(url = "login.cfm", addtoken = false);
    abort;
}

sessionService = new components.SessionService()
    .init("CareBridgeDSN", 30);

authorizationService = new components.AuthorizationService()
    .init("CareBridgeDSN");

try {
    persistedSession = sessionService.validateSession(session.authToken);

    if (!persistedSession.valid) {
        sessionInvalidate();
        location(url = "login.cfm", addtoken = false);
        abort;
    }

    session.userId = persistedSession.userId;
    session.organisationId = persistedSession.organisationId;
    session.username = persistedSession.username;

    if (cgi.request_method EQ "POST") {

        if (
            !structKeyExists(form, "csrfToken") ||
            compare(form.csrfToken, session.csrfToken) NEQ 0
        ) {
            message = "Your request could not be verified. Refresh and try again.";

        } else if (!structKeyExists(form, "workspaceType")) {
            message = "Choose a workspace.";

        } else {

            selectedFacilityId = 0;
            selectionValid = false;

            if (form.workspaceType EQ "NETWORK") {

                if (session.isNetworkAdmin) {
                    selectionValid = true;
                }

            } else if (
                form.workspaceType EQ "FACILITY" &&
                structKeyExists(form, "facilityId") &&
                isNumeric(form.facilityId) &&
                val(form.facilityId) GT 0
            ) {

                selectedFacilityId = val(form.facilityId);

                selectionValid = authorizationService.canAccessFacility(
                    access = {
                        isNetworkAdmin = session.isNetworkAdmin,
                        facilities = session.facilities
                    },
                    facilityId = selectedFacilityId
                );
            }

            if (!selectionValid) {

                message = "You are not authorised to access that workspace.";

            } else {

                updated = sessionService.setActiveFacility(
                    token = session.authToken,
                    facilityId = selectedFacilityId,
                    userId = session.userId,
                    organisationId = session.organisationId
                );

                if (!updated) {
                    message = "The workspace could not be selected. Please try again.";
                } else {

                    session.activeFacilityId = selectedFacilityId;
                    session.workspaceType = (
                        selectedFacilityId EQ 0
                        ? "NETWORK"
                        : "FACILITY"
                    );
                    session.lastActivityAt = now();

                    location(url = "index.cfm", addtoken = false);
                    abort;
                }
            }
        }
    }

} catch (any exception) {

    writeLog(
        file = "carebridge",
        type = "error",
        text = "Workspace processing failed. User ID: #session.userId# | Error: #exception.message#"
    );

    message = "We could not process your workspace selection. Please try again.";
}
</cfscript>

<cfscript>
writeLog(
    file = "carebridge",
    type = "information",
    text = "Workspace facility structure: " &
        (
            arrayLen(session.facilities)
            GT 0
            ? structKeyList(session.facilities[1])
            : "EMPTY FACILITY ARRAY"
        )
);
</cfscript>

<!DOCTYPE html>
<html lang="en">
<head>
    <meta charset="UTF-8">
    <meta name="viewport" content="width=device-width, initial-scale=1.0">
    <title>Select workspace | CareBridge HIS</title>
    <style>
        * { box-sizing: border-box; }
        body {
            margin: 0;
            min-height: 100vh;
            padding: 40px 20px;
            background: #f3f6fa;
            color: #172b4d;
            font-family: Arial, sans-serif;
        }
        .container { max-width: 620px; margin: 0 auto; }
        .topbar {
            display: flex;
            justify-content: space-between;
            align-items: center;
            margin-bottom: 38px;
        }
        h1 { margin-bottom: 8px; font-size: 27px; }
        .muted { color: #66758a; line-height: 1.5; }
        label {
            display: block;
            margin: 20px 0 8px;
            font-size: 13px;
            font-weight: 600;
        }
        select {
            width: 100%;
            padding: 13px;
            border: 1px solid #ccd5e0;
            border-radius: 7px;
            background: white;
            font-size: 14px;
        }
        button {
            padding: 12px 20px;
            border: 0;
            border-radius: 7px;
            background: #174ea6;
            color: white;
            font-weight: 600;
            cursor: pointer;
        }
        .primary { margin-top: 22px; }
        .secondary {
            padding: 9px 14px;
            background: #e8edf4;
            color: #263b57;
        }
        .message {
            margin: 18px 0;
            padding: 12px;
            border-radius: 7px;
            background: #fff1f0;
            color: #a12b24;
        }
    </style>
</head>
<body>
<div class="container">

    <div class="topbar">
        <strong>CareBridge HIS</strong>

        <form method="post" action="logout.cfm">
            <input
                type="hidden"
                name="csrfToken"
                value="<cfoutput>#encodeForHTMLAttribute(session.csrfToken)#</cfoutput>"
            >
            <button class="secondary" type="submit">Sign out</button>
        </form>
    </div>

    <h1>Select your workspace</h1>

    <p class="muted">
        Welcome,
        <cfoutput>#encodeForHTML(session.firstName)# #encodeForHTML(session.lastName)#</cfoutput>.
        Choose the workspace you want to access.
    </p>

    <cfif len(message)>
        <div class="message" role="alert">
            <cfoutput>#encodeForHTML(message)#</cfoutput>
        </div>
    </cfif>

    <form method="post" action="workspace.cfm">

        <input
            type="hidden"
            name="csrfToken"
            value="<cfoutput>#encodeForHTMLAttribute(session.csrfToken)#</cfoutput>"
        >

        <label for="workspaceType">Workspace type</label>
        <select name="workspaceType" id="workspaceType" required>
            <cfif session.isNetworkAdmin>
                <option value="NETWORK">Network workspace</option>
            </cfif>
            <option value="FACILITY">Facility workspace</option>
        </select>

        <label for="facilityId">Facility</label>
        <select name="facilityId" id="facilityId">
            <option value="">Select a facility</option>

            <cfloop array="#session.facilities#" index="facility">
                <option value="<cfoutput>#facility.ID#</cfoutput>">
                    <cfoutput>#encodeForHTML(facility.FACILITY_NAME)#</cfoutput>                </option>
            </cfloop>
        </select>

        <button class="primary" type="submit">Continue</button>
    </form>
</div>

<script>
    const workspaceType = document.getElementById("workspaceType");
    const facilitySelect = document.getElementById("facilityId");

    function updateFacilityRequirement() {
        const networkSelected = workspaceType.value === "NETWORK";
        facilitySelect.disabled = networkSelected;
        facilitySelect.required = !networkSelected;

        if (networkSelected) {
            facilitySelect.value = "";
        }
    }

    workspaceType.addEventListener("change", updateFacilityRequirement);
    updateFacilityRequirement();
</script>
</body>
</html>
