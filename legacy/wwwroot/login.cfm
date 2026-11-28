
<cfscript>
message = "";
identifier = "";

if (structKeyExists(form, "identifier")) {
    identifier = trim(form.identifier);
}

/*
 * Redirect already-authenticated users to workspace selection.
 */
if (
    structKeyExists(session, "authenticated") &&
    session.authenticated &&
    structKeyExists(session, "authToken")
) {
    try {
        existingSessionService = new components.SessionService()
            .init("CareBridgeDSN", 30);

        existingSession = existingSessionService.validateSession(
            session.authToken
        );

        if (existingSession.valid) {
            location(
                url = "workspace.cfm",
                addtoken = false
            );
            abort;
        }

    } catch (any exception) {
        writeLog(
            file = "carebridge",
            type = "error",
            text = "Existing login session validation failed: #exception.message#"
        );
    }

    /*
     * Clear stale CFML authentication state.
     */
    sessionInvalidate();
}

/*
 * Ensure a CSRF token exists before displaying the form.
 */
if (
    !structKeyExists(session, "csrfToken") ||
    !len(session.csrfToken)
) {
    session.csrfToken = lCase(
        replace(createUUID(), "-", "", "all")
    );
}

/*
 * Process login submission.
 */
if (cgi.request_method EQ "POST") {

    if (
        !structKeyExists(form, "csrfToken") ||
        !structKeyExists(session, "csrfToken") ||
        compare(form.csrfToken, session.csrfToken) NEQ 0
    ) {

        message = "Your request could not be verified. Refresh the page and try again.";

    } else if (
        !len(identifier) ||
        !structKeyExists(form, "password") ||
        !len(form.password)
    ) {

        message = "Enter your username or email address and password.";

    } else {

        try {

            authenticationService = new components.AuthenticationService()
                .init("CareBridgeDSN");

            authorizationService = new components.AuthorizationService()
                .init("CareBridgeDSN");

            sessionService = new components.SessionService()
                .init(
                    datasource = "CareBridgeDSN",
                    sessionMinutes = 30
                );

            /*
             * Authenticate against the demonstration organisation.
             */
            authResult = authenticationService.authenticate(
                organisationId = 1,
                identifier = identifier,
                password = form.password,
                ipAddress = cgi.remote_addr,
                userAgent = structKeyExists(cgi, "http_user_agent")
                    ? cgi.http_user_agent
                    : ""
            );

            if (!authResult.success) {

                message = "Invalid username or password.";

            } else {

                /*
                 * Retrieve the user's active roles,
                 * permissions and facility assignments.
                 */
                access = authorizationService.getUserAccess(
                    userId = authResult.user.id,
                    organisationId = authResult.user.organisationId
                );

                if (
                    !arrayLen(access.roles) ||
                    (
                        !access.isNetworkAdmin &&
                        !arrayLen(access.facilities)
                    )
                ) {

                    message = "Your account does not currently have an authorised workspace.";

                } else {

                    /*
                     * Create the persisted database session.
                     * The raw token is returned only to this
                     * server-side request.
                     */
                    persistedSession = sessionService.createSession(
                        userId = authResult.user.id,
                        activeFacilityId = 0,
                        ipAddress = cgi.remote_addr,
                        userAgent = structKeyExists(cgi, "http_user_agent")
                            ? cgi.http_user_agent
                            : ""
                    );

                   /*
                    * Rotate the CFML session ID after successful
                    * authentication to prevent session fixation.
                    *
                    * Existing session data, including the CSRF
                    * context, is carried into the new session.
                    */
                    sessionRotate();
                    /*
                     * Populate the new CFML session.
                     */
                    session.authenticated = true;

                    session.authToken = persistedSession.token;
                    session.databaseSessionId = persistedSession.sessionId;

                    session.userId = authResult.user.id;
                    session.username = authResult.user.username;

                    session.firstName = authResult.user.firstName;
                    session.lastName = authResult.user.lastName;

                    session.organisationId = authResult.user.organisationId;

                    session.roles = access.roles;
                    session.permissions = access.permissions;
                    session.facilities = access.facilities;

                    session.isNetworkAdmin = access.isNetworkAdmin;

                    session.activeFacilityId = 0;
                    session.workspaceType = "";

                    session.authenticatedAt = now();
                    session.lastActivityAt = now();

                    session.csrfToken = lCase(
                        replace(createUUID(), "-", "", "all")
                    );

                    /*
                     * Continue to workspace selection.
                     */
                    location(
                        url = "workspace.cfm",
                        addtoken = false
                    );
                    abort;
                }
            }

        } catch (any exception) {

            /*
             * If database session creation succeeded but
             * a later operation failed, revoke that session.
             */
            if (
                isDefined("persistedSession") &&
                isStruct(persistedSession) &&
                structKeyExists(persistedSession, "token")
            ) {
                try {
                    cleanupSessionService = new components.SessionService()
                        .init("CareBridgeDSN", 30);

                    cleanupSessionService.revokeSession(
                        persistedSession.token
                    );
                } catch (any cleanupException) {
                    writeLog(
                        file = "carebridge",
                        type = "error",
                        text = "Failed to revoke partially created login session: #cleanupException.message#"
                    );
                }
            }

            writeLog(
                file = "carebridge",
                type = "error",
                text = "Login processing failed. Identifier: #left(identifier,80)# | Error: #exception.message#"
            );

            message = "We could not complete your sign-in. Please try again.";
        }
    }
}
</cfscript>

<!DOCTYPE html>
<html lang="en">
<head>
    <meta charset="UTF-8">
    <meta name="viewport" content="width=device-width, initial-scale=1.0">

    <title>Sign in | CareBridge HIS</title>

    <style>
        * {
            box-sizing: border-box;
        }

        body {
            margin: 0;
            min-height: 100vh;
            display: grid;
            place-items: center;
            padding: 24px;
            background: #f3f6fa;
            color: #172b4d;
            font-family: Arial, sans-serif;
        }

        .login-card {
            width: 100%;
            max-width: 420px;
            padding: 36px;
            background: #fff;
            border: 1px solid #e3e9f0;
            border-radius: 14px;
            box-shadow: 0 12px 35px rgba(20, 40, 70, .08);
        }

        .brand {
            margin-bottom: 30px;
        }

        .brand-mark {
            display: inline-grid;
            place-items: center;
            width: 42px;
            height: 42px;
            margin-bottom: 12px;
            border-radius: 11px;
            background: #174ea6;
            color: white;
            font-weight: bold;
        }

        h1 {
            margin: 0 0 8px;
            font-size: 25px;
        }

        .subtitle {
            margin: 0;
            color: #66758a;
            line-height: 1.5;
        }

        label {
            display: block;
            margin: 18px 0 7px;
            font-size: 13px;
            font-weight: 600;
        }

        input {
            width: 100%;
            padding: 12px 13px;
            border: 1px solid #ccd5e0;
            border-radius: 7px;
            font-size: 15px;
        }

        input:focus {
            outline: 2px solid #c6d9f7;
            border-color: #174ea6;
        }

        button {
            width: 100%;
            margin-top: 24px;
            padding: 13px;
            border: 0;
            border-radius: 7px;
            background: #174ea6;
            color: white;
            font-size: 15px;
            font-weight: 600;
            cursor: pointer;
        }

        button:hover {
            background: #123f88;
        }

        .message {
            margin-top: 18px;
            padding: 12px;
            border-radius: 7px;
            background: #fff1f0;
            color: #a12b24;
            font-size: 13px;
            line-height: 1.5;
        }

        .footer {
            margin-top: 26px;
            color: #7b8797;
            font-size: 12px;
            text-align: center;
        }
    </style>
</head>

<body>

    <main class="login-card">

        <div class="brand">
            <div class="brand-mark">CB</div>

            <h1>CareBridge HIS</h1>

            <p class="subtitle">
                Sign in to your healthcare workspace.
            </p>
        </div>

        <form method="post" action="login.cfm">

            <input
                type="hidden"
                name="csrfToken"
                value="<cfoutput>#encodeForHTMLAttribute(session.csrfToken)#</cfoutput>"
            >

            <label for="identifier">
                Username or email
            </label>

            <input
                type="text"
                id="identifier"
                name="identifier"
                autocomplete="username"
                required
                autofocus
                value="<cfoutput>#encodeForHTMLAttribute(identifier)#</cfoutput>"
            >

            <label for="password">
                Password
            </label>

            <input
                type="password"
                id="password"
                name="password"
                autocomplete="current-password"
                required
            >

            <button type="submit">
                Sign in
            </button>

        </form>

        <cfif len(message)>
            <div class="message" role="alert">
                <cfoutput>#encodeForHTML(message)#</cfoutput>
            </div>
        </cfif>

        <div class="footer">
            CareBridge Demonstration Network
        </div>

    </main>

</body>
</html>
