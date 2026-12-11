package com.thehub.db;

import java.io.IOException;
import java.io.InputStream;
import java.nio.charset.StandardCharsets;
import java.sql.Connection;
import java.sql.ResultSet;
import java.sql.SQLException;
import java.sql.Statement;

public final class DatabaseInitializer {

    private DatabaseInitializer() {
    }

    // Builds the schema, triggers and seed data in an empty database.
    public static void main(String[] args) throws SQLException, IOException {

        try (Connection connection = Database.getConnection()) {

            ensureEmptyDatabase(connection);

            // Everything runs in one transaction, so a failure leaves the database empty.
            // 03_seed.sql keeps its own BEGIN and COMMIT so it also runs in psql. It runs last:
            // its BEGIN only raises a warning here, and its COMMIT commits the whole initialization.
            connection.setAutoCommit(false);

            try {
                executeScript(connection, "/sql/01_schema.sql");
                executeScript(connection, "/sql/02_functions.sql");
                executeScript(connection, "/sql/03_seed.sql");

                connection.commit();

            } catch (SQLException | IOException | RuntimeException e) {
                try {
                    connection.rollback();
                } catch (SQLException rollbackFailure) {
                    e.addSuppressed(rollbackFailure);
                }
                throw e;
            }

            System.out.println("Database initialized successfully.");
        }
    }

    // Runs one SQL file from the classpath.
    private static void executeScript(Connection connection, String path) throws IOException, SQLException {

        String sql = readScript(path);

        try (Statement statement = connection.createStatement()) {
            statement.execute(sql);
        } catch (SQLException e) {
            throw new SQLException("Failed in " + path + ": " + e.getMessage(), e.getSQLState(), e);
        }

        System.out.println("Executed: " + path);
    }

    // Reads a SQL file bundled under src/main/resources.
    private static String readScript(String path) throws IOException {

        try (InputStream input = DatabaseInitializer.class.getResourceAsStream(path)) {

            if (input == null) {
                throw new IOException("SQL resource not found: " + path);
            }

            return new String(input.readAllBytes(), StandardCharsets.UTF_8);
        }
    }

    // Stops if the database already has tables, so seed data is never loaded twice.
    private static void ensureEmptyDatabase(Connection connection) throws SQLException {

        String sql = """
            SELECT EXISTS (
                SELECT 1
                FROM information_schema.tables
                WHERE table_schema = 'public'
                    AND table_type = 'BASE TABLE'
            )
            """;

        try (
                Statement statement = connection.createStatement();
                ResultSet result = statement.executeQuery(sql)
        ) {

            if (result.next() && result.getBoolean(1)) {
                throw new IllegalStateException(
                        "Database already contains tables. Initialization aborted."
                );
            }
        }
    }
}
