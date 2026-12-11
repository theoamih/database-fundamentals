package com.thehub.db;

import java.io.IOException;
import java.nio.file.Files;
import java.nio.file.Path;
import java.sql.Connection;
import java.sql.DriverManager;
import java.sql.SQLException;
import java.util.HashMap;
import java.util.Map;

final class Database {

    private static final Map<String, String> DOT_ENV = loadDotEnv();

    private Database() {
    }

    // Opens a new connection with the settings from the environment or .env.
    static Connection getConnection() throws SQLException {
        return DriverManager.getConnection(
                setting("HUB_DB_URL"),
                setting("HUB_DB_USER"),
                setting("HUB_DB_PASSWORD")
        );
    }

    // Reads a setting from the environment first, then .env. Fails if it is missing.
    private static String setting(String key) {
        String value = System.getenv(key);

        if (value == null || value.isBlank()) {
            value = DOT_ENV.get(key);
        }

        if (value == null || value.isBlank()) {
            throw new IllegalStateException(
                    "Missing database configuration: " + key
            );
        }

        return value;
    }

    // Loads KEY=value lines from .env, if there is one. Values are taken as written,
    // so a password containing \ is not treated as an escape.
    private static Map<String, String> loadDotEnv() {
        Map<String, String> values = new HashMap<>();
        Path file = Path.of(".env");

        if (Files.notExists(file)) {
            return values;
        }

        try {
            for (String line : Files.readAllLines(file)) {
                line = line.strip();

                if (line.isEmpty() || line.startsWith("#")) {
                    continue;
                }

                int equals = line.indexOf('=');

                if (equals > 0) {
                    values.put(line.substring(0, equals).strip(), line.substring(equals + 1).strip());
                }
            }
        } catch (IOException e) {
            throw new IllegalStateException(
                    "Could not read " + file.toAbsolutePath(), e
            );
        }

        return Map.copyOf(values);
    }
}
