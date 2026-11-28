
<cfscript>
message = "";
facilityOptions = queryNew("id,name");
isNetworkAdmin = false;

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

    isNetworkAdmin = (
        structKeyExists(session, "isNetworkAdmin") &&
        session.isNetworkAdmin
    );

    /*
     * Load available workspaces from the actual facilities table.
     *
     * Network Administrator:
     *   All active facilities within the authenticated organisation.
     *
     * Facility-scoped user:
     *   Only active facilities with a current user assignment.
     */

    if (isNetworkAdmin) {

        facilityOptions = queryExecute(
            "
                SELECT
                    f.id,
                    f.name
                FROM facilities f
                WHERE f.organisation_id = :organisationId
                  AND f.status = 'ACTIVE'
                ORDER BY f.name
            ",
            {
                organisationId = {
                    value = session.organisationId,
                    cfsqltype = "cf_sql_bigint"
                }
            },
            {
                datasource = "CareBridgeDSN"
            }
        );

    } else {

        facilityOptions = queryExecute(
            "
                SELECT DISTINCT
                    f.id,
                    f.name
                FROM facilities f
                INNER JOIN user_facility_assignments ufa
                    ON ufa.facility_id = f.id
                   AND ufa.organisation_id = f.organisation_id
                WHERE f.organisation_id = :organisationId
                  AND ufa.user_id = :userId
                  AND ufa.revoked_at IS NULL
                  AND f.status = 'ACTIVE'
                ORDER BY f.name
            ",
            {
                organisationId = {
                    value = session.organisationId,
                    cfsqltype = "cf_sql_bigint"
                },
                userId = {
                    value = session.userId,
                    cfsqltype = "cf_sql_bigint"
                }
            },
            {
                datasource = "CareBridgeDSN"
            }
        );
    }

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

            if (compareNoCase(form.workspaceType, "NETWORK") EQ 0) {

                if (isNetworkAdmin) {
                    selectionValid = true;
                }

            } else if (
                compareNoCase(form.workspaceType, "FACILITY") EQ 0 &&
                structKeyExists(form, "facilityId") &&
                isNumeric(form.facilityId) &&
                val(form.facilityId) GT 0
            ) {

                selectedFacilityId = val(form.facilityId);

                selectionValid = authorizationService.canAccessFacility(
                    access = {
                        isNetworkAdmin = isNetworkAdmin,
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
        text = "Workspace processing failed. User ID: " &
            (
                structKeyExists(session, "userId")
                ? session.userId
                : "UNKNOWN"
            ) &
            " | Error: #exception.message#"
    );

    message = "We could not process your workspace selection. Please try again.";
}
</cfscript>

<!DOCTYPE html>
<html lang="en">
<head>
    <meta charset="UTF-8">
    <meta name="viewport" content="width=device-width, initial-scale=1.0">
    <title>Select workspace | CareBridge HIS</title>

    <style>
        * {
            box-sizing: border-box;
        }

        body {
            margin: 0;
            min-height: 100vh;
            padding: 40px 20px;
            background: #f3f6fa;
            color: #172b4d;
            font-family: Arial, sans-serif;
        }

        .container {
            max-width: 930px;
            margin: 0 auto;
        }

        .topbar {
            display: flex;
            justify-content: space-between;
            align-items: center;
            margin-bottom: 38px;
        }

        h1 {
            margin-bottom: 8px;
            font-size: 40px;
        }

        .muted {
            color: #66758a;
            line-height: 1.5;
            font-size: 17px;
        }

        label {
            display: block;
            margin: 26px 0 10px;
            font-size: 15px;
            font-weight: 600;
        }

        select {
            width: 100%;
            padding: 16px;
            border: 1px solid #ccd5e0;
            border-radius: 9px;
            background: white;
            font-size: 17px;
        }

        select:disabled {
            background: #edf1f6;
            color: #66758a;
            cursor: not-allowed;
        }

        button {
            padding: 14px 22px;
            border: 0;
            border-radius: 8px;
            background: #174ea6;
            color: white;
            font-size: 16px;
            font-weight: 600;
            cursor: pointer;
        }

        button:hover {
            background: #123e85;
        }

        .primary {
            margin-top: 26px;
        }

        .secondary {
            padding: 12px 18px;
            background: #e8edf4;
            color: #263b57;
        }

        .secondary:hover {
            background: #dce4ef;
        }

        .message {
            margin: 18px 0;
            padding: 14px;
            border-radius: 7px;
            background: #fff1f0;
            color: #a12b24;
        }

        .workspace-hint {
            margin-top: 10px;
            font-size: 13px;
            color: #66758a;
        }

        @media (max-width: 600px) {
            h1 {
                font-size: 29px;
            }

            body {
                padding: 25px 18px;
            }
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

            <cfif isNetworkAdmin>
                <option value="NETWORK">Network workspace</option>
            </cfif>

            <option value="FACILITY">Facility workspace</option>

        </select>

        <label for="facilityId">Facility</label>

        <select name="facilityId" id="facilityId">

            <option value="">Select a facility</option>

            <cfoutput query="facilityOptions">
                <option value="#facilityOptions.id#">
                    #encodeForHTML(facilityOptions.name)#
                </option>
            </cfoutput>

        </select>

        <p class="workspace-hint" id="facilityHint">
            Select the facility workspace you want to access.
        </p>

        <button class="primary" type="submit">Continue</button>

    </form>
</div>

<script>
    const workspaceType = document.getElementById("workspaceType");
    const facilitySelect = document.getElementById("facilityId");
    const facilityHint = document.getElementById("facilityHint");

    function updateFacilityRequirement() {
        const networkSelected = workspaceType.value === "NETWORK";

        facilitySelect.disabled = networkSelected;
        facilitySelect.required = !networkSelected;

        if (networkSelected) {
            facilitySelect.value = "";
            facilityHint.textContent =
                "You will enter the organisation-wide network workspace.";
        } else {
            facilityHint.textContent =
                "Select the facility workspace you want to access.";
        }
    }

    workspaceType.addEventListener("change", updateFacilityRequirement);

    updateFacilityRequirement();
</script>

</body>
</html>
