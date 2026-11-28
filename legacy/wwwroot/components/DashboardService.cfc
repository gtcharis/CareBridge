component output="false" {

    variables.datasource = "CareBridgeDSN";

    public any function init(string datasource = "CareBridgeDSN") output="false" {
        variables.datasource = arguments.datasource;
        return this;
    }

    private numeric function countValue(
        required string sql,
        required struct params
    ) output="false" {
        var result = queryExecute(
            arguments.sql,
            arguments.params,
            { datasource = variables.datasource }
        );
        if (result.recordCount EQ 0) return 0;
        return val(result.total[1]);
    }

    private struct function scope(required numeric organisationId, numeric facilityId = 0) output="false" {
        var whereClause = "organisation_id = :organisationId";
        var params = {
            organisationId = {
                value = arguments.organisationId,
                cfsqltype = "cf_sql_bigint"
            }
        };
        if (arguments.facilityId GT 0) {
            whereClause &= " AND facility_id = :facilityId";
            params.facilityId = {
                value = arguments.facilityId,
                cfsqltype = "cf_sql_bigint"
            };
        }
        return { clause = whereClause, params = params };
    }

    public struct function getDashboard(
        required numeric organisationId,
        numeric facilityId = 0,
        boolean networkWorkspace = false
    ) output="false" {
        if (arguments.networkWorkspace) {
            return getNetworkDashboard(arguments.organisationId);
        }
        if (arguments.facilityId LTE 0) {
            throw(
                type = "CareBridge.Dashboard.InvalidWorkspace",
                message = "A facility workspace requires an active facility."
            );
        }
        return getFacilityDashboard(arguments.organisationId, arguments.facilityId);
    }

    private struct function getNetworkDashboard(required numeric organisationId) output="false" {
        var p = {
            organisationId = {
                value = arguments.organisationId,
                cfsqltype = "cf_sql_bigint"
            }
        };
        var metrics = {};
        metrics.facilities = countValue(
            "SELECT COUNT(*) AS total FROM facilities WHERE organisation_id = :organisationId AND status = 'ACTIVE'", p
        );
        metrics.users = countValue(
            "SELECT COUNT(*) AS total FROM users WHERE organisation_id = :organisationId AND status = 'ACTIVE'", p
        );
        metrics.patients = countValue(
            "SELECT COUNT(*) AS total FROM patients WHERE organisation_id = :organisationId AND status = 'ACTIVE'", p
        );
        metrics.appointmentsToday = countValue(
            "SELECT COUNT(*) AS total FROM appointments WHERE organisation_id = :organisationId AND DATE(scheduled_start) = CURRENT_DATE() AND status NOT IN ('CANCELLED','NO_SHOW')", p
        );
        metrics.openEncounters = countValue(
            "SELECT COUNT(*) AS total FROM encounters WHERE organisation_id = :organisationId AND status = 'OPEN'", p
        );
        metrics.waitingPatients = countValue(
            "SELECT COUNT(*) AS total FROM queue_entries WHERE organisation_id = :organisationId AND status IN ('WAITING','CALLED')", p
        );

        var facilityRows = queryExecute(
            "
                SELECT
                    f.id,
                    f.facility_code,
                    f.name,
                    f.facility_type,
                    f.status,
                    (SELECT COUNT(*) FROM appointments a
                     WHERE a.facility_id = f.id
                       AND a.organisation_id = f.organisation_id
                       AND DATE(a.scheduled_start) = CURRENT_DATE()
                       AND a.status NOT IN ('CANCELLED','NO_SHOW')) AS appointments_today,
                    (SELECT COUNT(*) FROM encounters e
                     WHERE e.facility_id = f.id
                       AND e.organisation_id = f.organisation_id
                       AND e.status = 'OPEN') AS open_encounters,
                    (SELECT COUNT(*) FROM queue_entries q
                     WHERE q.facility_id = f.id
                       AND q.organisation_id = f.organisation_id
                       AND q.status IN ('WAITING','CALLED')) AS waiting_patients
                FROM facilities f
                WHERE f.organisation_id = :organisationId
                  AND f.status = 'ACTIVE'
                ORDER BY f.name
            ",
            p,
            { datasource = variables.datasource }
        );

        return {
            workspaceType = "NETWORK",
            metrics = metrics,
            facilities = facilityRows,
            generatedAt = now()
        };
    }

    private struct function getFacilityDashboard(
        required numeric organisationId,
        required numeric facilityId
    ) output="false" {
        var p = {
            organisationId = {
                value = arguments.organisationId,
                cfsqltype = "cf_sql_bigint"
            },
            facilityId = {
                value = arguments.facilityId,
                cfsqltype = "cf_sql_bigint"
            }
        };
        var facilityRows = queryExecute(
            "SELECT id, facility_code, name, facility_type FROM facilities WHERE id = :facilityId AND organisation_id = :organisationId AND status = 'ACTIVE' LIMIT 1",
            p,
            { datasource = variables.datasource }
        );
        if (facilityRows.recordCount NEQ 1) {
            throw(
                type = "CareBridge.Dashboard.FacilityUnavailable",
                message = "The selected facility is unavailable."
            );
        }

        var metrics = {};
        metrics.appointmentsToday = countValue(
            "SELECT COUNT(*) AS total FROM appointments WHERE organisation_id = :organisationId AND facility_id = :facilityId AND DATE(scheduled_start) = CURRENT_DATE() AND status NOT IN ('CANCELLED','NO_SHOW')", p
        );
        metrics.openEncounters = countValue(
            "SELECT COUNT(*) AS total FROM encounters WHERE organisation_id = :organisationId AND facility_id = :facilityId AND status = 'OPEN'", p
        );
        metrics.waitingPatients = countValue(
            "SELECT COUNT(*) AS total FROM queue_entries WHERE organisation_id = :organisationId AND facility_id = :facilityId AND status IN ('WAITING','CALLED')", p
        );
        metrics.pendingLabOrders = countValue(
            "SELECT COUNT(*) AS total FROM lab_orders WHERE organisation_id = :organisationId AND facility_id = :facilityId AND status IN ('ORDERED','COLLECTED','IN_PROGRESS')", p
        );
        metrics.activePrescriptions = countValue(
            "SELECT COUNT(*) AS total FROM prescriptions WHERE organisation_id = :organisationId AND facility_id = :facilityId AND status = 'ACTIVE'", p
        );
        metrics.patientsSeen = countValue(
            "SELECT COUNT(DISTINCT patient_id) AS total FROM encounters WHERE organisation_id = :organisationId AND facility_id = :facilityId", p
        );

        var departmentRows = queryExecute(
            "
                SELECT
                    d.id,
                    d.department_code,
                    d.name,
                    d.status,
                    (SELECT COUNT(*) FROM appointments a
                     WHERE a.department_id = d.id
                       AND a.facility_id = d.facility_id
                       AND a.organisation_id = d.organisation_id
                       AND DATE(a.scheduled_start) = CURRENT_DATE()
                       AND a.status NOT IN ('CANCELLED','NO_SHOW')) AS appointments_today,
                    (SELECT COUNT(*) FROM encounters e
                     WHERE e.department_id = d.id
                       AND e.facility_id = d.facility_id
                       AND e.organisation_id = d.organisation_id
                       AND e.status = 'OPEN') AS open_encounters
                FROM departments d
                WHERE d.organisation_id = :organisationId
                  AND d.facility_id = :facilityId
                  AND d.status = 'ACTIVE'
                ORDER BY d.name
            ",
            p,
            { datasource = variables.datasource }
        );

        return {
            workspaceType = "FACILITY",
            facility = {
                id = facilityRows.id[1],
                code = facilityRows.facility_code[1],
                name = facilityRows.name[1],
                type = facilityRows.facility_type[1]
            },
            metrics = metrics,
            departments = departmentRows,
            generatedAt = now()
        };
    }
}
