
component output="false" {

    variables.datasource = "";
    variables.database = "";
    variables.passwordService = "";

    // Configurable authentication policy.
    variables.maxFailedAttempts = 5;
    variables.lockoutMinutes = 15;


    /**
     * Initialise authentication dependencies.
     */
    public any function init(string datasource = "") output="false" {

        variables.datasource = len(trim(arguments.datasource))
            ? arguments.datasource
            : "CareBridgeDSN";

        variables.database = new components.Database().init(
            variables.datasource
        );

        variables.passwordService = new components.PasswordService();

        return this;
    }


    /**
     * Authenticate a user within an organisation.
     *
     * identifier may be a username or email address.
     * Returns a generic failure message to avoid revealing
     * whether an account exists.
     */
    public struct function authenticate(
        required numeric organisationId,
        required string identifier,
        required string password,
        string ipAddress = "",
        string userAgent = ""
    ) output="false" {

        var result = {
            success = false,
            message = "Invalid username or password.",
            user = {}
        };

        var userRecord = queryNew("");
        var userId = 0;
        var userStatus = "";
        var userLockedUntil = "";
        var currentTime = now();
        var nextFailedCount = 0;
        var lockUntil = "";
        var eventOutcome = "";
        var eventDetails = "";

        var cleanIdentifier = left(trim(arguments.identifier), 180);
        var cleanIpAddress = left(trim(arguments.ipAddress), 45);
        var cleanUserAgent = left(trim(arguments.userAgent), 500);

        if (
            arguments.organisationId LTE 0
            OR !len(cleanIdentifier)
            OR !len(arguments.password)
        ) {
            return result;
        }

        transaction {

            // Lock the user row while checking credentials and
            // updating authentication counters.
            userRecord = variables.database.execute(
                "
                    SELECT
                        id,
                        organisation_id,
                        username,
                        email,
                        password_hash,
                        first_name,
                        last_name,
                        status,
                        failed_login_count,
                        locked_until
                    FROM users
                    WHERE organisation_id = :organisationId
                      AND (
                          username = :usernameIdentifier
                          OR email = :emailIdentifier
                      )
                    LIMIT 1
                    FOR UPDATE
                ",
                [
                    {
                        name = "organisationId",
                        value = arguments.organisationId,
                        cfsqltype = "cf_sql_bigint"
                    },
                    {
                        name = "usernameIdentifier",
                        value = cleanIdentifier,
                        cfsqltype = "cf_sql_varchar"
                    },
                    {
                        name = "emailIdentifier",
                        value = cleanIdentifier,
                        cfsqltype = "cf_sql_varchar"
                    }
                ]
            );

            if (userRecord.recordCount EQ 0) {

                // Do not reveal whether the username or email exists.
                recordAuthenticationEvent(
                    organisationId = arguments.organisationId,
                    usernameAttempted = cleanIdentifier,
                    eventOutcome = "FAILED",
                    eventDetails = "Invalid credentials.",
                    ipAddress = cleanIpAddress,
                    userAgent = cleanUserAgent
                );

            } else {

                userId = userRecord.id[1];
                userStatus = uCase(userRecord.status[1]);
                userLockedUntil = userRecord.locked_until[1];

                // Enforce active account status.
                if (userStatus NEQ "ACTIVE") {

                    recordAuthenticationEvent(
                        organisationId = arguments.organisationId,
                        userId = userId,
                        usernameAttempted = cleanIdentifier,
                        eventOutcome = "DENIED",
                        eventDetails = "Account is not active.",
                        ipAddress = cleanIpAddress,
                        userAgent = cleanUserAgent
                    );

                // Enforce an active lockout.
                } else if (
                    isDate(userLockedUntil)
                    AND dateCompare(userLockedUntil, currentTime) GT 0
                ) {

                    recordAuthenticationEvent(
                        organisationId = arguments.organisationId,
                        userId = userId,
                        usernameAttempted = cleanIdentifier,
                        eventOutcome = "BLOCKED",
                        eventDetails = "Account is temporarily locked.",
                        ipAddress = cleanIpAddress,
                        userAgent = cleanUserAgent
                    );

                } else {

                    // Expired lockouts reset the failed attempt counter.
                    if (
                        isDate(userLockedUntil)
                        AND dateCompare(userLockedUntil, currentTime) LTE 0
                    ) {
                        variables.database.execute(
                            "
                                UPDATE users
                                SET failed_login_count = 0,
                                    locked_until = NULL
                                WHERE id = :userId
                                  AND organisation_id = :organisationId
                            ",
                            [
                                {
                                    name = "userId",
                                    value = userId,
                                    cfsqltype = "cf_sql_bigint"
                                },
                                {
                                    name = "organisationId",
                                    value = arguments.organisationId,
                                    cfsqltype = "cf_sql_bigint"
                                }
                            ]
                        );

                        userRecord.failed_login_count[1] = 0;
                    }

                    // Verify the supplied password.
                    if (
                        variables.passwordService.verifyPassword(
                            arguments.password,
                            userRecord.password_hash[1]
                        )
                    ) {

                        // Successful authentication resets lockout state.
                        variables.database.execute(
                            "
                                UPDATE users
                                SET failed_login_count = 0,
                                    locked_until = NULL,
                                    last_login_at = CURRENT_TIMESTAMP(3)
                                WHERE id = :userId
                                  AND organisation_id = :organisationId
                            ",
                            [
                                {
                                    name = "userId",
                                    value = userId,
                                    cfsqltype = "cf_sql_bigint"
                                },
                                {
                                    name = "organisationId",
                                    value = arguments.organisationId,
                                    cfsqltype = "cf_sql_bigint"
                                }
                            ]
                        );

                        recordAuthenticationEvent(
                            organisationId = arguments.organisationId,
                            userId = userId,
                            usernameAttempted = cleanIdentifier,
                            eventOutcome = "SUCCESS",
                            eventDetails = "Authentication successful.",
                            ipAddress = cleanIpAddress,
                            userAgent = cleanUserAgent
                        );

                        result.success = true;
                        result.message = "Authentication successful.";

                        // Never return the password hash.
                        result.user = {
                            id = userId,
                            organisationId = userRecord.organisation_id[1],
                            username = userRecord.username[1],
                            email = userRecord.email[1],
                            firstName = userRecord.first_name[1],
                            lastName = userRecord.last_name[1],
                            status = userStatus
                        };

                    } else {

                        // Increment failed attempts.
                        nextFailedCount =
                            val(userRecord.failed_login_count[1]) + 1;

                        lockUntil = "";

                        if (nextFailedCount GTE variables.maxFailedAttempts) {
                            lockUntil = dateAdd(
                                "n",
                                variables.lockoutMinutes,
                                currentTime
                            );
                        }

                        variables.database.execute(
                            "
                                UPDATE users
                                SET failed_login_count = :failedCount,
                                    locked_until = :lockedUntil
                                WHERE id = :userId
                                  AND organisation_id = :organisationId
                            ",
                            [
                                {
                                    name = "failedCount",
                                    value = nextFailedCount,
                                    cfsqltype = "cf_sql_integer"
                                },
                                {
                                    name = "lockedUntil",
                                    value = lockUntil,
                                    cfsqltype = "cf_sql_timestamp",
                                    null = !isDate(lockUntil)
                                },
                                {
                                    name = "userId",
                                    value = userId,
                                    cfsqltype = "cf_sql_bigint"
                                },
                                {
                                    name = "organisationId",
                                    value = arguments.organisationId,
                                    cfsqltype = "cf_sql_bigint"
                                }
                            ]
                        );

                        eventOutcome = (
                            nextFailedCount GTE variables.maxFailedAttempts
                        ) ? "BLOCKED" : "FAILED";

                        eventDetails = (
                            nextFailedCount GTE variables.maxFailedAttempts
                        )
                            ? "Failed login threshold reached; account locked."
                            : "Invalid credentials.";

                        recordAuthenticationEvent(
                            organisationId = arguments.organisationId,
                            userId = userId,
                            usernameAttempted = cleanIdentifier,
                            eventOutcome = eventOutcome,
                            eventDetails = eventDetails,
                            ipAddress = cleanIpAddress,
                            userAgent = cleanUserAgent
                        );

                    }
                }
            }
        }

        return result;
    }


    /**
     * Record an authentication event.
     * userId = 0 represents an unknown account.
     */
    private void function recordAuthenticationEvent(
        required numeric organisationId,
        numeric userId = 0,
        required string usernameAttempted,
        required string eventOutcome,
        required string eventDetails,
        string ipAddress = "",
        string userAgent = ""
    ) output="false" {

        variables.database.execute(
            "
                INSERT INTO authentication_events (
                    organisation_id,
                    user_id,
                    username_attempted,
                    event_type,
                    outcome,
                    ip_address,
                    occurred_at,
                    details
                ) VALUES (
                    :organisationId,
                    :userId,
                    :usernameAttempted,
                    'LOGIN',
                    :eventOutcome,
                    :ipAddress,
                    CURRENT_TIMESTAMP(3),
                    :details
                )
            ",
            [
                {
                    name = "organisationId",
                    value = arguments.organisationId,
                    cfsqltype = "cf_sql_bigint"
                },
                {
                    name = "userId",
                    value = arguments.userId,
                    cfsqltype = "cf_sql_bigint",
                    null = (arguments.userId LTE 0)
                },
                {
                    name = "usernameAttempted",
                    value = left(arguments.usernameAttempted, 80),
                    cfsqltype = "cf_sql_varchar"
                },
                {
                    name = "eventOutcome",
                    value = arguments.eventOutcome,
                    cfsqltype = "cf_sql_varchar"
                },
                {
                    name = "ipAddress",
                    value = arguments.ipAddress,
                    cfsqltype = "cf_sql_varchar",
                    null = !len(arguments.ipAddress)
                },
                {
                    name = "details",
                    value = left(arguments.eventDetails, 500),
                    cfsqltype = "cf_sql_varchar"
                }
            ]
        );

    }


    /**
     * Expose current authentication policy.
     */
    public struct function getPolicy() output="false" {

        return {
            algorithm = "PBKDF2-HMAC-SHA256",
            iterations = 310000,
            maxFailedAttempts = variables.maxFailedAttempts,
            lockoutMinutes = variables.lockoutMinutes
        };

    }

}
