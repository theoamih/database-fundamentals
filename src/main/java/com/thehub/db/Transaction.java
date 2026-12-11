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

    // Opens a connection, starts a transaction and records who is making the changes.
    public static Transaction begin(String actor) throws SQLException {

        Connection connection = Database.getConnection();

        try {
            connection.setAutoCommit(false);
            setActor(connection, actor);
            return new Transaction(connection);

        } catch (SQLException | RuntimeException e) {
            try {
                connection.close();
            } catch (SQLException closeFailure) {
                e.addSuppressed(closeFailure);
            }
            throw e;
        }
    }

    // Member operations inside this transaction.
    public MemberRepository members() {
        return members;
    }

    // Booking operations inside this transaction.
    public BookingRepository bookings() {
        return bookings;
    }

    // Makes the changes permanent.
    public void commit() throws SQLException {
        connection.commit();
        committed = true;
    }

    // Rolls back anything not committed, then closes the connection.
    @Override
    public void close() throws SQLException {
        try {
            if (!committed) {
                connection.rollback();
            }
        } catch (SQLException rollbackFailure) {
            try {
                connection.close();
            } catch (SQLException closeFailure) {
                rollbackFailure.addSuppressed(closeFailure);
            }
            throw rollbackFailure;
        }

        connection.close();
    }

    // Sets thehub.actor for this transaction only. The audit triggers read it.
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
