package com.thehub.repository;

import com.thehub.model.Booking;
import org.postgresql.util.PSQLException;
import org.postgresql.util.ServerErrorMessage;

import java.sql.Connection;
import java.sql.PreparedStatement;
import java.sql.ResultSet;
import java.sql.SQLException;
import java.time.LocalDateTime;
import java.time.temporal.ChronoUnit;
import java.util.ArrayList;
import java.util.List;
import java.util.Optional;

public final class BookingRepository {

    // Must match the constraint name in 01_schema.sql.
    private static final String SLOT_CONSTRAINT = "uq_booking_resource_hour";

    private final Connection connection;

    public BookingRepository(Connection connection) {
        this.connection = connection;
    }


    // CREATE

    // Adds a booking and returns its ID. Throws BookingConflictException if the slot is taken.
    public long create(long memberId, long resourceId, LocalDateTime hourStarting) throws SQLException {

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
                if (!result.next()) {
                    throw new SQLException("Booking creation returned no identifier");
                }

                return result.getLong("booking_id");
            }

        } catch (SQLException e) {
            if (isSlotTaken(e)) {
                throw new BookingConflictException(slotTakenMessage(resourceId, hourStarting), e);
            }
            throw e;
        }
    }


    // READ

    // Finds a booking by ID.
    public Optional<Booking> findById(long bookingId) throws SQLException {

        String sql = """
                SELECT booking_id, member_id, resource_id, hour_starting
                FROM booking
                WHERE booking_id = ?
                """;

        try (PreparedStatement statement = connection.prepareStatement(sql)) {

            statement.setLong(1, bookingId);

            try (ResultSet result = statement.executeQuery()) {
                return result.next() ? Optional.of(toBooking(result)) : Optional.empty();
            }
        }
    }

    // Finds a room or desk ID by its name, e.g. "Room A".
    public Optional<Long> findResourceId(String name) throws SQLException {

        String sql = """
                SELECT resource_id
                FROM resource
                WHERE name = ?
                """;

        try (PreparedStatement statement = connection.prepareStatement(sql)) {

            statement.setString(1, name);

            try (ResultSet result = statement.executeQuery()) {

                if (!result.next()) {
                    return Optional.empty();
                }

                return Optional.of(result.getLong("resource_id"));
            }
        }
    }

    // Lists the rooms with no booking at the given hour.
    public List<String> findAvailableRooms(LocalDateTime hourStarting)
            throws SQLException {

        // Bookings only start on the hour, so 11:30 would match none and every room would look free.
        if (!hourStarting.equals(hourStarting.truncatedTo(ChronoUnit.HOURS))) {
            throw new IllegalArgumentException(
                    "Booking time must start on a whole hour"
            );
        }

        String sql = """
                SELECT resource.name
                FROM resource
                WHERE resource.resource_type = 'ROOM'
                    AND NOT EXISTS (
                        SELECT 1
                        FROM booking
                        WHERE booking.resource_id = resource.resource_id
                            AND booking.hour_starting = ?
                    )
                ORDER BY resource.name
                """;

        List<String> availableRooms = new ArrayList<>();

        try (PreparedStatement statement = connection.prepareStatement(sql)) {

            statement.setObject(1, hourStarting);

            try (ResultSet result = statement.executeQuery()) {

                while (result.next()) {
                    availableRooms.add(result.getString("name"));
                }
            }
        }

        return availableRooms;
    }


    // UPDATE

    // Changes a booking. Returns false if it does not exist.
    // Throws BookingConflictException if the new slot is taken.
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

        } catch (SQLException e) {
            if (isSlotTaken(e)) {
                throw new BookingConflictException(
                        slotTakenMessage(booking.resourceId(), booking.hourStarting()), e);
            }
            throw e;
        }
    }


    // DELETE

    // Deletes a booking. Returns false if it does not exist. The audit keeps its history.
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

    // Maps the current row to a Booking.
    private static Booking toBooking(ResultSet result) throws SQLException {
        return new Booking(
                result.getLong("booking_id"),
                result.getLong("member_id"),
                result.getLong("resource_id"),
                result.getObject("hour_starting", LocalDateTime.class)
        );
    }

    private static String slotTakenMessage(long resourceId, LocalDateTime hourStarting) {
        return "Resource " + resourceId + " is already booked at " + hourStarting;
    }

    // True only when the error comes from uq_booking_resource_hour, not any other unique key.
    private static boolean isSlotTaken(SQLException e) {

        if (!(e instanceof PSQLException psql)) {
            return false;
        }

        ServerErrorMessage error = psql.getServerErrorMessage();

        return error != null && SLOT_CONSTRAINT.equals(error.getConstraint());
    }
}
