package com.thehub.db;

import java.io.IOException;
import java.io.Reader;
import java.nio.file.Files;
import java.nio.file.Path;
import java.sql.Connection;
import java.sql.DriverManager;
import java.sql.SQLException;
import java.util.Properties;

final class Database {

    private static final Properties DOT_ENV = loadDotEnv();

    private static final String URL = setting("HUB_DB_URL");
    private static final String USER = setting("HUB_DB_USER");
    private static final String PASSWORD = setting("HUB_DB_PASSWORD");

    private Database() {
    }

    static Connection getConnection() throws SQLException {
        return DriverManager.getConnection(URL, USER, PASSWORD);
    }

    static Connection getAdminConnection() throws SQLException {
        return DriverManager.getConnection(
                URL,
                setting("HUB_ADMIN_USER"),
                setting("HUB_ADMIN_PASSWORD")
        );
    }

    static String appPassword() {
        return PASSWORD;
    }

    private static String setting(String key) {
        String value = System.getenv(key);

        if (value == null || value.isBlank()) {
            value = DOT_ENV.getProperty(key);
        }

        if (value == null || value.isBlank()) {
            throw new IllegalStateException(
                    "Missing database configuration: " + key
            );
        }

        return value;
    }

    private static Properties loadDotEnv() {
        Properties properties = new Properties();
        Path file = Path.of(".env");

        if (Files.notExists(file)) {
            return properties;
        }

        try (Reader reader = Files.newBufferedReader(file)) {
            properties.load(reader);
        } catch (IOException e) {
            throw new IllegalStateException(
                    "Could not read " + file.toAbsolutePath(), e
            );
        }

        return properties;
    }
}
