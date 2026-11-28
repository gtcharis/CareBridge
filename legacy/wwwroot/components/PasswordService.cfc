
component output="false" {

    // PBKDF2-HMAC-SHA256 configuration
    variables.algorithm = "PBKDF2WithHmacSHA256";
    variables.iterations = 310000;
    variables.saltLengthBytes = 16;
    variables.keyLengthBits = 256;


    /**
     * Generate a salted password hash.
     *
     * Stored format:
     * pbkdf2_sha256$iterations$salt$derivedKey
     */
    public string function hashPassword(required string password) output="false" {

        if (len(arguments.password) LT 12) {
            throw(
                type = "CareBridge.Security.WeakPassword",
                message = "Password must contain at least 12 characters."
            );
        }

        var secureRandom = createObject(
            "java",
            "java.security.SecureRandom"
        ).init();

        var salt = secureRandom.generateSeed(variables.saltLengthBytes);

        var derivedKey = deriveKey(
            arguments.password,
            salt,
            variables.iterations
        );

        return "pbkdf2_sha256$#variables.iterations#$#binaryEncode(salt, 'base64')#$#binaryEncode(derivedKey, 'base64')#";
    }


    /**
     * Verify a password against a stored hash.
     * Returns false for malformed or unsupported hashes.
     */
    public boolean function verifyPassword(
        required string password,
        required string storedHash
    ) output="false" {

        var parts = [];
        var iterations = 0;
        var salt = "";
        var expectedKey = "";
        var actualKey = "";

        try {

            parts = listToArray(arguments.storedHash, "$", true);

            if (arrayLen(parts) NEQ 4) {
                return false;
            }

            if (parts[1] NEQ "pbkdf2_sha256") {
                return false;
            }

            iterations = val(parts[2]);

            // Reject unreasonable iteration counts.
            if (iterations LT 100000 OR iterations GT 1000000) {
                return false;
            }

            salt = binaryDecode(parts[3], "base64");
            expectedKey = binaryDecode(parts[4], "base64");

            if (len(salt) NEQ variables.saltLengthBytes) {
                return false;
            }

            if (len(expectedKey) NEQ variables.keyLengthBits / 8) {
                return false;
            }

            actualKey = deriveKey(
                arguments.password,
                salt,
                iterations
            );

            // Constant-time comparison.
            return createObject(
                "java",
                "java.security.MessageDigest"
            ).isEqual(expectedKey, actualKey);

        } catch (any exception) {

            // Malformed hashes and verification errors fail closed.
            return false;

        }
    }


    /**
     * Derive a password key using PBKDF2-HMAC-SHA256.
     */
    private any function deriveKey(
        required string password,
        required any salt,
        required numeric iterations
    ) output="false" {

        var javaPassword = "";
        var keySpec = "";
        var keyFactory = "";
        var secretKey = "";

        try {

            javaPassword = createObject(
                "java",
                "java.lang.String"
            ).init(arguments.password).toCharArray();

            keySpec = createObject(
                "java",
                "javax.crypto.spec.PBEKeySpec"
            ).init(
                javaPassword,
                arguments.salt,
                javaCast("int", arguments.iterations),
                javaCast("int", variables.keyLengthBits)
            );

            keyFactory = createObject(
                "java",
                "javax.crypto.SecretKeyFactory"
            ).getInstance(variables.algorithm);

            secretKey = keyFactory.generateSecret(keySpec);

            return secretKey.getEncoded();

        } finally {

            // Clear the password copy held internally by PBEKeySpec.
            if (isObject(keySpec)) {
                keySpec.clearPassword();
            }

        }
    }


    /**
     * Indicate whether a stored hash uses the current
     * hashing configuration.
     */
    public boolean function needsRehash(required string storedHash) output="false" {

        var parts = [];

        try {

            parts = listToArray(arguments.storedHash, "$", true);

            if (arrayLen(parts) NEQ 4) {
                return true;
            }

            return (
                parts[1] NEQ "pbkdf2_sha256"
                OR val(parts[2]) NEQ variables.iterations
            );

        } catch (any exception) {

            return true;

        }
    }

}
