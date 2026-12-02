-- PetCare Manager: bring an EXISTING petcare_manager database in line with the current code.
-- Run once in MySQL Workbench as an admin user. Safe to run again.
-- (A brand-new database does not need this: petcare_DB.sql already has everything.)
--
-- What it does
--   1. Drops care_schedule (the removed Shared Care Schedule feature).
--   2. Copies care_event into care_event_archive, then drops care_event. Nothing reads or writes care_event
--      any more; the archive keeps the old drop-off / pick-up timestamps. Drop the archive when you no longer want it.
--   3. Adds the DROP_IN service category and moves drop-ins that were filed as HOUSE_SITTING into it.
--   4. Merges every Daycare service (Half Day, Full Day) into one "Daycare - up to 12 hours".
--      Old bookings keep PriceAtBooking; they now point at the merged Daycare service.
--   5. Gives every service its standard name and internal duration.
--   6. Adds Drop-In 30 ($30.00, only if none exists) and Drop-In 60 (UNAVAILABLE, price 0.00: enter it in the app).
--   7. Points Boarding and Daycare bookings at the sitter's BUSINESS address.
--   8. Adds a unique key so a sitter can't have two services with the same type and duration.

USE petcare_manager;
SET NAMES utf8mb4;

-- 1 ---------------------------------------------------------------------------------------------
DROP TABLE IF EXISTS care_schedule;

-- 2 ---------------------------------------------------------------------------------------------
SET @has_ce := (SELECT COUNT(*) FROM information_schema.tables WHERE table_schema=DATABASE() AND table_name='care_event');
SET @has_arch := (SELECT COUNT(*) FROM information_schema.tables WHERE table_schema=DATABASE() AND table_name='care_event_archive');
SET @sql := IF(@has_ce=1 AND @has_arch=0, 'CREATE TABLE care_event_archive AS SELECT * FROM care_event', 'SELECT ''care_event already archived or absent''');
PREPARE s FROM @sql; EXECUTE s; DEALLOCATE PREPARE s;
SET @sql := IF(@has_ce=1, 'DROP TABLE care_event', 'SELECT 1');
PREPARE s FROM @sql; EXECUTE s; DEALLOCATE PREPARE s;

-- 3 ---------------------------------------------------------------------------------------------
ALTER TABLE service MODIFY Category ENUM('WALKING','DROP_IN','DAYCARE','BOARDING','HOUSE_SITTING') NOT NULL;
UPDATE service SET Category='DROP_IN'
 WHERE (Category='HOUSE_SITTING' AND DurationMinutes < 1440) OR ServiceName LIKE '%Drop%In%';

-- 4 ---------------------------------------------------------------------------------------------
DROP TEMPORARY TABLE IF EXISTS tmp_daycare_keep;
CREATE TEMPORARY TABLE tmp_daycare_keep AS
  SELECT SitterID, ServiceID AS KeepID FROM (
    SELECT SitterID, ServiceID,
           ROW_NUMBER() OVER (PARTITION BY SitterID ORDER BY DurationMinutes DESC, ServiceID) AS rn
    FROM service WHERE Category='DAYCARE') x WHERE rn=1;

DELETE bs FROM booking_service bs
  JOIN service s ON s.ServiceID=bs.ServiceID
  JOIN tmp_daycare_keep k ON k.SitterID=s.SitterID
  JOIN booking_service keeper ON keeper.BookingID=bs.BookingID AND keeper.ServiceID=k.KeepID
 WHERE s.Category='DAYCARE' AND s.ServiceID<>k.KeepID;

UPDATE booking_service bs
  JOIN service s ON s.ServiceID=bs.ServiceID
  JOIN tmp_daycare_keep k ON k.SitterID=s.SitterID
   SET bs.ServiceID=k.KeepID
 WHERE s.Category='DAYCARE' AND s.ServiceID<>k.KeepID;

DELETE s FROM service s JOIN tmp_daycare_keep k ON k.SitterID=s.SitterID
 WHERE s.Category='DAYCARE' AND s.ServiceID<>k.KeepID;
DROP TEMPORARY TABLE IF EXISTS tmp_daycare_keep;

-- 5 ---------------------------------------------------------------------------------------------
UPDATE service SET DurationMinutes=720,  ServiceName='Daycare — up to 12 hours',
  Description='Daytime care at the sitter''s address, up to 12 hours, ending the same day.' WHERE Category='DAYCARE';
UPDATE service SET DurationMinutes=1440, ServiceName='Boarding — overnight, up to 24 hours',
  Description='Your pet stays overnight at the sitter''s address, up to 24 hours.' WHERE Category='BOARDING';
UPDATE service SET DurationMinutes=1440, ServiceName='House Sitting — overnight, up to 24 hours',
  Description='The sitter stays overnight at your address with your pet, up to 24 hours.' WHERE Category='HOUSE_SITTING';
UPDATE service SET ServiceName=CONCAT('Dog Walk — ', DurationMinutes, ' minutes'),
  Description=CONCAT('A ', DurationMinutes, '-minute neighborhood walk with your dog.') WHERE Category='WALKING';
UPDATE service SET ServiceName=CONCAT('Drop-In Visit — ', DurationMinutes, ' minutes'),
  Description=CONCAT('A ', DurationMinutes, '-minute visit at your address to feed, play with, and check on your pet.') WHERE Category='DROP_IN';

-- 6 --------------------------------------------------------------------------------------------- 
INSERT INTO service (SitterID,ServiceName,Category,Description,Price,DurationMinutes,Capacity,AvailabilityStatus)
SELECT st.UserID,'Drop-In Visit — 30 minutes','DROP_IN','A 30-minute visit at your address to feed, play with, and check on your pet.',30.00,30,3,'AVAILABLE'
FROM sitter st WHERE NOT EXISTS (SELECT 1 FROM service x WHERE x.SitterID=st.UserID AND x.Category='DROP_IN' AND x.DurationMinutes=30);
-- ENTER THE 60-MINUTE DROP-IN PRICE in the app (Manage services > Drop-In Visit — 60 minutes > Edit). Not invented here.
INSERT INTO service (SitterID,ServiceName,Category,Description,Price,DurationMinutes,Capacity,AvailabilityStatus)
SELECT st.UserID,'Drop-In Visit — 60 minutes','DROP_IN','A 60-minute visit at your address to feed, play with, and check on your pet.',0.00,60,2,'UNAVAILABLE'
FROM sitter st WHERE NOT EXISTS (SELECT 1 FROM service x WHERE x.SitterID=st.UserID AND x.Category='DROP_IN' AND x.DurationMinutes=60);

-- A cancelled sample booking (#7) was a 30-minute drop-in recorded under House Sitting; correct it only if it still looks like that.
UPDATE booking_service bs
  JOIN service old ON old.ServiceID=bs.ServiceID AND old.Category='HOUSE_SITTING'
  JOIN service di ON di.SitterID=old.SitterID AND di.Category='DROP_IN' AND di.DurationMinutes=30
   SET bs.ServiceID=di.ServiceID
 WHERE bs.BookingID=7 AND bs.PriceAtBooking=30.00;
UPDATE booking SET EndDateTime='2026-09-05 12:30:00'
 WHERE BookingID=7 AND EndDateTime='2026-09-05 12:45:00' AND StartDateTime='2026-09-05 12:00:00';

-- 7 ---------------------------------------------------------------------------------------------
UPDATE booking b
  JOIN (SELECT DISTINCT bs.BookingID FROM booking_service bs JOIN service s ON s.ServiceID=bs.ServiceID
         WHERE s.Category IN ('BOARDING','DAYCARE')) x ON x.BookingID=b.BookingID
  JOIN (SELECT UserID, MIN(AddressID) AS AddressID FROM address WHERE AddressType='BUSINESS' GROUP BY UserID) sa ON sa.UserID=b.SitterID
   SET b.AddressID=sa.AddressID;

-- 8 ---------------------------------------------------------------------------------------------
SET @dups := (SELECT COUNT(*) FROM (SELECT 1 FROM service GROUP BY SitterID,Category,DurationMinutes HAVING COUNT(*)>1) d);
SET @has_key := (SELECT COUNT(*) FROM information_schema.statistics WHERE table_schema=DATABASE() AND table_name='service' AND index_name='service_sitter_type_duration');
SET @sql := IF(@dups=0 AND @has_key=0, 'ALTER TABLE service ADD UNIQUE KEY service_sitter_type_duration (SitterID,Category,DurationMinutes)', 'SELECT ''unique key skipped (already there, or duplicates listed below)''');
PREPARE s FROM @sql; EXECUTE s; DEALLOCATE PREPARE s;

-- Checks: each should return the rows described -------------------------------------------------
SELECT 'services' AS what, ServiceID, SitterID, ServiceName, Category, DurationMinutes, Price, AvailabilityStatus FROM service ORDER BY SitterID, Category, DurationMinutes;
SELECT 'duplicate services (should be none)' AS what, SitterID, Category, DurationMinutes, COUNT(*) FROM service GROUP BY SitterID,Category,DurationMinutes HAVING COUNT(*)>1;
SELECT 'boarding/daycare bookings not at a BUSINESS address (should be none)' AS what, b.BookingID, b.AddressID
  FROM booking b JOIN booking_service bs ON bs.BookingID=b.BookingID JOIN service s ON s.ServiceID=bs.ServiceID
  JOIN address a ON a.AddressID=b.AddressID WHERE s.Category IN ('BOARDING','DAYCARE') AND a.AddressType<>'BUSINESS';
SELECT 'care tables left (should list only care_event_archive and care_instruction)' AS what, table_name
  FROM information_schema.tables WHERE table_schema=DATABASE() AND table_name LIKE 'care%';
