package com.thehub.model;

import java.time.LocalDateTime;

public record Booking(
        long bookingId,
        long memberId,
        long resourceId,
        LocalDateTime hourStarting
) {
}