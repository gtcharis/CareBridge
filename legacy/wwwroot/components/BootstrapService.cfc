
component output="false" {

    variables.datasource = "";
    variables.passwordService = "";


    public any function init(string datasource = "") output="false" {

        variables.datasource = len(trim(arguments.datasource))
            ? arguments.datasource
            : "CareBridgeDSN";

        variables.passwordService = new components.PasswordService();

        return this;
    }


    /**
     * Provision the first network administrator.
     * This operation is permitted only once.
     */
    public struct function createInitialAdministrator(
        required numeric organisationId,
        required string username,
        required string email,
        required string firstName,
        required string lastName,
        required string password
    ) output="false" {

        var result = {
            success = false,
            message = "Bootstrap could not be completed.",
            userId = 0
        };

        var existingAdmin = queryNew("");
        var roleRecord = queryNew("");
        var facilityRecords = queryNew("");
        var createdUser = queryNew("");
        var userId = 0;
        var passwordHash = "";
        var cleanUsername = trim(arguments.username);
        var cleanEmail = lCase(trim(arguments.email));
        var cleanFirstName = trim(arguments.firstName);
        var cleanLastName = trim(arguments.lastName);

        if (arguments.organisationId LTE 0) {
            throw(
                type = "CareBridge.Bootstrap.InvalidOrganisation",
                message = "A valid organisation is required."
            );
        }

        if (
            !len(cleanUsername)
            OR !len(cleanEmail)
            OR !len(cleanFirstName)
            OR !len(cleanLastName)
        ) {
            throw(
                type = "CareBridge.Bootstrap.InvalidDetails",
                message = "All administrator details are required."
            );
        }

        if (!isValid("email", cleanEmail)) {
            throw(
                type = "CareBridge.Bootstrap.InvalidEmail",
                message = "Enter a valid email address."
            );
        }

        // Hash before opening the database transaction.
        passwordHash = variables.passwordService.hashPassword(
            arguments.password
        );

        transaction {

            // Serialise bootstrap attempts for this organisation.
            // The organisation row is locked until the transaction ends.
            var organisationRecord = queryExecute(
                "
                    SELECT id
                    FROM organisations
                    WHERE id = :organisationId
                    FOR UPDATE
                ",
                {
                    organisationId = {
                        value = arguments.organisationId,
                        cfsqltype = "cf_sql_bigint"
                    }
                },
                {
                    datasource = variables.datasource
                }
            );

            if (organisationRecord.recordCount EQ 0) {
                throw(
                    type = "CareBridge.Bootstrap.OrganisationNotFound",
                    message = "The requested organisation does not exist."
                );
            }

            // Refuse bootstrap if a network administrator already exists.
            existingAdmin = queryExecute(
                "
                    SELECT ura.id
                    FROM user_role_assignments ura
                    INNER JOIN roles r
                        ON r.id = ura.role_id
                       AND r.organisation_id = ura.organisation_id
                    WHERE ura.organisation_id = :organisationId
                      AND r.role_code = 'NETWORK_ADMIN'
                      AND r.status = 'ACTIVE'
                      AND ura.facility_id IS NULL
                      AND ura.revoked_at IS NULL
                    LIMIT 1
                ",
                {
                    organisationId = {
                        value = arguments.organisationId,
                        cfsqltype = "cf_sql_bigint"
                    }
                },
                {
                    datasource = variables.datasource
                }
            );

            if (existingAdmin.recordCount GT 0) {
                throw(
                    type = "CareBridge.Bootstrap.AlreadyCompleted",
                    message = "A network administrator already exists. Bootstrap is disabled."
                );
            }

            // Confirm the system role exists.
            roleRecord = queryExecute(
                "
                    SELECT id
                    FROM roles
                    WHERE organisation_id = :organisationId
                      AND role_code = 'NETWORK_ADMIN'
                      AND status = 'ACTIVE'
                    LIMIT 1
                ",
                {
                    organisationId = {
                        value = arguments.organisationId,
                        cfsqltype = "cf_sql_bigint"
                    }
                },
                {
                    datasource = variables.datasource
                }
            );

            if (roleRecord.recordCount EQ 0) {
                throw(
                    type = "CareBridge.Bootstrap.RoleMissing",
                    message = "The NETWORK_ADMIN role is not configured."
                );
            }

            // Get the organisation's facilities.
            facilityRecords = queryExecute(
                "
                    SELECT id
                    FROM facilities
                    WHERE organisation_id = :organisationId
                    ORDER BY id
                ",
                {
                    organisationId = {
                        value = arguments.organisationId,
                        cfsqltype = "cf_sql_bigint"
                    }
                },
                {
                    datasource = variables.datasource
                }
            );

            if (facilityRecords.recordCount EQ 0) {
                throw(
                    type = "CareBridge.Bootstrap.NoFacilities",
                    message = "No facilities are configured for this organisation."
                );
            }

            // Create the initial user account.
            queryExecute(
                "
                    INSERT INTO users (
                        organisation_id,
                        username,
                        email,
                        password_hash,
                        first_name,
                        last_name,
                        status,
                        failed_login_count
                    ) VALUES (
                        :organisationId,
                        :username,
                        :email,
                        :passwordHash,
                        :firstName,
                        :lastName,
                        'ACTIVE',
                        0
                    )
                ",
                {
                    organisationId = {
                        value = arguments.organisationId,
                        cfsqltype = "cf_sql_bigint"
                    },
                    username = {
                        value = cleanUsername,
                        cfsqltype = "cf_sql_varchar"
                    },
                    email = {
                        value = cleanEmail,
                        cfsqltype = "cf_sql_varchar"
                    },
                    passwordHash = {
                        value = passwordHash,
                        cfsqltype = "cf_sql_varchar"
                    },
                    firstName = {
                        value = cleanFirstName,
                        cfsqltype = "cf_sql_varchar"
                    },
                    lastName = {
                        value = cleanLastName,
                        cfsqltype = "cf_sql_varchar"
                    }
                },
                {
                    datasource = variables.datasource
                }
            );

            // Retrieve the newly created ID on this transaction connection.
            createdUser = queryExecute(
                "SELECT LAST_INSERT_ID() AS id",
                [],
                {
                    datasource = variables.datasource
                }
            );

            userId = val(createdUser.id[1]);

            if (userId LTE 0) {
                throw(
                    type = "CareBridge.Bootstrap.UserCreationFailed",
                    message = "The administrator account could not be created."
                );
            }

            // One-time bootstrap exception:
            // The initial administrator is recorded as the assigning actor
            // because assigned_by is a mandatory foreign key.
            queryExecute(
                "
                    INSERT INTO user_role_assignments (
                        organisation_id,
                        user_id,
                        role_id,
                        facility_id,
                        assigned_by,
                        assigned_at
                    ) VALUES (
                        :organisationId,
                        :userId,
                        :roleId,
                        NULL,
                        :assignedBy,
                        CURRENT_TIMESTAMP(3)
                    )
                ",
                {
                    organisationId = {
                        value = arguments.organisationId,
                        cfsqltype = "cf_sql_bigint"
                    },
                    userId = {
                        value = userId,
                        cfsqltype = "cf_sql_bigint"
                    },
                    roleId = {
                        value = roleRecord.id[1],
                        cfsqltype = "cf_sql_bigint"
                    },
                    assignedBy = {
                        value = userId,
                        cfsqltype = "cf_sql_bigint"
                    }
                },
                {
                    datasource = variables.datasource
                }
            );

            // Give the network administrator access to every facility.
            for (var i = 1; i LTE facilityRecords.recordCount; i++) {

                queryExecute(
                    "
                        INSERT INTO user_facility_assignments (
                            organisation_id,
                            user_id,
                            facility_id,
                            assigned_by,
                            assigned_at
                        ) VALUES (
                            :organisationId,
                            :userId,
                            :facilityId,
                            :assignedBy,
                            CURRENT_TIMESTAMP(3)
                        )
                    ",
                    {
                        organisationId = {
                            value = arguments.organisationId,
                            cfsqltype = "cf_sql_bigint"
                        },
                        userId = {
                            value = userId,
                            cfsqltype = "cf_sql_bigint"
                        },
                        facilityId = {
                            value = facilityRecords.id[i],
                            cfsqltype = "cf_sql_bigint"
                        },
                        assignedBy = {
                            value = userId,
                            cfsqltype = "cf_sql_bigint"
                        }
                    },
                    {
                        datasource = variables.datasource
                    }
                );

            }

            // Record the initial provisioning event.
            queryExecute(
                "
                    INSERT INTO authentication_events (
                        organisation_id,
                        user_id,
                        username_attempted,
                        event_type,
                        outcome,
                        occurred_at,
                        details
                    ) VALUES (
                        :organisationId,
                        :userId,
                        :username,
                        'BOOTSTRAP',
                        'SUCCESS',
                        CURRENT_TIMESTAMP(3),
                        'Initial network administrator provisioned.'
                    )
                ",
                {
                    organisationId = {
                        value = arguments.organisationId,
                        cfsqltype = "cf_sql_bigint"
                    },
                    userId = {
                        value = userId,
                        cfsqltype = "cf_sql_bigint"
                    },
                    username = {
                        value = cleanUsername,
                        cfsqltype = "cf_sql_varchar"
                    }
                },
                {
                    datasource = variables.datasource
                }
            );

            result.success = true;
            result.message = "Initial network administrator created successfully.";
            result.userId = userId;
        }

        return result;
    }

}
