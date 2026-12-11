# The Hub Coworking

Database Fundamentals — Applied Lab

## 1. Project Background

The Hub Coworking is a business that provides workspace reservations and membership services. Its existing business records were supplied as CSV files containing member information, bookings, membership plans, plan changes and invoices.

The task was to examine these records, identify inconsistencies and ambiguities, and design a reliable relational database that addresses the business's reporting, historical tracking and data integrity requirements.

The supplied records presented several challenges:

- Repeated member and company information across booking records.
- Inconsistent email capitalization.
- Incomplete member information.
- Conflicting reservations for the same room and hour.
- Incomplete historical membership and pricing information.
- Difficulty reconstructing historical invoices and booking changes.

The implementation addresses these challenges while accommodating the business's planned introduction of virtual-office memberships.

## 2. Understanding the Solution

Before implementing the physical database, I examined the supplied records, documented ambiguities and established the conceptual and logical data models.

The decisions made throughout this process, including their justification and limitations, are documented in the following files:

| Document | Purpose |
|---|---|
| [MODEL.md](MODEL.md) | Business requirements, identified ambiguities, assumptions and modelling decisions |
| [DESIGN_RATIONALE.md](DESIGN_RATIONALE.md) | Justification of the database design and Java data-access architecture |
| [Conceptual ERD](conceptual-erd.svg) | Business entities and their relationships |
| [Logical ERD](logical-erd.svg) | Entity attributes, keys, relationships and cardinalities |
| [BUSINESS_QUESTIONS.md](BUSINESS_QUESTIONS.md) | Original business reporting questions and requirements |
| [Rejected Bookings](import/rejected_bookings.csv) | Conflicting records excluded from the cleaned dataset |

The conceptual and logical models were documented and committed before physical schema implementation.

Readers interested in understanding why particular decisions were made should begin with `MODEL.md` and `DESIGN_RATIONALE.md`.

The implementation is scoped to the lab's tasks. Some things that may look like omissions, such as no access control and optional member names, are deliberate decisions. The reasoning behind these trade-offs is documented in [section 12, Deliberate Design Choices](#12-deliberate-design-choices).

## 3. Implemented Solution

The implementation consists of a PostgreSQL database and a Java JDBC data-access layer.

| Requirement | Implementation |
|---|---|
| Relational data modelling | Normalized relational schema |
| Double-booking prevention | Database uniqueness constraint |
| Historical membership tracking | Effective membership periods |
| Historical pricing | Versioned commercial terms |
| Invoice reconstruction | Historical terms references and source attribution |
| Booking change tracking | Automatic database audit triggers |
| Business reporting | Five SQL reporting queries |
| Java data access | Full CRUD operations for Member and Booking |
| Additional business improvement | Room availability search |
| Database verification | Constraint tests and reporting fixtures |

The original CSV files remain unchanged. Data inconsistencies and uncertain historical information are handled according to the decisions documented in `MODEL.md`.

## 4. Project Structure

```text
.
├── data/
│   ├── bookings.csv
│   ├── invoices.csv
│   ├── plan_changes.csv
│   └── plans.csv
├── import/
│   └── rejected_bookings.csv
├── src/
│   ├── main/
│   │   ├── java/com/thehub/
│   │   │   ├── db/
│   │   │   │   ├── Database.java
│   │   │   │   ├── DatabaseInitializer.java
│   │   │   │   └── Transaction.java
│   │   │   ├── model/
│   │   │   │   ├── Member.java
│   │   │   │   └── Booking.java
│   │   │   ├── repository/
│   │   │   │   ├── MemberRepository.java
│   │   │   │   ├── BookingRepository.java
│   │   │   │   └── BookingConflictException.java
│   │   │   └── Demo.java
│   │   └── resources/sql/
│   │       ├── 01_schema.sql
│   │       ├── 02_functions.sql
│   │       ├── 03_seed.sql
│   │       └── 04_queries.sql
│   └── test/sql/
│       ├── constraint_tests.sql
│       └── q1_unbooked_room.sql
├── .env.example
├── BUSINESS_QUESTIONS.md
├── MODEL.md
├── DESIGN_RATIONALE.md
├── conceptual-erd.svg
├── logical-erd.svg
├── pom.xml
└── README.md
```

## 5. Getting Started

### 5.1 Prerequisites

- Java Development Kit (JDK) 17 or later.
- Apache Maven.
- PostgreSQL 17 or later (developed and tested on 18).

Verify the Java and Maven installations:

```bash
java -version
mvn -version
```

### 5.2 Clone the Repository

```bash
git clone https://github.com/theoamih/database-fundamentals.git

cd database-fundamentals
```

### 5.3 Set Up PostgreSQL

Ensure PostgreSQL is running.

Create an empty database named `thehub` by executing the following SQL statement while connected to an existing database:

```sql
CREATE DATABASE thehub;
```

The database user must have sufficient privileges to create tables, functions, triggers and the `btree_gist` extension.

### 5.4 Configure the Database Connection

Copy `.env.example` to a new file named `.env` in the project root.

On Windows PowerShell:

```powershell
Copy-Item .env.example .env
```

On Linux or macOS:

```bash
cp .env.example .env
```

Configure the connection using your PostgreSQL credentials:

```dotenv
HUB_DB_URL=jdbc:postgresql://localhost:5432/thehub
HUB_DB_USER=postgres
HUB_DB_PASSWORD=change-me
```

Replace `change-me` with your actual PostgreSQL password.

Environment variables take precedence over values in `.env`.

The `.env` file is excluded from version control.

## 6. Initialize the Database

The project includes a Java database initializer that executes the required SQL scripts through JDBC.

Run the following command from the project root:

```bash
mvn compile exec:java "-Dexec.mainClass=com.thehub.db.DatabaseInitializer"
```

The initializer executes three SQL scripts in order:

| Script | Responsibility |
|---|---|
| `01_schema.sql` | Creates tables, relationships and constraints |
| `02_functions.sql` | Creates database functions and triggers |
| `03_seed.sql` | Populates the database with cleaned business records |

Expected output:

```text
Executed: /sql/01_schema.sql
Executed: /sql/02_functions.sql
Executed: /sql/03_seed.sql
Database initialized successfully.
```

The initializer rejects databases that already contain tables in the public schema, preventing accidental repeated initialization.

Manual CSV import is not required because the cleaned and reconstructed records are included in the seed script.

### 6.1 Initial Record Counts

A freshly initialized database contains:

| Table | Records |
|---|---:|
| Company | 5 |
| Member | 8 |
| Resource | 5 |
| MembershipPlan | 3 |
| PlanTerms | 3 |
| Membership | 10 |
| Booking | 45 |
| Invoice | 16 |
| BookingAudit | 45 |

Booking 45 from the original export was provisionally excluded because it conflicts with Booking 44. The rejected record is retained separately in `import/rejected_bookings.csv`.

The justification for this decision is documented in section 2.6 of `MODEL.md`.

## 7. Run the Java Demonstration

Once the database has been initialized, run:

```bash
mvn compile exec:java
```

(`pom.xml` sets `com.thehub.Demo` as the default main class, so no `-Dexec.mainClass` is needed.)

The demonstration:

1. Searches for available rooms at a specified booking hour.
2. Demonstrates Member creation, retrieval and modification.
3. Demonstrates Booking creation, retrieval, modification and deletion.
4. Deletes the demonstration member.
5. Attempts to reproduce the conflicting booking from the original records and demonstrates its rejection by the database.

Expected output includes:

```text
=== ROOM AVAILABILITY ===
Requested hour: 2025-02-20T11:00
Available rooms: [Room B]

=== MEMBER CRUD ===
...

=== BOOKING CRUD ===
...

=== MEMBER DELETION ===
...

CRUD demonstration completed successfully.

=== DOUBLE BOOKING ===
Booking Room A at 2025-02-20T11:00 for Zainab Musah
Refused by the database:
Resource 1 is already booked at 2025-02-20T11:00
ERROR: duplicate key value violates unique constraint "uq_booking_resource_hour"
...
```

The demonstration creates and removes its own member and booking records without modifying the original imported records.

The corresponding booking audit entries remain available after deletion, demonstrating historical preservation.

Generated identifiers may differ between executions.

## 8. Business Reporting Queries

The answers to the supplied business questions are implemented in [04_queries.sql](src/main/resources/sql/04_queries.sql).

| Query | Description |
|---|---|
| Q1 | February room utilization, including rooms without bookings |
| Q2 | January and February invoiced revenue per member |
| Q3 | Members who underutilized their included room hours |
| Q4 | Reconstruction of Zainab Musah's January invoice and the February difference |
| Q5 | Bright Asare's membership plan on 10 January 2025 |

The reporting date is fixed at 28 February 2025 according to the supplied business requirements.

### Expected Results

For the supplied seed data:

| Query | Expected rows |
|---|---:|
| Q1 | 2 |
| Q2 | 8 |
| Q3 | 7 |
| Q4 | 2 |
| Q5 | 1 |
| Room availability | 1 |

## 9. Database Verification

The database can be verified independently of the Java application using the SQL scripts provided in `src/test/sql/`.

### 9.1 Constraint Tests

The [constraint tests](src/test/sql/constraint_tests.sql) verify:

- Rejection of conflicting booking insertions and updates.
- Whole-hour booking enforcement.
- Prevention of overlapping membership periods.
- Lowercase email enforcement.
- Invoice terms consistency.
- Append-only commercial terms.
- Rejection of booking changes without an actor.
- Automatic recording of price-change attribution.
- Auditing of a booking's creation, change and deletion, with the history kept after the booking is deleted.

Open the file in a SQL client such as pgAdmin or DBeaver and run it as one script, or run it from the project root with `psql`, which is installed with PostgreSQL:

```bash
psql -h localhost -U postgres -d thehub -f src/test/sql/constraint_tests.sql
```

Each test prints a `PASS` notice, shown in the client's messages or output panel. A failing test raises an error, and the tests after it do not run.

### 9.2 Unbooked Room Fixture

Both rooms in the supplied dataset have February reservations. The [unbooked room fixture](src/test/sql/q1_unbooked_room.sql) verifies that the utilization query also includes rooms with no booking activity.

Run it the same way, in a SQL client or with:

```bash
psql -h localhost -U postgres -d thehub -f src/test/sql/q1_unbooked_room.sql
```

The expected additional result is:

| Room | Booked hours | Available hours | Utilization |
|---|---:|---:|---:|
| Room C (test fixture) | 0 | 160 | 0.00% |

The test transactions are rolled back to preserve the original business records. Identity sequences may advance even when test records are rolled back.

## 10. Additional Business Improvement

The implementation provides a room availability search that allows staff to identify available rooms before attempting a reservation.

For example, Room A is already booked on 20 February 2025 at 11:00. Searching for availability at that hour returns Room B, allowing staff to offer an alternative.

The feature is implemented in `BookingRepository.findAvailableRooms()` using a parameterized SQL query.

The search does not replace the database uniqueness constraint. If multiple staff members attempt to reserve the same available room simultaneously, the database remains responsible for rejecting conflicting reservations.

Further justification is provided in `DESIGN_RATIONALE.md`.

## 11. Scope and Limitations

The implementation focuses on the requirements of the applied lab rather than providing a complete production coworking management platform.

- Historical information unavailable in the supplied records is marked as estimated, inferred or unknown where appropriate.
- Booking audit attribution records an application-supplied actor rather than an independently authenticated staff identity.
- Database role management and protection against privileged administrative changes are outside the implementation's scope.
- Invoices and membership periods are not protected by triggers; restricting who can change them is part of access control, which is out of scope.
- Existing commercial terms and booking audit records are protected against ordinary modification through database triggers.
- Room availability reflects the database state when the query executes; the uniqueness constraint provides the final guarantee against double booking.

Detailed assumptions, unresolved ambiguities and design trade-offs are documented in `MODEL.md` and `DESIGN_RATIONALE.md`.

## 12. Deliberate Design Choices

Some things in this project may look like omissions. They are decisions, explained here
and in MODEL.md.

- **Actor validation lives in the database.** Every audited change calls `current_actor()`
  (02_functions.sql), which refuses a missing or blank actor. The Java layer only passes the
  value through, so no route can skip the check. Test 8 in `constraint_tests.sql` covers it.
- **`member.name` is optional.** One member (efua@greenghana.org) appears only in the invoices,
  with no name. Keeping her preserves GHS 4,000 of invoices and her place in Q3 without
  inventing a name (MODEL.md 2.3).
- **`.env` values are read literally.** Quotes and backslashes are not interpreted, so a
  password is used exactly as written. Malformed lines and duplicate keys are rejected.
  Three settings do not justify a parsing library.
- **The tests stop at the first failure.** A failing test raises an error that aborts the
  transaction, so it is impossible to miss. Each test prints PASS when it holds.
- **No access control.** The brief asks for audit and history, not restricted accounts. The
  triggers refuse UPDATE, DELETE and TRUNCATE on price versions and audit records for every user.
  The application connects as the database owner, who could still disable the triggers or edit
  invoices and membership periods; a production deployment would connect through a restricted
  role (DESIGN_RATIONALE.md, section 3).
- **The structure is intentionally small.** Two repositories, a `Transaction` class and records.
  Extra layers (a resource repository, a logging framework) were left out because the lab asks
  for a data-access layer over two entities, and each layer would add code without adding behaviour.
