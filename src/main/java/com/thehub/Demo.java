package com.thehub;

import com.thehub.db.Database;

import java.sql.Connection;
import java.sql.PreparedStatement;
import java.sql.ResultSet;
import java.sql.SQLException;

/** Step 1: prove the project can reach PostgreSQL. The DAO demo will grow from here. */
public class Demo {

    public static void main(String[] args) {
        String sql = "SELECT current_database(), version()";
        try (Connection c = Database.getConnection();
             PreparedStatement ps = c.prepareStatement(sql);
             ResultSet rs = ps.executeQuery()) {
            rs.next();
            System.out.println("Connected to " + Database.url());
            System.out.println("Database: " + rs.getString(1));
            System.out.println("Server:   " + rs.getString(2));
        } catch (SQLException e) {
            System.err.println("Could not connect to " + Database.url() + ": " + e.getMessage());
            System.exit(1);
        }
    }
}