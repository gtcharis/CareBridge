
<cfsetting showdebugoutput="false">

<cftry>
    <cfquery name="qMigration" datasource="CareBridgeDSN">
        SELECT version, description, applied_at
        FROM schema_migrations
        ORDER BY applied_at DESC
        LIMIT 1
    </cfquery>

    <cfquery name="qOrganisation" datasource="CareBridgeDSN">
        SELECT organisation_code, name, status
        FROM organisations
        WHERE organisation_code = <cfqueryparam value="CB-DEMO" cfsqltype="cf_sql_varchar">
    </cfquery>

    <cfquery name="qFacilities" datasource="CareBridgeDSN">
        SELECT facility_code, name, facility_type
        FROM facilities
        ORDER BY facility_code
    </cfquery>

    <cfoutput>
        <h1>CareBridge Database Integration Check</h1>
        <p>Datasource: CareBridgeDSN</p>
        <p>Migration: #encodeForHTML(qMigration.version)#</p>
        <p>Organisation: #encodeForHTML(qOrganisation.name)#</p>

        <h2>Facilities</h2>
        <ul>
            <cfloop query="qFacilities">
                <li>
                    #encodeForHTML(qFacilities.name)#
                    (#encodeForHTML(qFacilities.facility_type)#)
                </li>
            </cfloop>
        </ul>

        <p>Integration status: SUCCESS</p>
    </cfoutput>

    <cfcatch type="any">
        <h1>Database Integration Check Failed</h1>
        <cflog file="carebridge" type="error"
            text="Schema integration check failed: #cfcatch.message#">
        <cfoutput>
            <p>#encodeForHTML(cfcatch.message)#</p>
        </cfoutput>
    </cfcatch>
</cftry>
