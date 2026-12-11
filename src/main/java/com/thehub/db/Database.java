package com.thehub.db;

import java.io.IOException;
import java.io.Reader;
import java.nio.file.Files;
import java.nio.file.Path;
import java.sql.Connection;
import java.sql.DriverManager;
import java.sql.SQLException;
import java.util.Properties;

/**
 * Opens connections to the lab database.
 *
 * Each setting is looked up in this order:
 *   1. an environment variable (HUB_DB_URL, HUB_DB_USER, HUB_DB_PASSWORD)
 *   2. the same key in a .env file in the folder the program is run from
 *   3. a default that matches the README's Docker command
 */
public final class Database {

    private static final Properties DOT_ENV = loadDotEnv(Path.of(".env"));

    private static final String URL =
            setting("HUB_DB_URL", "jdbc:postgresql://localhost:5432/postgres");
    private static final String USER = setting("HUB_DB_USER", "postgres");
    private static final String PASSWORD = setting("HUB_DB_PASSWORD", "lab");

    private Database() {
    }

    public static Connection getConnection() throws SQLException {
        return DriverManager.getConnection(URL, USER, PASSWORD);
    }

    public static String url() {
        return URL;
    }

    private static String setting(String key, String fallback) {
        String value = System.getenv(key);
        if (value == null || value.isBlank()) {
            value = DOT_ENV.getProperty(key);
        }
        return (value == null || value.isBlank()) ? fallback : value.trim();
    }

    private static Properties loadDotEnv(Path file) {
        Properties props = new Properties();
        if (Files.isRegularFile(file)) {
            try (Reader reader = Files.newBufferedReader(file)) {
                props.load(reader);
            } catch (IOException e) {
                throw new IllegalStateException("Could not read " + file.toAbsolutePath(), e);
            }
        }
        return props;
    }
}