package com.thehub.db;

import java.io.IOException;
import java.io.InputStream;
import java.nio.charset.StandardCharsets;
import java.sql.Connection;
import java.sql.SQLException;
import java.sql.Statement;

public final class DatabaseInitializer {

    private DatabaseInitializer() {
    }

    public static void main(String[] args) throws SQLException, IOException {

        try (Connection connection = Database.getConnection()) {

            executeScript(connection, "/sql/01_schema.sql");
            executeScript(connection, "/sql/02_functions.sql");
            executeScript(connection, "/sql/03_seed.sql");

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
}