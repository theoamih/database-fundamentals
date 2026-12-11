# The Hub Coworking — Data Model

## 1. Business Requirements

The purpose of this database is to provide a reliable data foundation for managing members, membership plans, workspace bookings and invoices.

The database must support:

- Reporting room utilization, including rooms without bookings.
- Reporting invoiced revenue per member.
- Identifying members who underutilize their membership allowances.
- Reconstructing historical invoices.
- Retrieving a member's membership plan on a specified date.
- Preventing double bookings of rooms and desks at database level.
- Preserving membership and pricing history.
- Auditing changes to bookings and prices.
- Supporting future virtual-office memberships without redesigning the core database.

These requirements are derived from the lab brief and `BUSINESS_QUESTIONS.md`.

## 2. Ambiguity Log

The following decisions address ambiguities in the business brief and supplied data.


### Decision Summary

| Entry | What is unclear | Decision | Why |
|---|---|---|---|
| 2.1 | Should companies be independent entities? Does "Freelance" represent a company? | Model Company separately. A member may belong to one company or none. Members listed as "Freelance" will have no company reference. | Members can share a company, companies have their own notes, and Linda's note in booking 5 shows that companies matter to billing. "Freelance" does not establish a shared organization. |
| 2.2 | Are `linda@owusuco.com` and `LINDA@owusuco.com` the same member? | Provisionally treat them as the same member. Use lowercase unique emails and a generated member ID. | Bookings 5 and 46 contain the same name and plan, with emails differing only in capitalization. The assumption requires business confirmation. |
| 2.3 | How should members with incomplete personal information be handled? | Retain members using their available email and allow unknown names and company affiliations. | Excluding Efua would remove GHS 4,000 from invoiced revenue and omit a potentially underutilizing member. |
| 2.4 | Should previous company affiliations be preserved? | Store only the current company affiliation. | No current business question requires company affiliation history. |
| 2.5 | Should rooms and desks be separate entities? | Use one Resource entity, distinguished by type ROOM or DESK. Allow resources to exist without bookings. | Both follow the same booking rules, and Q1 requires rooms with no bookings to be included in utilization reports. |
| 2.6 | Which of the conflicting bookings 44 and 45 should be retained? | Provisionally retain booking 44 using the smaller ID as a tie-breaker and preserve booking 45 separately as a conflicting record. | Both reserve Room A on 20 February 2025 at 11:00. Neither record establishes booking priority, so the final decision requires business confirmation. |
| 2.7 | How should reservations spanning multiple hours be represented? | Store each booked hour as a separate record, restricted to whole-hour starting times. | Matches the supplied data and simplifies enforcement of the double-booking rule. |
| 2.8 | When did each member's initial membership period begin? | Use 1 January 2025 for unknown initial starting dates and mark them as estimated. Preserve recorded change dates. | January is the earliest month with invoices, but the invoices do not establish exact membership starting dates. |
| 2.9 | Which plan was Efua on, and how should uncertain historical assignments be represented? | Provisionally assign Efua to STUDIO. Distinguish recorded and inferred plans, as well as recorded and estimated starting dates. Leave unsupported assignments unresolved. | Both of Efua's invoices match STUDIO's GHS 2,000 monthly fee, but this does not conclusively establish her plan. |
| 2.10 | How should cancellations, interruptions and simultaneous memberships be handled? | Represent memberships using an inclusive starting date and an optional exclusive ending date. Allow gaps but prevent overlapping membership periods for the same member. | A starting date alone cannot represent cancellations. The business questions also refer to a member's plan in the singular. |
| 2.11 | Should the person responsible for a membership change be recorded? | Preserve `changed_by` from `plan_changes.csv` as `recorded_by`. Leave unknown actors unspecified. | Existing information about membership changes may help investigate historical invoice disputes. |
| 2.12 | How should historical prices and included room hours be preserved? | Separate MembershipPlan from PlanTerms. Create a new version of the monthly fee, included room hours and extra room-hour charge whenever these terms change. Each version has an effective starting date and remains applicable until replaced. | Replacing previous values would make it difficult to explain old invoices or determine how many room hours a member was entitled to at an earlier date. |
| 2.13 | When did the commercial terms in `plans.csv` become effective? | Use 1 January 2025 as the initial effective date and mark it as estimated. | The supplied plan records contain no effective dates. Invoice amounts support the historical prices but do not establish when they became effective. |
| 2.14 | How should price changes be attributed to staff? | Record who introduced each PlanTerms version and when. Prevent modification or deletion of historical versions. Leave unavailable legacy audit information unknown. | The manager needs to know who changed a price and when. The existing PlanTerms entity can retain this information without a separate price audit entity. |
| 2.15 | How should invoices reference historical membership terms when issue dates and charge breakdowns are unavailable? | Preserve actual invoice amounts and optionally reference historical PlanTerms. Use the first day of the billing month as a reconstruction reference, not an actual issue date. Distinguish recorded, inferred and unknown terms. | This supports historical invoice reconstruction without inventing issue dates, itemized charges or confirmed pricing information. |
| 2.16 | How should previous booking information be preserved when bookings are modified or deleted? | Introduce BookingAudit to record booking creation, modification and deletion, including previous and resulting values, the responsible actor and the time of the change. Preserve audit records independently of live bookings. | Updating or deleting a booking must not destroy information needed to investigate disputes. |
| 2.17 | Should free-form member and company notes be stored in a relational or document database? | Store optional text attributes in Member and Company, rather than repeating member notes across bookings. | The supplied notes are plain text, and no current business question requires structured document queries or a separate database. |
| 2.18 | How should virtual-office memberships fit into the existing model? | Distinguish PHYSICAL and VIRTUAL membership types and keep memberships independent of resource bookings. | Virtual-office members do not require physical desks. New membership packages can therefore be introduced without changing the existing database structure. Meeting-room eligibility remains subject to clarification. |
| 2.19 | Which membership terms produced Bright's January invoice? | Preserve the GHS 2,000 invoice amount and leave its applicable terms unknown. | Bright changed from RESIDENT to STUDIO on 15 January 2025. His invoice matches the STUDIO fee, but without an issue date or confirmed mid-month billing policy, the applicable terms cannot be established reliably. |
| 2.20 | Should desk bookings count towards the hours included in a membership plan? Which plan should be used if a member changes plans during the month? | Count only room-booking hours and use the plan terms effective on the reporting date, 28 February 2025. Leave usage comparisons undetermined where the applicable terms are unknown. | `plans.csv` specifies `included_room_hours`, and the business does not define how included hours are allocated when plans change mid-month. |

### 2.1 Company as an independent entity

Under *A Few Things Worth Knowing*, the brief mentions notes about members and their companies. Linda Owusu's note in booking 5 of `data/bookings.csv` also says “Invoice to the company, attention accounts”, showing that companies matter to billing without establishing who owes any particular invoice.

I decided to model Company separately so members can share a company and company information can be stored independently. Kojo Anane and Naa Dedei are listed as `Freelance`, which does not establish a shared organization. I will not import `Freelance` as a company; their company references will be NULL. A member may belong to at most one company, and affiliation is optional.

Company names are not unique. Two unrelated businesses can share a name, and the data has no registration number to tell them apart, so a company is identified by `company_id`. The seed links members to companies by name only because the five supplied names are distinct.

Deleting a company sets its members' `company_id` to NULL. Members, their bookings, memberships and invoices must outlive the company record, and since affiliation is already optional, a member without a company is a valid state. Blocking the delete instead would mean editing every member by hand before a closed company could be removed.

### 2.2 Member identification and email capitalization

Bookings 5 and 46 in `data/bookings.csv` both name Linda Owusu and the RESIDENT plan, but use `linda@owusuco.com` and `LINDA@owusuco.com`. These similarities suggest a shared identity but do not prove it: different people can share a name and plan.

Since the brief does not define email identity, I decided to provisionally merge these records under a case-insensitive email policy. Emails will be stored in lowercase and enforced as unique, with a generated `member_id` as the primary key so email changes do not change identity. This reduces duplicate records and inaccurate reports, but the merge assumption needs business confirmation before real customer data is migrated.

### 2.3 Handling members with incomplete information

Invoices INV-015 and INV-016 in `data/invoices.csv` belong to `efua@greenghana.org`, who has no records in `data/bookings.csv`. Rejecting this member would exclude GHS 4,000 in invoices from Question 2 of `BUSINESS_QUESTIONS.md` and omit a potentially underutilizing member from Question 3.

I will preserve her email and leave unknown personal information as NULL rather than invent it. This means Member.name must be nullable for all members at database level; new registrations can still require a name in the application. Her plan is addressed in section 2.9.

### 2.4 Preserving company affiliation history

The brief requires historical membership, booking and pricing information, but no current business question requires company affiliation history. I decided to store only a member's current company. A separate temporal association can be added later if historical affiliations become necessary.

### 2.5 Modelling rooms and desks

Under *About The Hub Coworking*, members book rooms and desks by the hour. Both use the same resource attributes in `data/bookings.csv` and are subject to the same double-booking rule in `BUSINESS_QUESTIONS.md`.

I decided to use a common Resource entity with a type of ROOM or DESK, avoiding duplicated booking structures and constraints. Resources exist independently of bookings to satisfy Question 1, which includes unbooked rooms. Both supplied rooms (Room A and Room B) have February bookings; I will use a separately labelled synthetic unbooked room in a test fixture, not in the main seed data.

### 2.6 Handling conflicting booking records

Bookings 44 (Nii Armah) and 45 (Zainab Musah) in `data/bookings.csv` both reserve Room A on 20 February 2025 at 11:00, violating the rule in `BUSINESS_QUESTIONS.md`. Their different IDs do not establish booking priority.

I will provisionally retain booking 44, using the smaller ID only as a deterministic tie-breaker, pending the manager's confirmation. Booking 45 will be preserved in `import/rejected_bookings.csv` with its original fields, rejection reason and conflicting booking ID. The source exports remain unchanged. I will also attempt to insert booking 45 after 44 during constraint testing and capture the database error without retaining the conflict.

Comparing the two resolutions using `data/bookings.csv` and `data/plans.csv`:

| Measurement | Keep 44 | Keep 45 |
|---|---:|---:|
| Room A booked hours | 6 | 6 |
| Nii's room hours (10 included) | 3 | 2 |
| Zainab's room hours (4 included) | 1 | 2 |

Room utilization and the set of underutilizing members remain unchanged, although individual totals differ. Booking will have its own primary key and a unique combination of `resource_id` and `hour_starting`, preventing conflicts even under concurrent requests.

### 2.7 Representation of booking duration

The brief and `BUSINESS_QUESTIONS.md` specify hourly bookings, with one export row per booked hour. I will represent longer reservations using consecutive one-hour records. Starting times must be present and aligned to whole hours (no non-zero minutes, seconds or fractions), so the composite uniqueness rule prevents overlapping reservations.

Question 1 defines availability as weekdays, 09:00–17:00. All supplied bookings fall within that window, but the brief does not prohibit after-hours bookings. I will use it only as the reporting window: count weekday room bookings starting from 09:00 through 16:00 for standard-hours utilization.

### 2.8 Establishing the initial membership period

Questions 4 and 5 of `BUSINESS_QUESTIONS.md` require historical membership information. `data/plan_changes.csv` records Bright's RESIDENT-to-STUDIO change on 15 January 2025 and Zainab's RESIDENT-to-FLEX change on 1 February, but not when their previous plans began.

Every member has a January invoice in `data/invoices.csv`, making January the earliest evidenced billing month, not proof of membership on its first day. I will use 1 January 2025 as the historical baseline and mark these starting dates `ESTIMATED` in `start_source`. Dates from the change log will be `RECORDED`, assuming `changed_on` is the effective date. Earlier dates remain unsupported.

For members without recorded changes, initial plans are inferred from their current plans and invoices where available; the change log may be incomplete. The start of a plan period is separate from the date a member joined The Hub.

### 2.9 Establishing membership plans from incomplete historical information

Efua's invoices INV-015 and INV-016 are each GHS 2,000, but neither `data/bookings.csv` nor `data/plan_changes.csv` identifies her plan. All 16 invoice amounts match one of the fees in `data/plans.csv`, and STUDIO is the only GHS 2,000 plan. Other members' invoices generally agree with available plan information, except Bright's January invoice when compared against his plan at the beginning of the month (section 2.19).

I will provisionally assign Efua to STUDIO. The evidence supports the inference but does not prove it. Leaving her plan unresolved would prevent Question 3 from calculating her allowance despite GHS 4,000 in invoices and zero recorded bookings.

Membership will distinguish two independent uncertainties: `start_source` (`RECORDED` or `ESTIMATED`) for the effective date, and `plan_source` (`RECORDED` or `INFERRED`) for the assignment. The import will use these classifications:

| Member | Plan | Effective from | `start_source` | `plan_source` |
|---|---|---|---|---|
| Bright Asare | RESIDENT | 2025-01-01 | ESTIMATED | RECORDED |
| Bright Asare | STUDIO | 2025-01-15 | RECORDED | RECORDED |
| Zainab Musah | RESIDENT | 2025-01-01 | ESTIMATED | RECORDED |
| Zainab Musah | FLEX | 2025-02-01 | RECORDED | RECORDED |
| Nii Armah | RESIDENT | 2025-01-01 | ESTIMATED | INFERRED |
| Linda Owusu | RESIDENT | 2025-01-01 | ESTIMATED | INFERRED |
| Kojo Anane | FLEX | 2025-01-01 | ESTIMATED | INFERRED |
| Naa Dedei | FLEX | 2025-01-01 | ESTIMATED | INFERRED |
| Tunde Bello | RESIDENT | 2025-01-01 | ESTIMATED | INFERRED |
| efua@greenghana.org | STUDIO | 2025-01-01 | ESTIMATED | INFERRED |

Bright's and Zainab's previous plans come from `old_plan` in `data/plan_changes.csv`. The other initial assignments are inferred from current plans and invoices, or invoices alone for Efua.

Question 3 will return the plan source alongside usage and allowances, showing Efua's zero room hours and 30 included hours as inferred. If a plan cannot be established, no Membership row will be created for that period. The query will start from Member and use LEFT JOINs to Membership and PlanTerms, keeping unresolved allowances and utilization visible as undetermined rather than excluding those members.

### 2.10 Handling membership cancellations and interruptions

The plan change export does not describe cancellations or rejoining, but Question 5 must identify a member's plan on any given date. A start-only model would incorrectly return the previous plan after cancellation.

I decided to store `valid_from` and optional `valid_to`, using an inclusive start and exclusive end. For recorded transitions, the previous period ends when the next begins. This supports cancellations, gaps and adjacent periods without a fictitious plan.

Since the business questions refer to a member's plan in the singular, I assume at most one active plan per member. The schema will reject overlapping periods and ending dates that precede or equal the start. Whether members without an active plan may book remains unconfirmed and automatic eligibility enforcement is outside the initial scope.

### 2.11 Preserving the source of membership changes

`data/plan_changes.csv` includes `changed_by`. Although the brief only explicitly requires booking and price audits, this information could help investigate invoice disputes.

I will preserve it in Membership.recorded_by. Reconstructed assignments with no known actor will use NULL. The supplied label `Manager` will be retained as recorded, not treated as a verified individual staff identity.

### 2.12 Separating membership plans from their commercial terms

`data/plans.csv` contains the monthly fee, included room hours and extra room-hour charge. Overwriting any of these could make historical utilization (Question 3) or invoice reconstruction (Question 4) incorrect.

I decided to separate MembershipPlan (the package identity) from PlanTerms (its versioned commercial conditions), preserving all three terms together. Unlike memberships, I assume commercial terms continue until replaced. The applicable version is the latest `valid_from` on or before the requested date, with a unique combination of `plan_id` and `valid_from`. An explicit ending date would duplicate a fact derived from the next version and risk inconsistency. Plan withdrawal is a separate availability decision, not a change to historical terms.

Monetary amounts will use an exact decimal type rather than floating-point values.

### 2.13 Establishing the initial commercial terms

`data/plans.csv` has no effective dates. The invoices support the supplied prices for January and February 2025, but do not prove their original starting dates or historical allowances.

I will use 1 January 2025 as the initial PlanTerms baseline, marked `ESTIMATED` in `start_source`, distinguishing it from subsequently recorded dates.

### 2.14 Auditing changes to commercial terms

The brief's *What They're Hoping For* requires identifying who changed a price and when. PlanTerms will retain each new version with `recorded_by` and `recorded_at`, separate from its effective date. This avoids a separate price audit table for ordinary changes.

I will enforce append-only history using a trigger that rejects UPDATE and DELETE. New versions require an application-supplied actor and a database-generated recording time; missing actors will be rejected. The controlled legacy import is an exception: unknown original actors and timestamps remain NULL, not the import time.

An incorrect effective price will be corrected through a new version with a new effective date, leaving existing invoices unchanged. Correcting a version on the same effective date, correcting an erroneous scheduled future version, or restating past terms requires a controlled administrative procedure with its own audit history, outside this lab's scope.

### 2.15 Structure and historical reconstruction of invoices

`data/invoices.csv` records invoice number, member email, billing month, total amount and status, without line items or an issue date. Question 4 requires historical reconstruction rather than itemized billing, so I decided to use one Invoice entity. It will store the actual amount, reference Member via `member_id`, and optionally reference PlanTerms via `terms_id`, which already identifies the plan. No separate plan or membership reference is needed.

New invoices will record their actual issue date and applicable terms when raised, preserving that reference and amount despite later price changes. Legacy `issued_on` values will remain NULL. I will use the first day of the billing month as a reconstruction reference, not an assumed issue date. Where the applicable terms and invoice amount agree, I will provisionally link those terms; conflicts or insufficient evidence leave the link unknown (section 2.19). A matching fee is evidence, not proof of itemization.

`terms_source` will be mandatory: `RECORDED` or `INFERRED` requires a non-null `terms_id`, while `UNKNOWN` requires NULL. A CHECK constraint will enforce these combinations. For Zainab, the convention gives RESIDENT in January and FLEX in February, matching INV-003 and INV-004 and her 1 February plan change; actual issue dates and charge breakdowns remain unknown.

The export has one invoice per member per month, but this is not a confirmed rule. Only invoice numbers will be unique, permitting corrections or additional invoices. Question 2 will sum recorded amounts. InvoiceLine can be added if itemized billing is later required.

### 2.16 Preserving booking changes

The brief requires booking disputes to be reconstructable and staff changes attributable. The booking export contains no previous versions. Updating a booking would overwrite its original state, so I will use BookingAudit to retain every creation, modification and deletion with its booking ID, operation, old and new values, actor and timestamp.

A database trigger will audit INSERT (new values only), UPDATE (both) and DELETE (old values only). The original booking ID is historical information, not a foreign key, so the audit survives booking deletion.

A shared database login cannot identify the staff member. Java or an authorized SQL client will supply an actor using a transaction-local setting, which the trigger reads alongside a database-generated timestamp. Missing actors cause ordinary changes to be rejected. Transaction-local scope prevents identity leaking across reused connections. This records the supplied identity, not independently authenticated staff; production would require authenticated sessions.

### 2.17 Storage of free-form member and company notes

Under *A Few Things Worth Knowing*, the brief describes notes with varying content. The `member_notes` column in `data/bookings.csv` contains ordinary text, including pet arrangements, invoice preferences and desk preferences. Linda's note repeats in bookings 5 and 6.

I decided to store optional text attributes in Member and Company, with member notes stored once rather than on every booking. Missing later notes will not overwrite known notes, and company notes will not be invented. This avoids unnecessary columns, redundancy and separate document-store infrastructure, since no current business question requires structured document queries.

PostgreSQL JSONB remains an option if notes become structured; enforced business rules should use structured attributes rather than informal notes.

### 2.18 Supporting virtual-office memberships

Under *A Few Things Worth Knowing*, the brief introduces virtual-office memberships with a business address and mail handling but no physical desk. It does not specify meeting-room eligibility or operational mail tracking.

I will keep Membership independent of physical bookings and distinguish PHYSICAL and VIRTUAL in MembershipPlan. Adding the virtual package requires inserting a plan and its initial PlanTerms (zero included room hours if agreed), without table changes. Existing Membership and Invoice structures still apply.

I will not introduce separate benefit or mail-management entities without a demonstrated requirement. Meeting-room eligibility remains subject to clarification; no restriction will be inferred from the lack of a desk.

### 2.19 Handling Bright’s January invoice

INV-009 in `data/invoices.csv` records GHS 2,000 for Bright's January invoice. `data/plan_changes.csv` records his RESIDENT-to-STUDIO transition on 15 January, while `data/plans.csv` lists those fees as GHS 900 and GHS 2,000 respectively.

The invoice matches STUDIO, but the first-day lookup returns RESIDENT. Without an issue date, line items or a confirmed mid-month billing policy, I cannot establish whether the invoice reflects proration, the replacement plan's full fee or another policy. I will retain the actual GHS 2,000 amount, set `terms_id` to NULL and `terms_source` to `UNKNOWN`, and expose the discrepancy rather than forcing the historical records to agree.

### 2.20 Determining which hours count towards membership allowances

Question 3 asks for members who booked fewer hours in February than their plans include. `data/plans.csv` specifically names `included_room_hours`, and `data/bookings.csv` distinguishes ROOM and DESK. Naa Dedei has four room bookings (7, 10, 16, 25) and seven desk bookings (8, 11, 15, 31, 32, 37, 42), against FLEX's four included room hours. Counting all eleven would compare unlike measures.

I will count only room bookings, including zero room hours for members with no bookings or only desk bookings. The allowance will come from membership and terms effective on the reporting date, 28 February 2025. This is a reporting convention, not a proration policy; no supplied plan changes occur mid-February. Future mid-month changes require clarification.

The report will return booked, included and unused room hours and plan source, with unresolved allowances marked undetermined. Zero usage against a zero allowance is not underutilization.

## 3. Conceptual Data Model

The conceptual model identifies the main business entities,
their relationships, cardinalities and optionality based on
the business brief and the decisions in the ambiguity log.

![Conceptual ERD](conceptual-erd.svg)

## 4. Logical Data Model

The logical model extends the conceptual model by defining
entity attributes, primary keys, foreign keys and integrity
constraints without committing to database-specific data types.

![Logical ERD](logical-erd.svg)
