package com.thehub.repository;

import com.thehub.model.Member;

import java.sql.Connection;
import java.sql.PreparedStatement;
import java.sql.ResultSet;
import java.sql.SQLException;
import java.sql.Types;
import java.util.Optional;

public final class MemberRepository {

    private final Connection connection;

    public MemberRepository(Connection connection) {
        this.connection = connection;
    }


    // CREATE

    public long create( Long companyId, String name, String email, String notes ) throws SQLException {

        String sql = """
                INSERT INTO member (company_id, name, email, notes)
                VALUES (?, ?, ?, ?)
                RETURNING member_id
                """;

        try (PreparedStatement statement = connection.prepareStatement(sql)) {

            statement.setObject(1, companyId, Types.BIGINT);
            statement.setString(2, name);
            statement.setString(3, email);
            statement.setString(4, notes);

            try (ResultSet result = statement.executeQuery()) {
                result.next();
                return result.getLong("member_id");
            }
        }
    }


    // READ

    public Optional<Member> findById(long memberId) throws SQLException {

        String sql = """
                SELECT member_id, company_id, name, email, notes
                FROM member
                WHERE member_id = ?
                """;

        try (PreparedStatement statement = connection.prepareStatement(sql)) {

            statement.setLong(1, memberId);

            try (ResultSet result = statement.executeQuery()) {

                if (!result.next()) {
                    return Optional.empty();
                }

                Member member = new Member(
                        result.getLong("member_id"),
                        result.getObject("company_id", Long.class),
                        result.getString("name"),
                        result.getString("email"),
                        result.getString("notes")
                );

                return Optional.of(member);
            }
        }
    }


    // UPDATE

    public boolean update(Member member) throws SQLException {

        String sql = """
                UPDATE member
                SET company_id = ?,
                    name = ?,
                    email = ?,
                    notes = ?
                WHERE member_id = ?
                """;

        try (PreparedStatement statement = connection.prepareStatement(sql)) {

            statement.setObject(1, member.companyId(), Types.BIGINT);
            statement.setString(2, member.name());
            statement.setString(3, member.email());
            statement.setString(4, member.notes());
            statement.setLong(5, member.memberId());

            return statement.executeUpdate() == 1;
        }
    }


    // DELETE

    public boolean delete(long memberId) throws SQLException {

        String sql = """
                DELETE FROM member
                WHERE member_id = ?
                """;

        try (PreparedStatement statement = connection.prepareStatement(sql)) {

            statement.setLong(1, memberId);

            return statement.executeUpdate() == 1;
        }
    }
}
