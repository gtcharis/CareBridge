
<cfscript>
if (cgi.request_method NEQ "POST") {
    cfheader(statuscode = 405, statustext = "Method Not Allowed");
    writeOutput("Method not allowed.");
    abort;
}

if (
    !structKeyExists(session, "csrfToken") ||
    !structKeyExists(form, "csrfToken") ||
    compare(form.csrfToken, session.csrfToken) NEQ 0
) {
    cfheader(statuscode = 403, statustext = "Forbidden");
    writeOutput("Request verification failed.");
    abort;
}

try {

    if (
        structKeyExists(session, "authToken") &&
        len(session.authToken)
    ) {
        sessionService = new components.SessionService()
            .init("CareBridgeDSN", 30);

        sessionService.revokeSession(session.authToken);
    }

} catch (any exception) {

    writeLog(
        file = "carebridge",
        type = "error",
        text = "Logout session revocation failed. Error: #exception.message#"
    );
}

/*
 * Invalidate the CFML session even if database revocation
 * encountered an error.
 */
sessionInvalidate();

location(url = "login.cfm", addtoken = false);
abort;
</cfscript>
