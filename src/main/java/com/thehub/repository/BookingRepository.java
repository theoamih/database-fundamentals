package com.thehub.repository;

import com.thehub.model.Booking;

import java.sql.Connection;
import java.sql.PreparedStatement;
import java.sql.ResultSet;
import java.sql.SQLException;
import java.time.LocalDateTime;
import java.util.Optional;

public final class BookingRepository {

    private final Connection connection;

    public BookingRepository(Connection connection) {
        this.connection = connection;
    }


    // CREATE

    public long create( long memberId, long resourceId, LocalDateTime hourStarting) throws SQLException {

        String sql = """
                INSERT INTO booking (member_id, resource_id, hour_starting)
                VALUES (?, ?, ?)
                RETURNING booking_id
                """;

        try (PreparedStatement statement = connection.prepareStatement(sql)) {

            statement.setLong(1, memberId);
            statement.setLong(2, resourceId);
            statement.setObject(3, hourStarting);

            try (ResultSet result = statement.executeQuery()) {
                result.next();
                return result.getLong("booking_id");
            }
        }
    }


    // READ

    public Optional<Booking> findById(long bookingId) throws SQLException {

        String sql = """
                SELECT booking_id, member_id, resource_id, hour_starting
                FROM booking
                WHERE booking_id = ?
                """;

        try (PreparedStatement statement = connection.prepareStatement(sql)) {

            statement.setLong(1, bookingId);

            try (ResultSet result = statement.executeQuery()) {

                if (!result.next()) {
                    return Optional.empty();
                }

                Booking booking = new Booking(
                        result.getLong("booking_id"),
                        result.getLong("member_id"),
                        result.getLong("resource_id"),
                        result.getObject("hour_starting", LocalDateTime.class)
                );

                return Optional.of(booking);
            }
        }
    }


    // UPDATE

    public boolean update(Booking booking) throws SQLException {

        String sql = """
                UPDATE booking
                SET member_id = ?,
                    resource_id = ?,
                    hour_starting = ?
                WHERE booking_id = ?
                """;

        try (PreparedStatement statement = connection.prepareStatement(sql)) {

            statement.setLong(1, booking.memberId());
            statement.setLong(2, booking.resourceId());
            statement.setObject(3, booking.hourStarting());
            statement.setLong(4, booking.bookingId());

            return statement.executeUpdate() == 1;
        }
    }


    // DELETE

    public boolean delete(long bookingId) throws SQLException {

        String sql = """
                DELETE FROM booking
                WHERE booking_id = ?
                """;

        try (PreparedStatement statement = connection.prepareStatement(sql)) {

            statement.setLong(1, bookingId);

            return statement.executeUpdate() == 1;
        }
    }
}
