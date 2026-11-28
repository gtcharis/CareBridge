
component output="false" {

    /*
    |--------------------------------------------------------------------------
    | APPLICATION CONFIGURATION
    |--------------------------------------------------------------------------
    */

    this.name = "CareBridgeHIS";

    // Database connection configured in ColdFusion Administrator.
    this.datasource = "CareBridgeDSN";

    // Application lifecycle.
    this.applicationTimeout = createTimeSpan(0, 2, 0, 0);

    // Session management.
    this.sessionManagement = true;
    this.sessionTimeout = createTimeSpan(0, 0, 30, 0);
    this.setClientCookies = true;
    this.setDomainCookies = false;
    this.sessionType = "cfml";

    // Character encoding.
    this.charset = "utf-8";


    /*
    |--------------------------------------------------------------------------
    | APPLICATION START
    |--------------------------------------------------------------------------
    */

    public boolean function onApplicationStart() output="false" {

        application.name = "CareBridge HIS";
        application.version = "0.1.0";
        application.environment = "DEVELOPMENT";

        application.startedAt = now();
        application.datasource = this.datasource;

        application.organisationCode = "CB-DEMO";

        application.maintenanceMode = false;

        return true;
    }


    /*
    |--------------------------------------------------------------------------
    | SESSION START
    |--------------------------------------------------------------------------
    */

    public void function onSessionStart() output="false" {

        // Authentication state.
        session.authenticated = false;
        session.userId = 0;
        session.username = "";

        // Organisation and facility context.
        session.organisationId = 0;
        session.activeFacilityId = 0;

        // Authorisation context.
        session.roles = [];
        session.permissions = [];

        // Session activity tracking.
        session.authenticatedAt = "";
        session.lastActivityAt = now();

        // CSRF token for future protected forms.
        session.csrfToken = lCase(
            replace(createUUID(), "-", "", "all")
        );
    }


    /*
    |--------------------------------------------------------------------------
    | REQUEST START
    |--------------------------------------------------------------------------
    */

    public boolean function onRequestStart(
        required string targetPage
    ) output="false" {

        request.requestId = createUUID();
        request.requestStartedAt = getTickCount();

        request.applicationName = application.name;
        request.datasource = application.datasource;

        // Development environment: no authentication enforcement yet.
        // Authentication middleware will be introduced in a later step.

        return true;
    }


    /*
    |--------------------------------------------------------------------------
    | SESSION END
    |--------------------------------------------------------------------------
    */

    public void function onSessionEnd(
        required struct sessionScope,
        required struct applicationScope
    ) output="false" {

        // Session cleanup can be extended when authentication is implemented.

        return;
    }


    /*
    |--------------------------------------------------------------------------
    | APPLICATION END
    |--------------------------------------------------------------------------
    */

    public void function onApplicationEnd(
        required struct applicationScope
    ) output="false" {

        // Application shutdown hook.

        return;
    }


    /*
    |--------------------------------------------------------------------------
    | CENTRAL ERROR HANDLING
    |--------------------------------------------------------------------------
    */

    public void function onError(
        required any exception,
        required string eventName
    ) output="false" {

        var errorMessage = "CareBridge application error.";

        if (structKeyExists(arguments.exception, "message")) {
            errorMessage = arguments.exception.message;
        }

       writeLog(
            file = "carebridge",
            type = "error",
            text = "Request ID: #request.requestId#"
                & " | Event: #arguments.eventName#"
                & " | Type: #structKeyExists(arguments.exception, 'type') ? arguments.exception.type : 'Unknown'#"
                & " | Message: #structKeyExists(arguments.exception, 'message') ? arguments.exception.message : 'No message'#"
                & " | Detail: #structKeyExists(arguments.exception, 'detail') ? arguments.exception.detail : 'No detail'#"
        );

        cfheader(
            statuscode = 500,
            statustext = "Internal Server Error"
        );

        writeOutput("
            <!DOCTYPE html>
            <html lang='en'>
            <head>
                <meta charset='UTF-8'>
                <title>CareBridge - System Error</title>
            </head>
            <body>
                <h1>Something went wrong</h1>
                <p>CareBridge could not complete your request.</p>
                <p>Please contact the system administrator.</p>
            </body>
            </html>
        ");

        return;
    }

}
