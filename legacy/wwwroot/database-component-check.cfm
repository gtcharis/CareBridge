
<cfsetting showdebugoutput="false">

<cftry>

    <cfscript>
        db = new components.Database().init("CareBridgeDSN");

        qOrganisation = db.execute(
            "
                SELECT
                    organisation_code,
                    name,
                    status
                FROM organisations
                WHERE organisation_code = ?
            ",
            [
                {
                    value = "CB-DEMO",
                    cfsqltype = "cf_sql_varchar"
                }
            ]
        );

        qFacilities = db.execute(
            "
                SELECT
                    facility_code,
                    name,
                    facility_type
                FROM facilities
                ORDER BY facility_code
            "
        );
    </cfscript>

    <cfoutput>
        <h1>CareBridge Database Component Check</h1>

        <p>Datasource: #encodeForHTML(db.getDatasource())#</p>

        <cfif qOrganisation.recordCount EQ 1>
            <p>Organisation:
                #encodeForHTML(qOrganisation.name)#
            </p>
        <cfelse>
            <p>Organisation not found.</p>
        </cfif>

        <h2>Facilities (#qFacilities.recordCount#)</h2>

        <ul>
            <cfloop query="qFacilities">
                <li>
                    #encodeForHTML(qFacilities.name)#
                    (#encodeForHTML(qFacilities.facility_type)#)
                </li>
            </cfloop>
        </ul>

        <p>Database component status: SUCCESS</p>
    </cfoutput>

    <cfcatch type="any">

        <h1>Database Component Check Failed</h1>

        <cfoutput>
            <p>#encodeForHTML(cfcatch.message)#</p>
            <p>#encodeForHTML(cfcatch.detail)#</p>
        </cfoutput>

    </cfcatch>

</cftry>
