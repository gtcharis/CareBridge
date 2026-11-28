
component output="false" {

    variables.datasource = "CareBridgeDSN";

    public any function init(string datasource = "CareBridgeDSN") output="false" {
        variables.datasource = arguments.datasource;
        return this;
    }

    /**
     * Resolve a user's active roles, permissions and facility assignments.
     */
    public struct function getUserAccess(
        required numeric userId,
        required numeric organisationId
    ) output="false" {

        var rolesQuery = queryExecute(
            "
                SELECT DISTINCT
                    r.id AS role_id,
                    r.role_code,
                    r.role_name,
                    ura.facility_id
                FROM user_role_assignments ura
                INNER JOIN roles r
                    ON r.id = ura.role_id
                   AND r.organisation_id = ura.organisation_id
                WHERE ura.user_id = :userId
                  AND ura.organisation_id = :organisationId
                  AND ura.revoked_at IS NULL
                  AND r.status = 'ACTIVE'
            ",
            {
                userId = {
                    value = arguments.userId,
                    cfsqltype = "cf_sql_bigint"
                },
                organisationId = {
                    value = arguments.organisationId,
                    cfsqltype = "cf_sql_bigint"
                }
            },
            { datasource = variables.datasource }
        );

        var permissionsQuery = queryExecute(
            "
                SELECT DISTINCT
                    p.permission_code
                FROM user_role_assignments ura
                INNER JOIN roles r
                    ON r.id = ura.role_id
                   AND r.organisation_id = ura.organisation_id
                INNER JOIN role_permissions rp
                    ON rp.role_id = r.id
                INNER JOIN permissions p
                    ON p.id = rp.permission_id
                WHERE ura.user_id = :userId
                  AND ura.organisation_id = :organisationId
                  AND ura.revoked_at IS NULL
                  AND r.status = 'ACTIVE'
            ",
            {
                userId = {
                    value = arguments.userId,
                    cfsqltype = "cf_sql_bigint"
                },
                organisationId = {
                    value = arguments.organisationId,
                    cfsqltype = "cf_sql_bigint"
                }
            },
            { datasource = variables.datasource }
        );

        var facilitiesQuery = queryExecute(
            "
                SELECT DISTINCT
                    f.id,
                    f.facility_code,
                    f.name AS facility_name,
                    f.facility_type
                FROM user_facility_assignments ufa
                INNER JOIN facilities f
                    ON f.id = ufa.facility_id
                   AND f.organisation_id = ufa.organisation_id
                WHERE ufa.user_id = :userId
                  AND ufa.organisation_id = :organisationId
                  AND ufa.revoked_at IS NULL
                  AND f.status = 'ACTIVE'
                ORDER BY f.name
            ",
            {
                userId = {
                    value = arguments.userId,
                    cfsqltype = "cf_sql_bigint"
                },
                organisationId = {
                    value = arguments.organisationId,
                    cfsqltype = "cf_sql_bigint"
                }
            },
            { datasource = variables.datasource }
        );

        var roleList = [];
        var permissionList = [];
        var facilityList = [];
        var isNetworkAdmin = false;
        var i = 0;
        var j = 0;
        var k = 0;
        var roleFacilityId = 0;

        // Resolve active role assignments.
        for (i = 1; i <= rolesQuery.recordCount; i++) {

            roleFacilityId = 0;

            if (!isNull(rolesQuery.facility_id[i])) {
                roleFacilityId = val(rolesQuery.facility_id[i]);
            }

            arrayAppend(roleList, {
                roleId = rolesQuery.role_id[i],
                roleCode = rolesQuery.role_code[i],
                roleName = rolesQuery.role_name[i],
                facilityId = roleFacilityId
            });

            // Network access requires a network-scoped role assignment.
            if (
                rolesQuery.role_code[i] EQ "NETWORK_ADMIN"
                AND roleFacilityId EQ 0
            ) {
                isNetworkAdmin = true;
            }
        }

        // Resolve effective permissions.
        for (j = 1; j <= permissionsQuery.recordCount; j++) {
            arrayAppend(
                permissionList,
                permissionsQuery.permission_code[j]
            );
        }

        // Resolve active facility assignments.
        for (k = 1; k <= facilitiesQuery.recordCount; k++) {

            arrayAppend(facilityList, {
                id = facilitiesQuery.id[k],
                facility_code = facilitiesQuery.facility_code[k],
                facility_name = facilitiesQuery.facility_name[k],
                facility_type = facilitiesQuery.facility_type[k]
            });
        }

        return {
            roles = roleList,
            permissions = permissionList,
            facilities = facilityList,
            isNetworkAdmin = isNetworkAdmin
        };
    }


    /**
     * Check whether a permission exists in the resolved permission list.
     */
    public boolean function hasPermission(
        required array permissions,
        required string permissionCode
    ) output="false" {

        return arrayFindNoCase(
            arguments.permissions,
            arguments.permissionCode
        ) GT 0;
    }


    /**
     * Check whether a user can access a facility.
     */
    public boolean function canAccessFacility(
        required struct access,
        required numeric facilityId
    ) output="false" {

        if (arguments.facilityId LTE 0) {
            return false;
        }

        if (arguments.access.isNetworkAdmin) {
            return true;
        }

        for (var facility in arguments.access.facilities) {

            if (val(facility.id) EQ arguments.facilityId) {
                return true;
            }
        }

        return false;
    }

}
