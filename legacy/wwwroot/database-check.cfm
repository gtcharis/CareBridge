
<!DOCTYPE html>
<html>
<head>
    <title>CareBridge HIS - Database Integration</title>
</head>
<body>
    <h1>CareBridge HIS</h1>
    <h2>Database Integration Test</h2>

    <cftry>
        <cfquery name="dbCheck" datasource="CareBridgeDSN">
            SELECT
                id,
                check_name,
                check_status,
                checked_at
            FROM infrastructure_db_check
        </cfquery>

        <p>Database connection: SUCCESS</p>

        <cfoutput query="dbCheck">
            <p>Test ID: #id#</p>
            <p>Test: #check_name#</p>
            <p>Status: #check_status#</p>
            <p>Timestamp: #checked_at#</p>
        </cfoutput>

        <cfcatch>
            <h3>Database integration failed</h3>
            <cfdump var="#cfcatch#">
        </cfcatch>
    </cftry>
</body>
</html>
