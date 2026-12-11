package com.thehub;

import com.thehub.db.Transaction;
import com.thehub.model.Booking;
import com.thehub.model.Member;
import com.thehub.repository.BookingConflictException;
import com.thehub.repository.BookingRepository;
import com.thehub.repository.MemberRepository;

import java.time.LocalDateTime;

public final class Demo {

    private static final String ACTOR = "JDBC Demo";

    // Room A is already taken at this hour by booking 44 (2.6).
    private static final LocalDateTime CONTESTED_HOUR = LocalDateTime.of(2025, 2, 20, 11, 0);

    private static final String NOT_SEEDED = "Seed data not found. Run DatabaseInitializer first.";

    public static void main(String[] args) throws Exception {

        showRoomAvailability();
        runCrud();
        showDoubleBookingRefused();
    }


    // Shows which rooms are free at the contested hour.
    private static void showRoomAvailability() throws Exception {

        System.out.println("\n=== ROOM AVAILABILITY ===");

        try (Transaction transaction = Transaction.begin(ACTOR)) {

            System.out.println("Requested hour: " + CONTESTED_HOUR);
            System.out.println(
                    "Available rooms: "
                            + transaction.bookings().findAvailableRooms(CONTESTED_HOUR)
            );
        }
    }


    // Creates, reads, updates and deletes a member and a booking, then commits.
    private static void runCrud() throws Exception {

        try (Transaction transaction = Transaction.begin(ACTOR)) {

            MemberRepository members = transaction.members();
            BookingRepository bookings = transaction.bookings();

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

            System.out.println("\n=== BOOKING CRUD ===");

            long resourceId = bookings.findResourceId("Room A")
                    .orElseThrow(() -> new IllegalStateException(NOT_SEEDED));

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

            System.out.println("\n=== MEMBER DELETION ===");

            System.out.println("Member deleted: " + members.delete(memberId));
            System.out.println("Member still exists: " + members.findById(memberId).isPresent());

            transaction.commit();

            System.out.println("\nCRUD demonstration completed successfully.");
        }
    }


    // Replays booking 45 from the export: Zainab Musah, Room A, 2025-02-20 11:00.

    private static void showDoubleBookingRefused() throws Exception {

        System.out.println("\n=== DOUBLE BOOKING ===");

        try (Transaction transaction = Transaction.begin(ACTOR)) {

            long zainab = transaction.members()
                    .findByEmail("zainab@sahelfoods.com")
                    .orElseThrow(() -> new IllegalStateException(NOT_SEEDED))
                    .memberId();

            long roomA = transaction.bookings().findResourceId("Room A")
                    .orElseThrow(() -> new IllegalStateException(NOT_SEEDED));

            System.out.println("Booking Room A at " + CONTESTED_HOUR + " for Zainab Musah");

            transaction.bookings().create(zainab, roomA, CONTESTED_HOUR);

            throw new IllegalStateException("Room A was booked twice for the same hour");

        } catch (BookingConflictException e) {
            System.out.println("Refused by the database:");
            System.out.println(e.getMessage());
            System.out.println(e.getCause().getMessage());
        }
    }
}
