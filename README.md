# PetCare Manager

CS157A Team 11 project.

PetCare Manager is a web app for a small pet-sitting business. Pet owners can save their pets, book services, pay for bookings, and review the care they got. The sitter can manage services, bookings, payments, and reviews in one place, without paying a marketplace app a cut of every booking.

## Team

- Yi Xiao
- Tunir Bhattacharya

## Built with

- Java and JSP, running on Apache Tomcat 10 or newer
- MySQL 8
- MySQL Connector/J (already included in `webapp/WEB-INF/lib`)

## Functional requirements

| # | Requirement | What the app does | Page |
|---|---|---|---|
| FR1 | Account management | Users sign up and log in as a pet owner or the pet sitter. This is a solo business, so there is exactly one sitter account and sitter sign-up closes once it exists. Passwords (at least 8 characters) are stored as salted PBKDF2 hashes. Every page except the welcome, start, and account pages needs a login, so services can't be browsed before logging in. Sessions expire after 30 minutes of inactivity. | `start.jsp`, `account.jsp` |
| FR2 | Pet management | Owners add, edit, and delete their own pets. A pet that has bookings cannot be deleted. | `pets.jsp` |
| FR3 | Service management | Sitters add one of the standard services (Dog Walk 30/60 min, Drop-In Visit 30/60 min, Daycare up to 12 hours, Boarding, House Sitting) and set each one's price, capacity and availability. Owners browse the available services. | `services.jsp` |
| FR4 | Booking management | Owners request a booking for one or more pets, with care instructions, and can cancel a requested booking any time, or a confirmed booking up to 24 hours before it starts. Owners can edit care instructions for each pet while the booking is open. Sitters confirm, decline, start, complete, or cancel bookings. Capacity and double-booking are checked, and bookings can't start in the past. | `bookings.jsp` |
| FR5 | Payment management | Owners and sitters record and view payments for their bookings (cash, credit card, Venmo, or Zelle; pending, paid, or refunded). A summary shows the totals. Owners can record pending or paid; only the sitter can record a refund, and only for a paid payment. | `payments.jsp` |
| FR6 | Review management | After a booking is completed, the owner leaves a 1 to 5 star rating, an optional comment, and an optional tip. The sitter sees the reviews, the average rating, and the tips. | `reviews.jsp` |
| FR8 | Reports | The sitter picks a date range, report type, service category, and booking status and sees revenue, number of bookings, bookings by status, the most-booked services, and the payment and booking history. | `reports.jsp` |
| FR9 | Client account management | The sitter searches clients, sees each client's booking history, money paid, and pets, and suspends or reactivates an account with a reason. A suspended client cannot log in, and one who is already logged in can no longer request bookings, change pets, or add reviews. | `clients.jsp` |
| FR10 | Calendar | The owner and the sitter see their bookings on a monthly calendar, color-coded by status. | `calendar.jsp` |

Rules built into the pages:

- A payment can be recorded only after the sitter has confirmed the booking. Each booking has one payment, and saving again updates it.
- Choosing a booking on the payments page fills in its service price. Change the amount if the final total is different, for example for several nights.
- A booking can be reviewed once, and only after it is completed.
- Dog Walk and Drop-In Visit bookings last exactly the service's length (30 or 60 minutes). Picking the service fills in the end time. The 30- and 60-minute options of the same service can't be booked together; one Dog Walk plus one Drop-In Visit can share a booking, and its length and price are the sum.
- Daycare, Boarding and House Sitting are booked on their own. Daycare is up to 12 hours and must end the same day. Boarding and House Sitting are overnight (they end on a later day) with no maximum stay; they are charged per started 24-hour period. These rules are checked on the server, not only in the browser.
- Boarding and Daycare use the sitter's business address automatically. Dog Walk, Drop-In Visit and House Sitting use the address the owner picks or adds. Booking history, calendar, payments and reports show which one applies.
- A sitter can add standard or custom services. The category and duration are fixed after creation; price, capacity and availability can change, and old bookings keep the charged price saved in `booking_service.PriceAtBooking`.
- **Drop-In Visit, 60 minutes has no price in the sample data.** It starts unavailable. The sitter enters its price under Manage services > Edit and ticks Available to book.
- Only the sitter can use the Clients, Reports, and Table pages.
- New bookings, status changes, service changes, payments, reviews, and account suspensions are saved to the `audit_log` table.

## Project layout

```
CS157A-team11_PetCare/
  petcare_DB.sql         Creates the database, tables, and sample rows
  migration_services_and_locations.sql   Upgrades an existing database (see below)
  Team11_*.pdf           Project proposal and database design document
  webapp/
    index.jsp            Welcome page
    start.jsp            Choose pet owner or pet sitter
    account.jsp          Sign up and log in (FR1)
    dashboard.jsp        Dashboard for owners and sitters
    pets.jsp             Manage pets, owners only (FR2)
    services.jsp         Browse or manage services (FR3)
    bookings.jsp         Request and manage bookings (FR4)
    payments.jsp         Record and view payments (FR5)
    reviews.jsp          Leave and view reviews (FR6)
    clients.jsp          Suspend or reactivate client accounts (sitter only)
    reports.jsp          Revenue and booking reports (sitter only)
    calendar.jsp         Monthly calendar of bookings, color-coded by status
    table.jsp            Shows the raw rows of one table (sitters only, password hashes hidden)
    css/ js/ assets/     Styles, sound button, images, and music
    META-INF/            db.properties (MySQL connection settings)
    WEB-INF/jspf/        Shared page parts and database code (db.jspf)
    WEB-INF/lib/         MySQL driver
```

## How to run it

### 1. Create the database

Open `petcare_DB.sql` in MySQL Workbench and run the whole file. It creates the `petcare_manager` database with the application tables and fills them with sample data. Running it again deletes everything in those tables, including accounts you made in the app, and restores the sample data.

The Eclipse web module deploys the repository's `webapp/` directory, and both tracked database property files point to `petcare_manager`. If an owner page shows stale sitter data, check the active runtime's `META-INF/db.properties` and run the complete `petcare_DB.sql` script again. This resets stale seed rows and restores the single Pawsitive Care sitter, three completed bookings, and three reviews.

**Already have the database from an older version?** Don't reset it. Run `migration_services_and_locations.sql` once instead. It removes the old schedule table (the cause of the "Table ... doesn't exist" error), archives `care_event` as `care_event_archive`, adds the Drop-In category, merges the Daycare services into one, standardizes service names, and moves Boarding/Daycare bookings to the sitter's business address. The Shared Care Schedule feature was removed because a booking's start and end time already are the agreed drop-off and pick-up times.

### 2. Add your MySQL login

Open `webapp/META-INF/db.properties` and fill in your own details:

```
db.url=jdbc:mysql://localhost:3306/petcare_manager?useSSL=false&allowPublicKeyRetrieval=true&serverTimezone=UTC
db.user=root
db.password=your_mysql_password
```

Do not push your real password to GitHub. Change it back to `CHANGE_ME` before you commit.

If you use a separate MySQL user instead of `root`, give it access to the new database (run this as an admin account):

```sql
GRANT ALL PRIVILEGES ON petcare_manager.* TO 'your_user'@'localhost';
FLUSH PRIVILEGES;
```

### 3. Run it on Tomcat

**Option A: Tomcat by itself**

1. Copy the `webapp` folder into Tomcat's `webapps` folder and rename it to `petcare`.
2. Start Tomcat.
3. Open http://localhost:8080/petcare/

**Option B: Eclipse**

1. Copy everything inside `webapp/` into your project's `src/main/webapp/` folder (do not leave a second nested `webapp` folder inside it).
2. Right-click the project > Properties > Targeted Runtimes, check Apache Tomcat, and click Apply.
3. Right-click the project > Run As > Run on Server.
4. Open `http://localhost:8080/<your-project-name>/`

### 4. Make an account

The sample data has one sitter (Maria Lopez, Pawsitive Care) and 10 pet owners. Two sample accounts can log in (change these passwords before showing the app to anyone):

| Role | Email | Password |
|---|---|---|
| Pet sitter | `maria@pawsitivecare.com` | `PetCareSitter1!` |
| Pet owner | `emily.carter@gmail.com` | `PetCareOwner1!` |

The other sample owners have placeholder passwords. To make a new owner account, pick **"Own a pet?"**. Sitter sign-up is closed because the sitter account already exists.

## Try the whole flow

1. Log in as the **sitter** (Maria) and add a service on **Manage services**.
2. Sign up as a new **owner** (or use a second browser or private window), add a pet on **My pets**, then open **Browse services** and click **Book this**.
3. Back in the sitter account, open **Manage bookings** and set the booking to **Confirmed**, then later to **Completed**.
4. In either account, open **Payments**, pick the booking, and save a payment.
5. In the owner account, open **My reviews**, rate the completed booking, and add a tip.
6. Book a Boarding service as an owner and check that the booking shows the sitter's address; book a Drop-In Visit and check that it shows your own address.
7. Open **Calendar** in either account and find the booking on its days.
8. As the sitter, open **Reports** and try the date range, report type, category, and status filters.
9. As the sitter, open **Clients**, view a client's history, and suspend and then reactivate that client with a reason.
10. In MySQL Workbench, run `SELECT * FROM audit_log ORDER BY LogID DESC;` to see every step recorded.

Standard services: Dog Walk and Drop-In Visit (30 or 60 minutes each, priced separately), Daycare (up to 12 hours), Boarding and House Sitting (overnight, charged per started 24-hour period). Sitters can choose a standard type or add a custom service with its own name, category, duration, price, capacity, and availability. Drop-In Visit is its own category (`DROP_IN`), not House Sitting.

## Troubleshooting

| Problem | What to do |
|---|---|
| 404 page | Include the app name in the address, like `localhost:8080/petcare/` |
| "MySQL rejected the username or password" | Check `db.user` and `db.password` in `db.properties` |
| "Access denied for user ... to database 'petcare_manager'" | The user exists but has no rights on this database. Run the `GRANT` from step 2. |
| "The database name in db.url does not exist" | Make sure `db.url` ends in `/petcare_manager?...` and that you ran `petcare_DB.sql` |
| "Unknown column ..." or "Table ... doesn't exist" | The app is connected to an older database. Check `db.url`, or run the current `petcare_DB.sql` again. |
| "Payments can be recorded after the sitter confirms the booking." | Log in as the sitter and set the booking to Confirmed first |
| "Tomcat could not reach MySQL" | Start the MySQL server and check the port (usually 3306) |
| Errors that mention `jakarta` | Use Tomcat 10 or newer. Tomcat 9 will not work. |
| Changes don't show up | Restart Tomcat and hard refresh the browser (Ctrl+F5) |

Note for Linux: MySQL table names are case-sensitive there by default. The pages and `petcare_DB.sql` use the same names except for capitalization (for example `Booking` and `booking`), which MySQL accepts by default on Windows and macOS. On Linux you may need to set `lower_case_table_names=1` before creating the database.
