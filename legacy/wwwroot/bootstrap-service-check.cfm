
<cfscript>
try {
    bootstrapService = new components.BootstrapService().init("CareBridgeDSN");

    writeOutput("<h1>CareBridge Bootstrap Service</h1>");
    writeOutput("<p>Component initialisation: PASS</p>");

} catch (any e) {
    writeOutput("<h2>Bootstrap Service Error</h2>");
    writeOutput("<p>Type: " & encodeForHTML(e.type) & "</p>");
    writeOutput("<p>Message: " & encodeForHTML(e.message) & "</p>");
    writeOutput("<p>Detail: " & encodeForHTML(e.detail) & "</p>");

    if (structKeyExists(e, "tagContext")) {
        for (item in e.tagContext) {
            writeOutput(
                "<p>" & encodeForHTML(item.template & " : line " & item.line) & "</p>"
            );
        }
    }
}
</cfscript>
