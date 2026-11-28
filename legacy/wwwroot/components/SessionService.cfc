
component output="false" {

    variables.datasource = "CareBridgeDSN";
    variables.sessionMinutes = 30;

    public any function init(
        string datasource = "CareBridgeDSN",
        numeric sessionMinutes = 30
    ) output="false" {

        if (!len(trim(arguments.datasource))) {
            throw(
                type = "CareBridge.Session.InvalidDatasource",
                message = "A valid datasource is required."
            );
        }

        if (arguments.sessionMinutes LTE 0) {
            throw(
                type = "CareBridge.Session.InvalidDuration",
                message = "Session duration must be greater than zero."
            );
        }

        variables.datasource = arguments.datasource;
        variables.sessionMinutes = arguments.sessionMinutes;

        return this;
    }


    private string function sha256(required string value) output="false" {

        var digest = createObject(
            "java",
            "java.security.MessageDigest"
        ).getInstance("SHA-256");

        var bytes = digest.digest(
            charsetDecode(arguments.value, "UTF-8")
        );

        return lCase(binaryEncode(bytes, "hex"));
    }


    private string function generateSecureToken() output="false" {

        var secureRandom = createObject(
            "java",
            "java.security.SecureRandom"
        );

        var tokenBytes = createObject(
            "java",
            "java.lang.reflect.Array"
        ).newInstance(
            createObject("java", "java.lang.Byte").TYPE,
            32
        );

        secureRandom.nextBytes(tokenBytes);

        return lCase(binaryEncode(tokenBytes, "hex"));
    }


    /**
     * Create a persisted authentication session.
     */
    public struct function createSession(
        required numeric userId,
        numeric activeFacilityId = 0,
        string ipAddress = "",
        string userAgent = ""
    ) output="false" {

        if (arguments.userId LTE 0) {
            throw(
                type = "CareBridge.Session.InvalidUser",
                message = "A valid user ID is required."
            );
        }

        if (arguments.activeFacilityId LT 0) {
            throw(
                type = "CareBridge.Session.InvalidFacility",
                message = "The facility ID cannot be negative."
            );
        }

        var rawToken = generateSecureToken();
        var tokenHash = sha256(rawToken);
        var expiresAt = dateAdd(
            "n",
            variables.sessionMinutes,
            now()
        );

        var idQuery = queryNew("");
        var userQuery = queryNew("");

        transaction {

            userQuery = queryExecute(
                "
                SELECT id
                FROM users
                WHERE id = :userId
                  AND status = 'ACTIVE'
                LIMIT 1
                FOR UPDATE
                ",
                {
                    userId = {
                        value = arguments.userId,
                        cfsqltype = "cf_sql_bigint"
                    }
                },
                {
                    datasource = variables.datasource
                }
            );

            if (userQuery.recordCount EQ 0) {
                throw(
                    type = "CareBridge.Session.InactiveUser",
                    message = "The user is unavailable for session creation."
                );
            }

            queryExecute(
                "
                INSERT INTO user_sessions (
                    user_id,
                    session_token_hash,
                    active_facility_id,
                    created_at,
                    last_activity_at,
                    expires_at,
                    ip_address,
                    user_agent
                )
                VALUES (
                    :userId,
                    :tokenHash,
                    :facilityId,
                    CURRENT_TIMESTAMP(3),
                    CURRENT_TIMESTAMP(3),
                    :expiresAt,
                    :ipAddress,
                    :userAgent
                )
                ",
                {
                    userId = {
                        value = arguments.userId,
                        cfsqltype = "cf_sql_bigint"
                    },
                    tokenHash = {
                        value = tokenHash,
                        cfsqltype = "cf_sql_char"
                    },
                    facilityId = {
                        value = arguments.activeFacilityId,
                        cfsqltype = "cf_sql_bigint",
                        null = (arguments.activeFacilityId LTE 0)
                    },
                    expiresAt = {
                        value = expiresAt,
                        cfsqltype = "cf_sql_timestamp"
                    },
                    ipAddress = {
                        value = left(arguments.ipAddress, 45),
                        cfsqltype = "cf_sql_varchar"
                    },
                    userAgent = {
                        value = left(arguments.userAgent, 500),
                        cfsqltype = "cf_sql_varchar"
                    }
                },
                {
                    datasource = variables.datasource
                }
            );

            idQuery = queryExecute(
                "SELECT LAST_INSERT_ID() AS id",
                [],
                {
                    datasource = variables.datasource
                }
            );
        }

        return {
            success = true,
            sessionId = val(idQuery.id[1]),
            token = rawToken
        };
    }


    /**
     * Validate a persisted session and refresh its expiry.
     */
    public struct function validateSession(
        required string token
    ) output="false" {

        if (
            !len(trim(arguments.token)) ||
            len(arguments.token) NEQ 64 ||
            !reFind("^[0-9a-fA-F]{64}$", arguments.token)
        ) {
            return { valid = false };
        }

        var tokenHash = sha256(arguments.token);
        var sessionQuery = queryNew("");
        var expiresAt = dateAdd(
            "n",
            variables.sessionMinutes,
            now()
        );
        var sessionFound = false;

        transaction {

            sessionQuery = queryExecute(
                "
                SELECT
                    us.id AS session_id,
                    us.user_id,
                    us.active_facility_id,
                    u.organisation_id,
                    u.username,
                    u.first_name,
                    u.last_name
                FROM user_sessions us
                INNER JOIN users u
                    ON u.id = us.user_id
                WHERE us.session_token_hash = :tokenHash
                  AND us.revoked_at IS NULL
                  AND us.expires_at > CURRENT_TIMESTAMP(3)
                  AND u.status = 'ACTIVE'
                LIMIT 1
                FOR UPDATE
                ",
                {
                    tokenHash = {
                        value = tokenHash,
                        cfsqltype = "cf_sql_char"
                    }
                },
                {
                    datasource = variables.datasource
                }
            );

            if (sessionQuery.recordCount EQ 1) {

                sessionFound = true;

                // The row is locked and has already passed
                // the active, unexpired-session checks.
                // A successful UPDATE without an exception
                // is sufficient; queryExecute does not
                // provide the recordCount property used
                // by the previous implementation.
                queryExecute(
                    "
                    UPDATE user_sessions
                    SET
                        last_activity_at = CURRENT_TIMESTAMP(3),
                        expires_at = :expiresAt
                    WHERE id = :sessionId
                      AND revoked_at IS NULL
                    ",
                    {
                        expiresAt = {
                            value = expiresAt,
                            cfsqltype = "cf_sql_timestamp"
                        },
                        sessionId = {
                            value = sessionQuery.session_id[1],
                            cfsqltype = "cf_sql_bigint"
                        }
                    },
                    {
                        datasource = variables.datasource
                    }
                );
            }
        }

        if (!sessionFound) {
            return { valid = false };
        }

        var activeFacilityId = 0;

        if (!isNull(sessionQuery.active_facility_id[1])) {
            activeFacilityId = val(
                sessionQuery.active_facility_id[1]
            );
        }

        return {
            valid = true,
            sessionId = sessionQuery.session_id[1],
            userId = sessionQuery.user_id[1],
            organisationId = sessionQuery.organisation_id[1],
            username = sessionQuery.username[1],
            firstName = sessionQuery.first_name[1],
            lastName = sessionQuery.last_name[1],
            activeFacilityId = activeFacilityId
        };
    }


    /**
     * Set the active facility for a validated persisted session.
     * Facility assignment authorisation remains the responsibility
     * of AuthorizationService and the calling workspace layer.
     */
    public boolean function setActiveFacility(
        required string token,
        required numeric facilityId,
        required numeric userId,
        required numeric organisationId
    ) output="false" {

        if (
            !len(trim(arguments.token)) ||
            len(arguments.token) NEQ 64 ||
            !reFind("^[0-9a-fA-F]{64}$", arguments.token) ||
            arguments.userId LTE 0 ||
            arguments.organisationId LTE 0 ||
            arguments.facilityId LT 0
        ) {
            return false;
        }

        var tokenHash = sha256(arguments.token);
        var expiresAt = dateAdd(
            "n",
            variables.sessionMinutes,
            now()
        );

        var sessionQuery = queryNew("");
        var facilityQuery = queryNew("");
        var sessionFound = false;
        var facilityValid = true;

        transaction {

            sessionQuery = queryExecute(
                "
                SELECT us.id
                FROM user_sessions us
                INNER JOIN users u
                    ON u.id = us.user_id
                WHERE us.session_token_hash = :tokenHash
                  AND us.user_id = :userId
                  AND u.organisation_id = :organisationId
                  AND us.revoked_at IS NULL
                  AND us.expires_at > CURRENT_TIMESTAMP(3)
                  AND u.status = 'ACTIVE'
                LIMIT 1
                FOR UPDATE
                ",
                {
                    tokenHash = {
                        value = tokenHash,
                        cfsqltype = "cf_sql_char"
                    },
                    userId = {
                        value = arguments.userId,
                        cfsqltype = "cf_sql_bigint"
                    },
                    organisationId = {
                        value = arguments.organisationId,
                        cfsqltype = "cf_sql_bigint"
                    }
                },
                {
                    datasource = variables.datasource
                }
            );

            if (sessionQuery.recordCount EQ 1) {

                sessionFound = true;

                if (arguments.facilityId GT 0) {

                    facilityQuery = queryExecute(
                        "
                        SELECT id
                        FROM facilities
                        WHERE id = :facilityId
                          AND organisation_id = :organisationId
                          AND status = 'ACTIVE'
                        LIMIT 1
                        ",
                        {
                            facilityId = {
                                value = arguments.facilityId,
                                cfsqltype = "cf_sql_bigint"
                            },
                            organisationId = {
                                value = arguments.organisationId,
                                cfsqltype = "cf_sql_bigint"
                            }
                        },
                        {
                            datasource = variables.datasource
                        }
                    );

                    facilityValid = (
                        facilityQuery.recordCount EQ 1
                    );
                }

                if (facilityValid) {

                    queryExecute(
                        "
                        UPDATE user_sessions
                        SET
                            active_facility_id = :facilityId,
                            last_activity_at = CURRENT_TIMESTAMP(3),
                            expires_at = :expiresAt
                        WHERE id = :sessionId
                          AND revoked_at IS NULL
                        ",
                        {
                            facilityId = {
                                value = arguments.facilityId,
                                cfsqltype = "cf_sql_bigint",
                                null = (arguments.facilityId LTE 0)
                            },
                            expiresAt = {
                                value = expiresAt,
                                cfsqltype = "cf_sql_timestamp"
                            },
                            sessionId = {
                                value = sessionQuery.id[1],
                                cfsqltype = "cf_sql_bigint"
                            }
                        },
                        {
                            datasource = variables.datasource
                        }
                    );
                }
            }
        }

        return sessionFound AND facilityValid;
    }


    /**
     * Revoke one persisted session.
     */
    public void function revokeSession(
        required string token
    ) output="false" {

        if (
            !len(trim(arguments.token)) ||
            len(arguments.token) NEQ 64 ||
            !reFind("^[0-9a-fA-F]{64}$", arguments.token)
        ) {
            return;
        }

        queryExecute(
            "
            UPDATE user_sessions
            SET revoked_at = CURRENT_TIMESTAMP(3)
            WHERE session_token_hash = :tokenHash
              AND revoked_at IS NULL
            ",
            {
                tokenHash = {
                    value = sha256(arguments.token),
                    cfsqltype = "cf_sql_char"
                }
            },
            {
                datasource = variables.datasource
            }
        );
    }


    /**
     * Revoke all active sessions for a user.
     */
    public void function revokeAllUserSessions(
        required numeric userId
    ) output="false" {

        if (arguments.userId LTE 0) {
            return;
        }

        queryExecute(
            "
            UPDATE user_sessions
            SET revoked_at = CURRENT_TIMESTAMP(3)
            WHERE user_id = :userId
              AND revoked_at IS NULL
            ",
            {
                userId = {
                    value = arguments.userId,
                    cfsqltype = "cf_sql_bigint"
                }
            },
            {
                datasource = variables.datasource
            }
        );
    }

}
