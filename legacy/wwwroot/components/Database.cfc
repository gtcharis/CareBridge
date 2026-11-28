
component output="false" {

    variables.datasource = "";

    /**
     * Initialise the database component.
     */
    public any function init(string datasource = "") output="false" {

        if (len(trim(arguments.datasource))) {
            variables.datasource = arguments.datasource;
        } else {
            variables.datasource = "CareBridgeDSN";
        }

        return this;
    }


    /**
     * Execute parameterised SQL.
     *
     * Supports:
     * 1. Named parameters supplied as an array of structures.
     * 2. Named parameters supplied directly as a structure.
     *
     * Example array:
     * [
     *   {
     *     name = "userId",
     *     value = 1,
     *     cfsqltype = "cf_sql_bigint"
     *   }
     * ]
     *
     * SQL placeholder: :userId
     */
    public any function execute(
        required string sql,
        any params = []
    ) output="false" {

        var namedParams = {};
        var parameter = {};
        var parameterSpec = {};
        var parameterName = "";
        var parameterKey = "";
        var key = "";

        if (!len(trim(arguments.sql))) {
            throw(
                type = "CareBridge.Database.EmptySQL",
                message = "The SQL statement cannot be empty."
            );
        }

        // Convert the existing array-of-structures format
        // into the named structure expected by queryExecute().
        if (isArray(arguments.params)) {

            for (parameter in arguments.params) {

                if (
                    !isStruct(parameter) ||
                    !structKeyExists(parameter, "name") ||
                    !structKeyExists(parameter, "value")
                ) {
                    throw(
                        type = "CareBridge.Database.InvalidParameter",
                        message = "Each SQL parameter must contain a name and value."
                    );
                }

                parameterName = trim(parameter.name);
                parameterKey = lCase(parameterName);

                if (!len(parameterName)) {
                    throw(
                        type = "CareBridge.Database.InvalidParameter",
                        message = "SQL parameter names cannot be empty."
                    );
                }

                if (structKeyExists(namedParams, parameterKey)) {
                    throw(
                        type = "CareBridge.Database.DuplicateParameter",
                        message = "Duplicate SQL parameter name: #parameterName#"
                    );
                }

                parameterSpec = {};

                // Copy the query parameter attributes, excluding
                // the array-specific "name" property.
                for (key in parameter) {
                    if (compareNoCase(key, "name") NEQ 0) {
                        parameterSpec[key] = parameter[key];
                    }
                }

                namedParams[parameterKey] = parameterSpec;
            }

        } else if (isStruct(arguments.params)) {

            // Already in queryExecute named-parameter format.
            namedParams = arguments.params;

        } else {

            throw(
                type = "CareBridge.Database.InvalidParameters",
                message = "SQL parameters must be an array or structure."
            );

        }

        try {

            return queryExecute(
                arguments.sql,
                namedParams,
                {
                    datasource = variables.datasource
                }
            );

        } catch (any exception) {

            writeLog(
                file = "carebridge",
                type = "error",
                text = "Database query failed. Datasource: #variables.datasource# | Error: #exception.message# | Detail: #exception.detail#"
            );

            rethrow;

        }
    }


    /**
     * Return the configured datasource name.
     */
    public string function getDatasource() output="false" {

        return variables.datasource;

    }

}
