
<cfscript>
try {
    authService = new components.AuthenticationService().init("CareBridgeDSN");

    policy = authService.getPolicy();

    writeOutput("<h1>CareBridge Authentication Service</h1>");
    writeOutput("<p>Component initialisation: PASS</p>");
    writeOutput("<p>Password algorithm: " & encodeForHTML(policy.algorithm) & "</p>");
    writeOutput("<p>Iterations: " & policy.iterations & "</p>");
    writeOutput("<p>Maximum failed attempts: " & policy.maxFailedAttempts & "</p>");
    writeOutput("<p>Lockout duration: " & policy.lockoutMinutes & " minutes</p>");

} catch (any e) {
    writeOutput("<h2>Authentication Service Error</h2>");
    writeOutput("<p>" & encodeForHTML(e.message) & "</p>");
    writeOutput("<p>" & encodeForHTML(e.detail) & "</p>");

    if (structKeyExists(e, "tagContext")) {
        for (item in e.tagContext) {
            writeOutput(
                "<p>" & encodeForHTML(item.template & " : line " & item.line) & "</p>"
            );
        }
    }
}
</cfscript>
