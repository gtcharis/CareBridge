
<cfscript>
writeOutput("<h1>CareBridge Password Service Diagnostic</h1>");

try {
    passwordService = new components.PasswordService();

    testPassword = "CareBridge-Demo-Password-2026!";
    generatedHash = passwordService.hashPassword(testPassword);

    correctPassword = passwordService.verifyPassword(
        testPassword,
        generatedHash
    );

    incorrectPassword = passwordService.verifyPassword(
        "Wrong-Password-2026!",
        generatedHash
    );

    malformedPassword = passwordService.verifyPassword(
        testPassword,
        "not-a-valid-password-hash"
    );

    writeOutput("<p>Hash generated: " & (len(generatedHash) GT 0 ? "PASS" : "FAIL") & "</p>");
    writeOutput("<p>Correct password accepted: " & (correctPassword ? "PASS" : "FAIL") & "</p>");
    writeOutput("<p>Incorrect password rejected: " & (!incorrectPassword ? "PASS" : "FAIL") & "</p>");
    writeOutput("<p>Malformed hash rejected: " & (!malformedPassword ? "PASS" : "FAIL") & "</p>");

} catch (any e) {
    writeOutput("<h2>Diagnostic exception</h2>");
    writeOutput("<p><strong>Type:</strong> " & encodeForHTML(e.type) & "</p>");
    writeOutput("<p><strong>Message:</strong> " & encodeForHTML(e.message) & "</p>");
    writeOutput("<p><strong>Detail:</strong> " & encodeForHTML(e.detail) & "</p>");

    if (structKeyExists(e, "tagContext")) {
        writeOutput("<h3>Tag context</h3><pre>");
        for (item in e.tagContext) {
            writeOutput(encodeForHTML(
                item.template & " : line " & item.line
            ) & chr(10));
        }
        writeOutput("</pre>");
    }

    if (structKeyExists(e, "stackTrace")) {
        writeOutput("<h3>Stack trace</h3><pre>");
        writeOutput(encodeForHTML(e.stackTrace));
        writeOutput("</pre>");
    }
}
</cfscript>
