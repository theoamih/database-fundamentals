package com.thehub;

import com.thehub.db.Database;
import com.thehub.model.Member;
import com.thehub.model.Booking;
import com.thehub.repository.MemberRepository;
import com.thehub.repository.BookingRepository;

import java.sql.Connection;
import java.sql.PreparedStatement;
import java.sql.ResultSet;
import java.sql.SQLException;
import java.time.LocalDateTime;

public final class Demo {

    public static void main(String[] args) throws SQLException {

        try (Connection connection = Database.getConnection()) {

            connection.setAutoCommit(false);

            try {

                setActor(connection, "JDBC Demo");

                MemberRepository members = new MemberRepository(connection);
                BookingRepository bookings = new BookingRepository(connection);


                // MEMBER CRUD

                System.out.println("\n=== MEMBER CRUD ===");

                long memberId = members.create(
                        null,
                        "Demo Member",
                        "demo@example.com",
                        "Created by JDBC demonstration"
                );

                System.out.println("Created member: " + memberId);

                Member member = members.findById(memberId).orElseThrow();

                System.out.println("Read member: " + member);

                Member updatedMember = new Member(
                        member.memberId(),
                        member.companyId(),
                        "Updated Demo Member",
                        member.email(),
                        "Updated through JDBC"
                );

                System.out.println("Member updated: " + members.update(updatedMember));
                System.out.println("Updated record: " + members.findById(memberId).orElseThrow());


                // BOOKING CRUD

                System.out.println("\n=== BOOKING CRUD ===");

                long resourceId = findResourceId(connection, "Room A");

                long bookingId = bookings.create(
                        memberId,
                        resourceId,
                        LocalDateTime.of(2025, 3, 3, 9, 0)
                );

                System.out.println("Created booking: " + bookingId);

                Booking booking = bookings.findById(bookingId).orElseThrow();

                System.out.println("Read booking: " + booking);

                Booking updatedBooking = new Booking(
                        booking.bookingId(),
                        booking.memberId(),
                        booking.resourceId(),
                        booking.hourStarting().plusHours(1)
                );

                System.out.println("Booking updated: " + bookings.update(updatedBooking));
                System.out.println("Updated booking: " + bookings.findById(bookingId).orElseThrow());

                System.out.println("Booking deleted: " + bookings.delete(bookingId));
                System.out.println("Booking still exists: " + bookings.findById(bookingId).isPresent());


                // DELETE DEMONSTRATION MEMBER

                System.out.println("\n=== MEMBER DELETION ===");

                System.out.println("Member deleted: " + members.delete(memberId));
                System.out.println("Member still exists: " + members.findById(memberId).isPresent());


                connection.commit();

                System.out.println("\nCRUD demonstration completed successfully.");

            } catch (SQLException | RuntimeException e) {

                connection.rollback();
                throw e;
            }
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


    private static long findResourceId(Connection connection, String name)
            throws SQLException {

        String sql = """
                SELECT resource_id
                FROM resource
                WHERE name = ?
                """;

        try (PreparedStatement statement = connection.prepareStatement(sql)) {

            statement.setString(1, name);

            try (ResultSet result = statement.executeQuery()) {

                if (!result.next()) {
                    throw new SQLException("Resource not found: " + name);
                }

                return result.getLong("resource_id");
            }
        }
    }
}
