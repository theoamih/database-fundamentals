# Design Rationale — The Hub Coworking

Individual decisions and their evidence are in `MODEL.md` (sections 2.1–2.20). This document explains the overall design.

## 1. Relational Database and Normalization

The business's records are closely connected: members belong to companies, hold plans, make bookings and receive invoices. That data needs referential integrity, consistent values and reliable transactions, which is what a relational database such as PostgreSQL provides.

The original CSV records contain repeated member details, company information, membership plans and resource names. Maintaining these records in their original structure introduces redundancy and creates opportunities for insertion, update and deletion anomalies.

I normalized the core relational schema to Third Normal Form (3NF) by separating entities according to their responsibilities.

For example, member information is stored independently of bookings, while commercial terms are stored independently of membership plans. This ensures that changing a member's name, email or notes does not require updating multiple booking records, and changing a membership price does not overwrite historical pricing information.

Foreign keys maintain relationships between entities without unnecessarily duplicating their descriptive attributes.

No table repeats a fact stored in another table: a member stores `company_id`, not the company name, and an invoice stores `terms_id`, not the plan name or fee.

Two things look like duplication but are not. `invoice.amount_ghs` records what was actually charged, which does not have to match the plan's current price. The booking audit snapshots record past events, not the current state of a booking.

## 2. Data Integrity and Business Rules

I chose to enforce critical business rules at the database level rather than relying exclusively on application validation.

The combination of `resource_id` and `hour_starting` is unique within Booking, making it impossible for two reservations to occupy the same resource during the same hour.

An exclusion constraint prevents overlapping membership periods for the same member. Other constraints enforce valid monetary amounts, whole-hour reservations, valid membership periods and consistent invoice references.

These rules remain effective regardless of whether records are modified through the Java application or directly through SQL during normal database operations.

## 3. Preserving Historical Information

The business requires historical membership information and the ability to investigate invoice and booking disputes.

I separated MembershipPlan from PlanTerms so that changes to prices and included hours can be represented as new versions rather than modifications to existing records. Each new version records who added it and when; the database fills both from the transaction's actor and its own clock.

Membership assignments also contain effective starting and ending dates, allowing the system to determine which plan a member held at a particular point in time.

Invoices preserve the actual amount charged and reference historical commercial terms where these can be established reliably. Uncertain historical information is explicitly identified rather than invented.

Booking changes are automatically recorded through database triggers, preserving previous values, resulting values, the supplied actor and the recording timestamp. Historical audit records remain available even after the original booking is deleted.

Database triggers make existing price versions and booking audit records append-only during normal database operations: UPDATE, DELETE and TRUNCATE are refused. Membership and invoice history are not protected in this way. Privileged users can bypass these protections or directly insert audit records. Access control and independently authenticated staff identities are outside the scope of this implementation.

## 4. Supporting Virtual-Office Memberships

The Hub intends to introduce virtual-office memberships that do not require physical workspace reservations.

I designed membership assignments independently of bookings and resources. MembershipPlan includes a membership type that distinguishes physical memberships from virtual memberships.

Consequently, introducing a virtual-office membership requires adding a new membership plan and its commercial terms rather than restructuring existing tables. Adding the package means inserting one `membership_plan` row of type `VIRTUAL` and one `plan_terms` row, with zero included room hours if that is agreed; no table is altered. Members then join it through the same membership periods and are invoiced through the same invoice table, and the existing queries work unchanged. Q3 does not report a zero allowance as under-use, because it only lists members who booked fewer hours than their plan includes.

This accommodates the anticipated business change without introducing speculative features such as mail-handling workflows that are not currently required.

## 5. Relational Versus Document Storage

I considered using a document database to accommodate the free-form notes associated with members and companies.

However, the supplied notes are ordinary text, and the business does not currently require complex queries over varying document structures. Introducing another database would increase infrastructure and synchronization complexity without providing a meaningful benefit.

I therefore retained these notes as optional text attributes within PostgreSQL, stored with the member or company they describe, since that is how they are read.

The cost is that the database cannot enforce anything written in a note. Linda's note, "Invoice to the company, attention accounts", is really a billing rule. If billing ever depends on it, it should become a structured column rather than stay as text.

JSONB is used for booking audit snapshots because these represent historical record states rather than independently managed business entities. This preserves the flexibility of document-style storage while retaining the integrity and transactional benefits of a relational database.

## 6. Java Data-Access Design

The Java implementation separates entity representation, database connectivity, transaction management and persistence operations.

MemberRepository and BookingRepository encapsulate their respective SQL operations, while Java records represent the retrieved entities.

All dynamic query values are supplied through parameterized prepared statements. Try-with-resources ensures that connections, statements and result sets are properly closed.

The Transaction class coordinates operations across repositories using a shared connection and ensures that uncommitted operations are rolled back when the transaction closes.

This provides a small, maintainable data-access layer without introducing unnecessary frameworks or dependencies.

## 7. Additional Business Improvement — Room Availability Search

Beyond the original requirements, I implemented a room availability search that allows staff to identify available rooms at a specified booking hour.

Booking 45 in the original data conflicts with Booking 44 for Room A on 20 February 2025 at 11:00. For that hour, the availability search returns Room B, allowing staff to offer an alternative instead of attempting a conflicting reservation.

Rather than manually inspecting existing reservations or repeatedly attempting unsuccessful bookings, staff can retrieve available alternatives through a parameterized query.

The implementation uses the existing Resource and Booking entities without requiring additional tables.

The availability search improves the booking experience, while the database uniqueness constraint remains responsible for preventing conflicting reservations, including concurrent booking attempts.

## Conclusion

The design prioritizes data integrity, historical accuracy, maintainability and adaptability to the business's anticipated needs.

Where the source data or business requirements are incomplete, assumptions are documented rather than silently introduced. The implementation deliberately avoids unnecessary infrastructure and functionality beyond the project's scope.
