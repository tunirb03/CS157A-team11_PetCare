# Changes made while completing the project

## Code
- Removed browse-before-login: deleted `browse.jsp`, the home page "Browse services" button, and the stale nested copy `webapp/webapp/` (it held another `browse.jsp` still reachable by URL). Logged-in owners still browse on `services.jsp`.
- `table.jsp`: sitters only; `PasswordHash` column hidden (any logged-in owner could read every table before).
- Payments: owners can't mark a payment refunded; refund needs an earlier paid payment; refunded is final; owners can't overwrite a payment the sitter marked paid.
- Bookings: start must be in the future; clients cancel confirmed bookings up to 24 h before start (`CANCEL_HOURS` in `bookings.jsp`); clients can edit care instructions per pet while the booking is open.
- Suspended clients who are still logged in can no longer create bookings, change pets, or add reviews.
- Sessions expire after 30 minutes; signup needs a password of 8+ characters and a name.
- Pet cards now show the photo (http/https URL), color, markings, and favorite toys.
- New `calendar.jsp` (monthly, color-coded) + sidebar link.
- `src/main/webapp/META-INF/db.properties`: removed a committed real password and the old `petcare_model` database name.

- One sitter: sample data now has a single sitter (user 11, Maria Lopez) who owns all 10 services, bookings and audit entries. Other sitters, one extra sitter address and their users were removed; booking 4 now uses the sitter's address, and a home address was added for owner 9 so Address still has 10 rows. Service 6 was renamed "Premium Overnight Boarding" so names are unique. Sitter sign-up closes once a sitter exists (`account.jsp`, `start.jsp`).
- Owners see only the single sitter's services (`services.jsp`, booking form), without "Offered by" labels.
- Demo logins: sitter `maria@pawsitivecare.com` / `PetCareSitter1!`, owner `emily.carter@gmail.com` / `PetCareOwner1!`.

## Still to decide / update in the documents (PDFs not edited)
1. Proposal and design doc say visitors may view services; the app no longer allows it. Delete that sentence (Design doc sections 2 and 4, proposal "User Authentication").
2. Design doc section 3 lists feeding, medication, and behavior as Pet inputs, but the Pet table and ERD don't have them (they live in CareInstruction per booking). Either move those inputs to section 7 or add the columns to Pet and the ERD.
3. Docs already say one sitter, which the app and data now match. Note the Sitter table has 1 row, which conflicts with "at least 10 rows per table" in the design doc; mention it or check with your instructor. Retake the Workbench screenshots for User, Sitter, Service, Booking, Address and AuditLog.
4. Docs say a sitter can't have overlapping confirmed bookings; the app enforces per-service capacity and per-pet overlap instead. Reword the doc rule, or add a sitter-overlap check.
5. The ERD in the design doc is only a Google Drive link under an embedded image; make sure the link is shared with "anyone with the link".
6. Design doc section 7 lists "other special instructions" for care instructions, which has no column; the invoice is also still edited by hand after the actual care time is shown (no automatic price from drop-off/pick-up).
