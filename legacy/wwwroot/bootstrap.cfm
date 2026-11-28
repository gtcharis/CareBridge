
<cfscript>
pageTitle = "Initial Administrator Setup";
errorMessage = "";
successMessage = "";
bootstrapComplete = false;

if (cgi.request_method EQ "POST") {
    try {
        if (
            !structKeyExists(form, "csrfToken") ||
            !structKeyExists(session, "csrfToken") ||
            compare(form.csrfToken, session.csrfToken) NEQ 0
        ) {
            throw(
                type = "CareBridge.Security.CSRF",
                message = "Your setup session has expired. Refresh the page and try again."
            );
        }

        requiredFields = [
            "username", "email", "firstName",
            "lastName", "password", "confirmPassword"
        ];

        for (fieldName in requiredFields) {
            if (!structKeyExists(form, fieldName) || !len(trim(form[fieldName]))) {
                throw(
                    type = "CareBridge.Validation.Required",
                    message = "Please complete all fields."
                );
            }
        }

        if (len(form.username) GT 80 || len(form.email) GT 180 ||
            len(form.firstName) GT 100 || len(form.lastName) GT 100) {
            throw(
                type = "CareBridge.Validation.Length",
                message = "One or more fields exceed the permitted length."
            );
        }

        if (len(form.password) LT 12) {
            throw(
                type = "CareBridge.Validation.Password",
                message = "Use a password of at least 12 characters."
            );
        }

        if (form.password NEQ form.confirmPassword) {
            throw(
                type = "CareBridge.Validation.PasswordMismatch",
                message = "The passwords do not match."
            );
        }

        bootstrapService = new components.BootstrapService().init("CareBridgeDSN");

        bootstrapResult = bootstrapService.createInitialAdministrator(
            organisationId = 1,
            username = trim(form.username),
            email = trim(form.email),
            firstName = trim(form.firstName),
            lastName = trim(form.lastName),
            password = form.password
        );

        if (bootstrapResult.success) {
            bootstrapComplete = true;
            successMessage = "The initial Network Administrator account has been created.";
            // Rotate the CSRF token after successful provisioning.
            session.csrfToken = lCase(replace(createUUID(), "-", "", "all"));
        } else {
            errorMessage = bootstrapResult.message;
        }

    } catch (any e) {
        errorMessage = e.message;
        writeLog(
            file = "carebridge",
            type = "warning",
            text = "Administrator bootstrap request failed. Type: #e.type# | Message: #e.message#"
        );
    }
}
</cfscript>

<!DOCTYPE html>
<html lang="en">
<head>
    <meta charset="UTF-8">
    <meta name="viewport" content="width=device-width, initial-scale=1">
    <title><cfoutput>#encodeForHTML(pageTitle)# | CareBridge HIS</cfoutput></title>
    <style>
        * { box-sizing: border-box; }
        body {
            margin: 0;
            min-height: 100vh;
            display: grid;
            place-items: center;
            padding: 32px 16px;
            background: #f3f6fa;
            color: #172b4d;
            font-family: Arial, sans-serif;
        }
        .panel {
            width: 100%;
            max-width: 520px;
            padding: 36px;
            background: #fff;
            border: 1px solid #e2e8f0;
            border-radius: 14px;
            box-shadow: 0 12px 36px rgba(20, 40, 70, .08);
        }
        .brand { font-size: 13px; font-weight: 700; letter-spacing: 2px; color: #167d8d; }
        h1 { margin: 12px 0 8px; font-size: 25px; }
        .intro { color: #64748b; line-height: 1.6; font-size: 14px; margin-bottom: 25px; }
        label { display: block; margin: 15px 0 7px; font-size: 13px; font-weight: 700; }
        input {
            width: 100%;
            padding: 12px 13px;
            border: 1px solid #cbd5e1;
            border-radius: 7px;
            font-size: 14px;
        }
        input:focus { outline: 2px solid #9bd5dc; border-color: #167d8d; }
        button {
            width: 100%;
            margin-top: 24px;
            padding: 13px;
            border: 0;
            border-radius: 7px;
            background: #116b7a;
            color: white;
            font-size: 14px;
            font-weight: 700;
            cursor: pointer;
        }
        button:hover { background: #0d5966; }
        .notice { padding: 12px 14px; border-radius: 7px; margin: 18px 0; font-size: 14px; line-height: 1.5; }
        .error { background: #fff1f0; color: #a32620; border: 1px solid #ffd2ce; }
        .success { background: #edf9f2; color: #17663a; border: 1px solid #c8ead4; }
        .footnote { margin-top: 22px; color: #8492a6; font-size: 12px; line-height: 1.5; }
        a { color: #116b7a; font-weight: 700; }
    </style>
</head>
<body>
    <main class="panel">
        <div class="brand">CAREBRIDGE HIS</div>
        <h1>Initial administrator setup</h1>
        <p class="intro">
            Provision the first Network Administrator for the
            CareBridge Demonstration Network.
        </p>

        <cfif len(errorMessage)>
            <div class="notice error">
                <cfoutput>#encodeForHTML(errorMessage)#</cfoutput>
            </div>
        </cfif>

        <cfif bootstrapComplete>
            <div class="notice success">
                <cfoutput>#encodeForHTML(successMessage)#</cfoutput>
            </div>
            <p>Your administrator account has network-level access and has been assigned to the available facilities.</p>
            <p><a href="login.cfm">Continue to sign in</a></p>
        <cfelse>
            <form method="post" action="bootstrap.cfm" autocomplete="off">
                <cfoutput>
                    <input type="hidden" name="csrfToken"
                           value="#encodeForHTMLAttribute(session.csrfToken)#">
                </cfoutput>

                <label for="firstName">First name</label>
                <input id="firstName" name="firstName" maxlength="100" required>

                <label for="lastName">Last name</label>
                <input id="lastName" name="lastName" maxlength="100" required>

                <label for="username">Username</label>
                <input id="username" name="username" maxlength="80"
                       autocomplete="username" required>

                <label for="email">Email address</label>
                <input id="email" name="email" type="email" maxlength="180" required>

                <label for="password">Administrator password</label>
                <input id="password" name="password" type="password"
                       minlength="12" autocomplete="new-password" required>

                <label for="confirmPassword">Confirm password</label>
                <input id="confirmPassword" name="confirmPassword"
                       type="password" minlength="12"
                       autocomplete="new-password" required>

                <button type="submit">Create Network Administrator</button>
            </form>
        </cfif>

        <p class="footnote">
            Development demonstration environment. Use a unique password.
            The bootstrap operation is designed to run only once.
        </p>
    </main>
</body>
</html>
