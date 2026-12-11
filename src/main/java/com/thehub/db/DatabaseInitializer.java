package com.thehub.db;

import java.io.IOException;
import java.io.InputStream;
import java.nio.charset.StandardCharsets;
import java.sql.Connection;
import java.sql.PreparedStatement;
import java.sql.ResultSet;
import java.sql.SQLException;
import java.sql.Statement;

public final class DatabaseInitializer {

    private DatabaseInitializer() {
    }

    public static void main(String[] args) throws SQLException, IOException {

        try (Connection connection = Database.getAdminConnection()) {

            ensureEmptyDatabase(connection);

            executeScript(connection, "/sql/01_schema.sql");
            executeScript(connection, "/sql/02_functions.sql");
            executeScript(connection, "/sql/03_seed.sql");
            executeScript(connection, "/sql/05_roles.sql");

            setAppPassword(connection);

            System.out.println("Database initialized successfully.");
        }
    }

    private static void executeScript( Connection connection, String path ) throws IOException, SQLException {

        String sql = readScript(path);

        try (Statement statement = connection.createStatement()) {
            statement.execute(sql);
        }

        System.out.println("Executed: " + path);
    }

    private static String readScript(String path) throws IOException {

        try (InputStream input =  DatabaseInitializer.class.getResourceAsStream(path)) {

            if (input == null) {
                throw new IOException("SQL resource not found: " + path);
            }

            return new String( input.readAllBytes(), StandardCharsets.UTF_8);
        }
    }

    // ALTER ROLE does not accept a bind parameter, so the database quotes
    // the password with FORMAT(%L) and the result is run as a statement.
    private static void setAppPassword(Connection connection) throws SQLException {

        String alterRole;

        try (
                PreparedStatement statement = connection.prepareStatement(  "SELECT FORMAT('ALTER ROLE hub_app PASSWORD %L', ?)")
            ) {

            statement.setString(1, Database.appPassword());

            try (ResultSet result = statement.executeQuery()) {
                result.next();
                alterRole = result.getString(1);
            }
        }

        try (Statement statement = connection.createStatement()) {
            statement.execute(alterRole);
        }

        System.out.println("Set password for hub_app");
    }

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
