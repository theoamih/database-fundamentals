package com.thehub.repository;

public final class BookingConflictException extends RuntimeException {

    public BookingConflictException(String message, Throwable cause) {
        super(message, cause);
    }
}
