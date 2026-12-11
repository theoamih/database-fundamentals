package com.thehub.model;

public record Member(
        long memberId,
        Long companyId,
        String name,
        String email,
        String notes
) {
}