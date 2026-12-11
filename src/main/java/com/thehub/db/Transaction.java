package com.thehub.db;

import com.thehub.repository.BookingRepository;
import com.thehub.repository.MemberRepository;

import java.sql.Connection;
import java.sql.PreparedStatement;
import java.sql.SQLException;

// One database transaction, carried out on behalf of one staff member (2.16).
// Closing it without commit() rolls everything back.

public final class Transaction implements AutoCloseable {

    private final Connection connection;
    private final MemberRepository members;
    private final BookingRepository bookings;
    private boolean committed;

    private Transaction(Connection connection) {
        this.connection = connection;
        this.members = new MemberRepository(connection);
        this.bookings = new BookingRepository(connection);
    }

    public static Transaction begin(String actor) throws SQLException {

        Connection connection = Database.getConnection();

        try {
            connection.setAutoCommit(false);
            setActor(connection, actor);
            return new Transaction(connection);

        } catch (SQLException | RuntimeException e) {
            connection.close();
            throw e;
        }
    }

    public MemberRepository members() {
        return members;
    }

    public BookingRepository bookings() {
        return bookings;
    }

    public void commit() throws SQLException {
        connection.commit();
        committed = true;
    }

    @Override
    public void close() throws SQLException {
        try {
            if (!committed) {
                connection.rollback();
            }
        } finally {
            connection.close();
        }
    }

    private static void setActor(Connection connection, String actor)
            throws SQLException {

        String sql = """
                SELECT SET_CONFIG('thehub.actor', ?, TRUE)
                """;

        try (PreparedStatement statement = connection.prepareStatement(sql)) {

            statement.setString(1, actor);
            statement.execute();
        }
    }
}
