CREATE DATABASE  IF NOT EXISTS `petcare_manager` /*!40100 DEFAULT CHARACTER SET utf8mb4 COLLATE utf8mb4_0900_ai_ci */ /*!80016 DEFAULT ENCRYPTION='N' */;
USE `petcare_manager`;
-- MySQL dump 10.13  Distrib 8.0.46, for Win64 (x86_64)
--
-- Host: 127.0.0.1    Database: petcare_manager
-- ------------------------------------------------------
-- Server version	26.7.0

/*!40101 SET @OLD_CHARACTER_SET_CLIENT=@@CHARACTER_SET_CLIENT */;
/*!40101 SET @OLD_CHARACTER_SET_RESULTS=@@CHARACTER_SET_RESULTS */;
/*!40101 SET @OLD_COLLATION_CONNECTION=@@COLLATION_CONNECTION */;
/*!50503 SET NAMES utf8 */;
/*!40103 SET @OLD_TIME_ZONE=@@TIME_ZONE */;
/*!40103 SET TIME_ZONE='+00:00' */;
/*!40014 SET @OLD_UNIQUE_CHECKS=@@UNIQUE_CHECKS, UNIQUE_CHECKS=0 */;
/*!40014 SET @OLD_FOREIGN_KEY_CHECKS=@@FOREIGN_KEY_CHECKS, FOREIGN_KEY_CHECKS=0 */;
/*!40101 SET @OLD_SQL_MODE=@@SQL_MODE, SQL_MODE='NO_AUTO_VALUE_ON_ZERO' */;
/*!40111 SET @OLD_SQL_NOTES=@@SQL_NOTES, SQL_NOTES=0 */;
SET @MYSQLDUMP_TEMP_LOG_BIN = @@SESSION.SQL_LOG_BIN;
SET @@SESSION.SQL_LOG_BIN= 0;

--
-- GTID state at the beginning of the backup 
--

SET @@GLOBAL.GTID_PURGED=/*!80000 '+'*/ 'beb52ddb-a659-11f1-9088-1cce51e979be:1-54';

--
-- Table structure for table `address`
--

DROP TABLE IF EXISTS `address`;
/*!40101 SET @saved_cs_client     = @@character_set_client */;
/*!50503 SET character_set_client = utf8mb4 */;
CREATE TABLE `address` (
  `AddressID` int NOT NULL AUTO_INCREMENT,
  `UserID` int NOT NULL,
  `Street` varchar(150) NOT NULL,
  `City` varchar(60) NOT NULL,
  `State` char(2) NOT NULL,
  `ZipCode` varchar(10) NOT NULL,
  `AddressType` enum('HOME','BUSINESS','OTHER') NOT NULL,
  PRIMARY KEY (`AddressID`),
  KEY `UserID` (`UserID`),
  CONSTRAINT `address_ibfk_1` FOREIGN KEY (`UserID`) REFERENCES `user` (`UserID`)
) ENGINE=InnoDB AUTO_INCREMENT=11 DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_0900_ai_ci;
/*!40101 SET character_set_client = @saved_cs_client */;

--
-- Dumping data for table `address`
--

LOCK TABLES `address` WRITE;
/*!40000 ALTER TABLE `address` DISABLE KEYS */;
INSERT INTO `address` VALUES (1,1,'245 N 4th St','San Jose','CA','95112','HOME'),(2,2,'1780 Homestead Rd','Santa Clara','CA','95050','HOME'),(3,3,'930 E El Camino Real','Sunnyvale','CA','94087','HOME'),(4,4,'512 Almaden Ave','San Jose','CA','95110','HOME'),(5,5,'3350 Stevens Creek Blvd','San Jose','CA','95117','HOME'),(6,6,'10200 Bubb Rd','Cupertino','CA','95014','HOME'),(7,7,'88 S 10th St','San Jose','CA','95112','HOME'),(8,8,'15 University Ave','Los Gatos','CA','95030','HOME'),(9,11,'1190 Lincoln Ave','San Jose','CA','95125','BUSINESS'),(10,9,'725 Willow St','San Jose','CA','95125','HOME');
/*!40000 ALTER TABLE `address` ENABLE KEYS */;
UNLOCK TABLES;


--
-- Table structure for table `audit_log`
--

DROP TABLE IF EXISTS `audit_log`;
/*!40101 SET @saved_cs_client     = @@character_set_client */;
/*!50503 SET character_set_client = utf8mb4 */;
CREATE TABLE `audit_log` (
  `LogID` int NOT NULL AUTO_INCREMENT,
  `UserID` int NOT NULL,
  `Action` varchar(50) NOT NULL,
  `Description` varchar(255) DEFAULT NULL,
  `ActionTime` datetime NOT NULL DEFAULT CURRENT_TIMESTAMP,
  PRIMARY KEY (`LogID`),
  KEY `UserID` (`UserID`),
  CONSTRAINT `audit_log_ibfk_1` FOREIGN KEY (`UserID`) REFERENCES `user` (`UserID`)
) ENGINE=InnoDB AUTO_INCREMENT=11 DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_0900_ai_ci;
/*!40101 SET character_set_client = @saved_cs_client */;

--
-- Dumping data for table `audit_log`
--

LOCK TABLES `audit_log` WRITE;
/*!40000 ALTER TABLE `audit_log` DISABLE KEYS */;
INSERT INTO `audit_log` VALUES (1,11,'CONFIRM_BOOKING','Confirmed booking 1','2026-07-25 11:00:00'),(2,11,'CONFIRM_BOOKING','Confirmed booking 2','2026-08-01 13:00:00'),(3,11,'UPDATE_BOOKING','Marked booking 3 as COMPLETED','2026-08-07 12:10:00'),(4,11,'CONFIRM_BOOKING','Confirmed booking 4','2026-08-08 12:30:00'),(5,11,'UPDATE_SERVICE','Changed Overnight Boarding price from 60.00 to 65.00','2026-08-20 09:00:00'),(6,11,'REFUND_PAYMENT','Refunded payment for booking 7','2026-09-06 10:00:00'),(7,11,'UPDATE_BOOKING','Marked booking 8 as COMPLETED','2026-09-10 17:05:00'),(8,11,'SUSPEND_ACCOUNT','Suspended client 10: repeated no-shows','2026-09-14 10:00:00'),(9,11,'DEACTIVATE_SERVICE','Set Group Walk to UNAVAILABLE','2026-09-20 15:00:00'),(10,11,'UPDATE_BOOKING','Marked booking 10 as COMPLETED','2026-09-25 09:05:00');
/*!40000 ALTER TABLE `audit_log` ENABLE KEYS */;
UNLOCK TABLES;

--
-- Table structure for table `booking`
--

DROP TABLE IF EXISTS `booking`;
/*!40101 SET @saved_cs_client     = @@character_set_client */;
/*!50503 SET character_set_client = utf8mb4 */;
CREATE TABLE `booking` (
  `BookingID` int NOT NULL AUTO_INCREMENT,
  `ClientID` int NOT NULL,
  `SitterID` int NOT NULL,
  `AddressID` int NOT NULL,
  `StartDateTime` datetime NOT NULL,
  `EndDateTime` datetime NOT NULL,
  `Status` enum('REQUESTED','CONFIRMED','IN_PROGRESS','COMPLETED','CANCELLED','DECLINED') NOT NULL DEFAULT 'REQUESTED',
  `CreatedAt` datetime NOT NULL DEFAULT CURRENT_TIMESTAMP,
  PRIMARY KEY (`BookingID`),
  UNIQUE KEY `BookingClient` (`BookingID`,`ClientID`),
  KEY `ClientID` (`ClientID`),
  KEY `SitterID` (`SitterID`),
  KEY `AddressID` (`AddressID`),
  CONSTRAINT `booking_ibfk_1` FOREIGN KEY (`ClientID`) REFERENCES `client` (`UserID`),
  CONSTRAINT `booking_ibfk_2` FOREIGN KEY (`SitterID`) REFERENCES `sitter` (`UserID`),
  CONSTRAINT `booking_ibfk_3` FOREIGN KEY (`AddressID`) REFERENCES `address` (`AddressID`),
  CONSTRAINT `booking_chk_1` CHECK ((`EndDateTime` > `StartDateTime`))
) ENGINE=InnoDB AUTO_INCREMENT=11 DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_0900_ai_ci;
/*!40101 SET character_set_client = @saved_cs_client */;

--
-- Dumping data for table `booking`
--

LOCK TABLES `booking` WRITE;
/*!40000 ALTER TABLE `booking` DISABLE KEYS */;
INSERT INTO `booking` VALUES (1,1,11,9,'2026-08-01 09:00:00','2026-08-03 17:00:00','COMPLETED','2026-07-25 10:00:00'),(2,2,11,2,'2026-08-05 08:00:00','2026-08-05 09:00:00','COMPLETED','2026-08-01 12:30:00'),(3,3,11,3,'2026-08-07 08:00:00','2026-08-07 12:00:00','COMPLETED','2026-08-03 09:15:00'),(4,5,11,9,'2026-08-14 10:00:00','2026-08-17 10:00:00','CANCELLED','2026-08-08 11:45:00'),(5,6,11,6,'2026-08-20 18:00:00','2026-08-23 09:00:00','CANCELLED','2026-08-12 20:10:00'),(6,8,11,8,'2026-09-01 07:30:00','2026-09-01 09:30:00','CANCELLED','2026-08-28 16:00:00'),(7,1,11,1,'2026-09-05 12:00:00','2026-09-05 12:45:00','CANCELLED','2026-09-02 10:20:00'),(8,4,11,4,'2026-09-10 08:00:00','2026-09-10 17:00:00','CANCELLED','2026-09-04 14:05:00'),(9,1,11,9,'2026-09-15 09:00:00','2026-09-16 17:00:00','CANCELLED','2026-09-10 08:40:00'),(10,7,11,7,'2026-09-25 08:00:00','2026-09-25 09:00:00','CANCELLED','2026-09-21 21:15:00');
/*!40000 ALTER TABLE `booking` ENABLE KEYS */;
UNLOCK TABLES;

--
-- Table structure for table `booking_pet`
--

DROP TABLE IF EXISTS `booking_pet`;
/*!40101 SET @saved_cs_client     = @@character_set_client */;
/*!50503 SET character_set_client = utf8mb4 */;
CREATE TABLE `booking_pet` (
  `BookingID` int NOT NULL,
  `PetID` int NOT NULL,
  PRIMARY KEY (`BookingID`,`PetID`),
  KEY `PetID` (`PetID`),
  CONSTRAINT `booking_pet_ibfk_1` FOREIGN KEY (`BookingID`) REFERENCES `booking` (`BookingID`),
  CONSTRAINT `booking_pet_ibfk_2` FOREIGN KEY (`PetID`) REFERENCES `pet` (`PetID`)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_0900_ai_ci;
/*!40101 SET character_set_client = @saved_cs_client */;

--
-- Dumping data for table `booking_pet`
--

LOCK TABLES `booking_pet` WRITE;
/*!40000 ALTER TABLE `booking_pet` DISABLE KEYS */;
INSERT INTO `booking_pet` VALUES (1,1),(9,1),(7,2),(2,3),(3,4),(8,5),(4,6),(5,7),(10,8),(6,9);
/*!40000 ALTER TABLE `booking_pet` ENABLE KEYS */;
UNLOCK TABLES;

--
-- Table structure for table `booking_service`
--

DROP TABLE IF EXISTS `booking_service`;
/*!40101 SET @saved_cs_client     = @@character_set_client */;
/*!50503 SET character_set_client = utf8mb4 */;
CREATE TABLE `booking_service` (
  `BookingID` int NOT NULL,
  `ServiceID` int NOT NULL,
  `PriceAtBooking` decimal(8,2) NOT NULL,
  PRIMARY KEY (`BookingID`,`ServiceID`),
  KEY `ServiceID` (`ServiceID`),
  CONSTRAINT `booking_service_ibfk_1` FOREIGN KEY (`BookingID`) REFERENCES `booking` (`BookingID`),
  CONSTRAINT `booking_service_ibfk_2` FOREIGN KEY (`ServiceID`) REFERENCES `service` (`ServiceID`),
  CONSTRAINT `booking_service_chk_1` CHECK ((`PriceAtBooking` >= 0))
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_0900_ai_ci;
/*!40101 SET character_set_client = @saved_cs_client */;

--
-- Dumping data for table `booking_service`
--

LOCK TABLES `booking_service` WRITE;
/*!40000 ALTER TABLE `booking_service` DISABLE KEYS */;
INSERT INTO `booking_service` VALUES (1,2,60.00),(2,3,40.00),(3,10,28.00),(4,6,70.00),(5,8,90.00),(6,9,55.00),(7,4,30.00),(8,7,45.00),(9,2,65.00),(10,3,40.00);
/*!40000 ALTER TABLE `booking_service` ENABLE KEYS */;
UNLOCK TABLES;

--
-- Table structure for table `care_event`
--

DROP TABLE IF EXISTS `care_event`;
/*!40101 SET @saved_cs_client     = @@character_set_client */;
/*!50503 SET character_set_client = utf8mb4 */;
CREATE TABLE `care_event` (
  `EventID` int NOT NULL AUTO_INCREMENT,
  `BookingID` int NOT NULL,
  `PetID` int NOT NULL,
  `EventType` enum('DROP_OFF','PICK_UP') NOT NULL,
  `EventTime` datetime NOT NULL,
  PRIMARY KEY (`EventID`),
  KEY `BookingID` (`BookingID`,`PetID`),
  CONSTRAINT `care_event_ibfk_1` FOREIGN KEY (`BookingID`, `PetID`) REFERENCES `booking_pet` (`BookingID`, `PetID`)
) ENGINE=InnoDB AUTO_INCREMENT=11 DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_0900_ai_ci;
/*!40101 SET character_set_client = @saved_cs_client */;

--
-- Dumping data for table `care_event`
--

LOCK TABLES `care_event` WRITE;
/*!40000 ALTER TABLE `care_event` DISABLE KEYS */;
INSERT INTO `care_event` VALUES (1,1,1,'DROP_OFF','2026-08-01 09:05:00'),(2,1,1,'PICK_UP','2026-08-03 17:20:00'),(3,3,4,'DROP_OFF','2026-08-07 08:02:00'),(4,3,4,'PICK_UP','2026-08-07 12:05:00'),(5,4,6,'DROP_OFF','2026-08-14 10:10:00'),(6,4,6,'PICK_UP','2026-08-17 10:15:00'),(7,8,5,'DROP_OFF','2026-09-10 07:55:00'),(8,8,5,'PICK_UP','2026-09-10 17:10:00'),(9,9,1,'DROP_OFF','2026-09-15 09:00:00'),(10,9,1,'PICK_UP','2026-09-16 16:50:00');
/*!40000 ALTER TABLE `care_event` ENABLE KEYS */;
UNLOCK TABLES;


--
-- Table structure for table `care_instruction`
--

DROP TABLE IF EXISTS `care_instruction`;
/*!40101 SET @saved_cs_client     = @@character_set_client */;
/*!50503 SET character_set_client = utf8mb4 */;
CREATE TABLE `care_instruction` (
  `InstructionID` int NOT NULL AUTO_INCREMENT,
  `BookingID` int NOT NULL,
  `PetID` int NOT NULL,
  `FeedingInstructions` varchar(255) DEFAULT NULL,
  `MedicationNeeds` varchar(255) DEFAULT NULL,
  `BehavioralNotes` varchar(255) DEFAULT NULL,
  `EmergencyNotes` varchar(255) DEFAULT NULL,
  PRIMARY KEY (`InstructionID`),
  UNIQUE KEY `BookingID` (`BookingID`,`PetID`),
  CONSTRAINT `care_instruction_ibfk_1` FOREIGN KEY (`BookingID`, `PetID`) REFERENCES `booking_pet` (`BookingID`, `PetID`)
) ENGINE=InnoDB AUTO_INCREMENT=11 DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_0900_ai_ci;
/*!40101 SET character_set_client = @saved_cs_client */;

--
-- Dumping data for table `care_instruction`
--

LOCK TABLES `care_instruction` WRITE;
/*!40000 ALTER TABLE `care_instruction` DISABLE KEYS */;
INSERT INTO `care_instruction` VALUES (1,1,1,'2 cups kibble at 7am and 6pm',NULL,'Friendly, pulls on leash','Allergic to chicken'),(2,2,3,'No food during walk','Joint supplement at 7am','Slow on hills','Hip issues, avoid stairs'),(3,3,4,'Lunch snack at 11am',NULL,'Shy with big dogs','Escape artist, check gates'),(4,4,6,'Half cup soft food twice daily','Heart pill with breakfast','Gets anxious at night','Call owner if coughing'),(5,5,7,'Wet food at 8am and 8pm',NULL,'Hides from strangers at first',NULL),(6,6,9,'Water breaks every 30 minutes',NULL,'Herds other dogs, keep on leash',NULL),(7,7,2,'Quarter cup dry food',NULL,'Needs a quiet room',NULL),(8,8,5,'1 cup kibble at noon',NULL,'Loves fetch, very social',NULL),(9,9,1,'2 cups kibble at 7am and 6pm',NULL,'Friendly, pulls on leash','Allergic to chicken'),(10,10,8,'Treats only after the walk',NULL,'Sniffs everything, go slow','Eats anything, watch trash');
/*!40000 ALTER TABLE `care_instruction` ENABLE KEYS */;
UNLOCK TABLES;

--
-- Table structure for table `client`
--

DROP TABLE IF EXISTS `client`;
/*!40101 SET @saved_cs_client     = @@character_set_client */;
/*!50503 SET character_set_client = utf8mb4 */;
CREATE TABLE `client` (
  `UserID` int NOT NULL,
  `EmergencyContactName` varchar(100) DEFAULT NULL,
  `EmergencyContactPhone` varchar(20) DEFAULT NULL,
  PRIMARY KEY (`UserID`),
  CONSTRAINT `client_ibfk_1` FOREIGN KEY (`UserID`) REFERENCES `user` (`UserID`)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_0900_ai_ci;
/*!40101 SET character_set_client = @saved_cs_client */;

--
-- Dumping data for table `client`
--

LOCK TABLES `client` WRITE;
/*!40000 ALTER TABLE `client` DISABLE KEYS */;
INSERT INTO `client` VALUES (1,'Mark Carter','408-555-2286'),(2,'Linh Nguyen','650-555-2080'),(3,'Arjun Raman','650-555-1481'),(4,'Rosa Ortiz','650-555-3300'),(5,'Wei Chen','650-555-6360'),(6,'Sarah Whitaker','408-555-7075'),(7,'Omar Mohammed','650-555-3080'),(8,'Jenny Park','650-555-8780'),(9,'Luis Gomez','650-555-3633'),(10,'Neha Patel','669-555-5514');
/*!40000 ALTER TABLE `client` ENABLE KEYS */;
UNLOCK TABLES;

--
-- Table structure for table `payment`
--

DROP TABLE IF EXISTS `payment`;
/*!40101 SET @saved_cs_client     = @@character_set_client */;
/*!50503 SET character_set_client = utf8mb4 */;
CREATE TABLE `payment` (
  `PaymentID` int NOT NULL AUTO_INCREMENT,
  `BookingID` int NOT NULL,
  `Amount` decimal(8,2) NOT NULL,
  `PaymentMethod` enum('CASH','CREDIT_CARD','VENMO','ZELLE') NOT NULL,
  `PaymentStatus` enum('PENDING','PAID','REFUNDED') NOT NULL DEFAULT 'PENDING',
  `PaymentTime` datetime DEFAULT NULL,
  PRIMARY KEY (`PaymentID`),
  UNIQUE KEY `BookingID` (`BookingID`),
  CONSTRAINT `payment_ibfk_1` FOREIGN KEY (`BookingID`) REFERENCES `booking` (`BookingID`),
  CONSTRAINT `payment_chk_1` CHECK ((`Amount` >= 0))
) ENGINE=InnoDB AUTO_INCREMENT=11 DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_0900_ai_ci;
/*!40101 SET character_set_client = @saved_cs_client */;

--
-- Dumping data for table `payment`
--

LOCK TABLES `payment` WRITE;
/*!40000 ALTER TABLE `payment` DISABLE KEYS */;
INSERT INTO `payment` VALUES (1,1,120.00,'VENMO','PAID','2026-08-03 17:30:00'),(2,2,40.00,'CASH','PAID','2026-08-05 09:05:00'),(3,3,28.00,'ZELLE','PAID','2026-08-07 12:10:00'),(4,4,210.00,'CREDIT_CARD','PAID','2026-08-17 10:20:00'),(5,5,270.00,'ZELLE','PAID','2026-08-23 09:30:00'),(6,6,55.00,'VENMO','PAID','2026-09-01 09:45:00'),(7,7,30.00,'VENMO','REFUNDED','2026-09-06 10:00:00'),(8,8,45.00,'CREDIT_CARD','PAID','2026-09-10 17:15:00'),(9,9,65.00,'CASH','PAID','2026-09-16 17:10:00'),(10,10,40.00,'VENMO','PENDING',NULL);
/*!40000 ALTER TABLE `payment` ENABLE KEYS */;
UNLOCK TABLES;

--
-- Table structure for table `pet`
--

DROP TABLE IF EXISTS `pet`;
/*!40101 SET @saved_cs_client     = @@character_set_client */;
/*!50503 SET character_set_client = utf8mb4 */;
CREATE TABLE `pet` (
  `PetID` int NOT NULL AUTO_INCREMENT,
  `OwnerID` int NOT NULL,
  `PetName` varchar(50) NOT NULL,
  `Species` varchar(30) NOT NULL,
  `Breed` varchar(50) DEFAULT NULL,
  `Age` int DEFAULT NULL,
  `Gender` enum('Male','Female','Unknown') DEFAULT NULL,
  `Color` varchar(50) DEFAULT NULL,
  `Markings` varchar(100) DEFAULT NULL,
  `FavoriteToys` varchar(100) DEFAULT NULL,
  `EmergencyNotes` varchar(255) DEFAULT NULL,
  `PhotoURL` varchar(255) DEFAULT NULL,
  PRIMARY KEY (`PetID`),
  KEY `OwnerID` (`OwnerID`),
  CONSTRAINT `pet_ibfk_1` FOREIGN KEY (`OwnerID`) REFERENCES `client` (`UserID`),
  CONSTRAINT `pet_chk_1` CHECK ((`Age` >= 0))
) ENGINE=InnoDB AUTO_INCREMENT=11 DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_0900_ai_ci;
/*!40101 SET character_set_client = @saved_cs_client */;

--
-- Dumping data for table `pet`
--

LOCK TABLES `pet` WRITE;
/*!40000 ALTER TABLE `pet` DISABLE KEYS */;
INSERT INTO `pet` VALUES (1,1,'Biscuit','Dog','Golden Retriever',4,'Male','Golden','None','Tennis ball','Allergic to chicken','lorem_ipsum_jpg'),(2,1,'Luna','Cat','Domestic Shorthair',2,'Female','Gray','White paws','Feather wand',NULL,'lorem_ipsum_jpg'),(3,2,'Rocky','Dog','German Shepherd',6,'Male','Black and tan','Saddle pattern','Rope toy','Hip issues, avoid stairs','lorem_ipsum_jpg'),(4,3,'Mochi','Dog','Shiba Inu',3,'Female','Red','Cream chest','Squeaky duck','Escape artist, check gates','lorem_ipsum_jpg'),(5,4,'Max','Dog','Labrador Retriever',5,'Male','Black','None','Frisbee',NULL,'lorem_ipsum_jpg'),(6,5,'Coco','Dog','Toy Poodle',8,'Female','Apricot','None','Plush bunny','Heart murmur, no hard exercise','lorem_ipsum_jpg'),(7,6,'Oliver','Cat','Maine Coon',5,'Male','Brown tabby','Striped tail','Catnip mouse',NULL,'lorem_ipsum_jpg'),(8,7,'Bella','Dog','Beagle',2,'Female','Tricolor','White tail tip','Kong','Eats anything, watch trash','lorem_ipsum_jpg'),(9,8,'Pepper','Dog','Border Collie',1,'Female','Black and white','White blaze','Ball launcher',NULL,'lorem_ipsum_jpg'),(10,9,'Simba','Cat','Orange Tabby',7,'Male','Orange','Striped','Laser pointer','Diabetic, insulin at 8am','lorem_ipsum_jpg');
/*!40000 ALTER TABLE `pet` ENABLE KEYS */;
UNLOCK TABLES;

--
-- Table structure for table `review`
--

DROP TABLE IF EXISTS `review`;
/*!40101 SET @saved_cs_client     = @@character_set_client */;
/*!50503 SET character_set_client = utf8mb4 */;
CREATE TABLE `review` (
  `ReviewID` int NOT NULL AUTO_INCREMENT,
  `BookingID` int NOT NULL,
  `ClientID` int NOT NULL,
  `Rating` int NOT NULL,
  `Comment` varchar(500) DEFAULT NULL,
  `TipAmount` decimal(8,2) DEFAULT '0.00',
  `ReviewDate` date NOT NULL,
  PRIMARY KEY (`ReviewID`),
  UNIQUE KEY `BookingID` (`BookingID`),
  KEY `BookingClient` (`BookingID`,`ClientID`),
  CONSTRAINT `review_ibfk_1` FOREIGN KEY (`BookingID`) REFERENCES `booking` (`BookingID`),
  CONSTRAINT `review_ibfk_2` FOREIGN KEY (`BookingID`,`ClientID`) REFERENCES `booking` (`BookingID`,`ClientID`),
  CONSTRAINT `review_chk_1` CHECK ((`Rating` between 1 and 5)),
  CONSTRAINT `review_chk_2` CHECK ((`TipAmount` >= 0))
) ENGINE=InnoDB AUTO_INCREMENT=4 DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_0900_ai_ci;
/*!40101 SET character_set_client = @saved_cs_client */;

--
-- Dumping data for table `review`
--

LOCK TABLES `review` WRITE;
/*!40000 ALTER TABLE `review` DISABLE KEYS */;
INSERT INTO `review` VALUES (1,1,1,5,'Biscuit came home happy and tired. Great photo updates.',15.00,'2026-08-04'),(2,2,2,4,'Good walk, arrived 10 minutes late.',5.00,'2026-08-06'),(3,3,3,5,'Mochi loved the play group.',0.00,'2026-08-08');
/*!40000 ALTER TABLE `review` ENABLE KEYS */;
UNLOCK TABLES;

--
-- Table structure for table `service`
--

DROP TABLE IF EXISTS `service`;
/*!40101 SET @saved_cs_client     = @@character_set_client */;
/*!50503 SET character_set_client = utf8mb4 */;
CREATE TABLE `service` (
  `ServiceID` int NOT NULL AUTO_INCREMENT,
  `SitterID` int NOT NULL,
  `ServiceName` varchar(100) NOT NULL,
  `Category` enum('WALKING','BOARDING','DAYCARE','HOUSE_SITTING') NOT NULL,
  `Description` varchar(255) DEFAULT NULL,
  `Price` decimal(8,2) NOT NULL,
  `DurationMinutes` int NOT NULL,
  `Capacity` int NOT NULL,
  `AvailabilityStatus` enum('AVAILABLE','UNAVAILABLE') NOT NULL DEFAULT 'AVAILABLE',
  PRIMARY KEY (`ServiceID`),
  KEY `SitterID` (`SitterID`),
  CONSTRAINT `service_ibfk_1` FOREIGN KEY (`SitterID`) REFERENCES `sitter` (`UserID`),
  CONSTRAINT `service_chk_1` CHECK ((`Price` >= 0)),
  CONSTRAINT `service_chk_2` CHECK ((`DurationMinutes` > 0)),
  CONSTRAINT `service_chk_3` CHECK ((`Capacity` > 0))
) ENGINE=InnoDB AUTO_INCREMENT=11 DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_0900_ai_ci;
/*!40101 SET character_set_client = @saved_cs_client */;

--
-- Dumping data for table `service`
--

LOCK TABLES `service` WRITE;
/*!40000 ALTER TABLE `service` DISABLE KEYS */;
INSERT INTO `service` VALUES (1,11,'Dog Walk (30 minutes)','WALKING','A 30-minute neighborhood walk with your dog.',25.00,30,3,'AVAILABLE'),(2,11,'Dog Boarding (overnight)','BOARDING','Your pet stays overnight in the sitter''s home, up to 24 hours.',65.00,1440,4,'AVAILABLE'),(3,11,'Dog Walk (60 minutes)','WALKING','A one-hour neighborhood walk for dogs that need extra exercise.',40.00,60,2,'AVAILABLE'),(4,11,'House Sitting (overnight)','HOUSE_SITTING','The sitter stays overnight in your home with your pet, up to 24 hours.',90.00,1440,1,'AVAILABLE'),(5,11,'Dog Walk (30 minutes)','WALKING','A 30-minute neighborhood walk with your dog.',20.00,30,5,'UNAVAILABLE'),(6,11,'Dog Boarding (overnight)','BOARDING','Your pet stays overnight in the sitter''s home, up to 24 hours.',70.00,1440,3,'AVAILABLE'),(7,11,'Dog Daycare (full day)','DAYCARE','Daytime care at the sitter''s home, typically 8am to 5pm.',45.00,540,6,'AVAILABLE'),(8,11,'House Sitting (overnight)','HOUSE_SITTING','The sitter stays overnight in your home with your pet, up to 24 hours.',90.00,1440,1,'AVAILABLE'),(9,11,'Dog Walk (60 minutes)','WALKING','A one-hour neighborhood walk for dogs that need extra exercise.',55.00,60,4,'AVAILABLE'),(10,11,'Dog Daycare (full day)','DAYCARE','Daytime care at the sitter''s home, typically 8am to 5pm.',28.00,540,8,'AVAILABLE');
/*!40000 ALTER TABLE `service` ENABLE KEYS */;
UNLOCK TABLES;

--
-- Table structure for table `sitter`
--

DROP TABLE IF EXISTS `sitter`;
/*!40101 SET @saved_cs_client     = @@character_set_client */;
/*!50503 SET character_set_client = utf8mb4 */;
CREATE TABLE `sitter` (
  `UserID` int NOT NULL,
  `BusinessName` varchar(100) NOT NULL,
  `Bio` varchar(500) DEFAULT NULL,
  `ServiceArea` varchar(100) DEFAULT NULL,
  PRIMARY KEY (`UserID`),
  CONSTRAINT `sitter_ibfk_1` FOREIGN KEY (`UserID`) REFERENCES `user` (`UserID`)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_0900_ai_ci;
/*!40101 SET character_set_client = @saved_cs_client */;

--
-- Dumping data for table `sitter`
--

LOCK TABLES `sitter` WRITE;
/*!40000 ALTER TABLE `sitter` DISABLE KEYS */;
INSERT INTO `sitter` VALUES (11,'Pawsitive Care','Certified pet first-aid sitter with 8 years of boarding experience.','San Jose');
/*!40000 ALTER TABLE `sitter` ENABLE KEYS */;
UNLOCK TABLES;

--
-- Table structure for table `user`
--

DROP TABLE IF EXISTS `user`;
/*!40101 SET @saved_cs_client     = @@character_set_client */;
/*!50503 SET character_set_client = utf8mb4 */;
CREATE TABLE `user` (
  `UserID` int NOT NULL AUTO_INCREMENT,
  `Email` varchar(100) NOT NULL,
  `PasswordHash` varchar(255) NOT NULL,
  `FullName` varchar(100) NOT NULL,
  `Phone` varchar(20) DEFAULT NULL,
  `AccountStatus` enum('ACTIVE','SUSPENDED') NOT NULL DEFAULT 'ACTIVE',
  `CreatedAt` datetime NOT NULL DEFAULT CURRENT_TIMESTAMP,
  PRIMARY KEY (`UserID`),
  UNIQUE KEY `Email` (`Email`)
) ENGINE=InnoDB AUTO_INCREMENT=12 DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_0900_ai_ci;
/*!40101 SET character_set_client = @saved_cs_client */;

--
-- Dumping data for table `user`
--

LOCK TABLES `user` WRITE;
/*!40000 ALTER TABLE `user` DISABLE KEYS */;
INSERT INTO `user` VALUES (1,'emily.carter@gmail.com','5v8RZagpiiM6mP2HvysnVQ==:ABTtnQgE8jnOuWeoIeGOZ01lyFx7kjCoHsL7bopTBq0=','Emily Carter','650-555-9042','ACTIVE','2026-06-02 10:15:00'),(2,'marcus.nguyen@gmail.com','2689649291080fafab120eaf697e844eea7df8e47a55015978adcb63a3c2dd2d','Marcus Nguyen','408-565-3631','ACTIVE','2026-06-05 14:20:00'),(3,'priya.raman@yahoo.com','f37b7cb06f73adcead6011b14c1147245bc7153bfd95a3efe3c2f2011e8e009f','Priya Raman','408-755-1486','ACTIVE','2026-06-08 09:05:00'),(4,'daniel.ortiz@outlook.com','7d48be451fb7ba187c09811a281bf81102816e85d112f95000bc06ed4701ff90','Daniel Ortiz','669-555-6678','ACTIVE','2026-06-11 18:40:00'),(5,'sophie.chen@gmail.com','4faa8f9feecfc1762ed09a148b31636b2c3646eebe5b827152dc52cae8ad75f8','Sophie Chen','408-555-6204','ACTIVE','2026-06-15 11:30:00'),(6,'james.whitaker@gmail.com','a217fbb7f6896a09b41d715298b60e066a7b746c6adc85556498ca61c76f2771','James Whitaker','408-905-2483','ACTIVE','2026-06-20 16:45:00'),(7,'aisha.mohammed@gmail.com','267047bc57015388e0f5cb23d6c91975bddbef017da5080e57d8813c82d2e09c','Aisha Mohammed','408-533-4673','ACTIVE','2026-06-24 08:10:00'),(8,'kevin.park@icloud.com','4058686b68c702ae7bb8b73b15d87a52ad1247a6e295450f94bd67a799d06d8c','Kevin Park','650-505-2731','ACTIVE','2026-07-01 12:00:00'),(9,'laura.gomez@gmail.com','2241cea3095c04d6f3fe6913609c88926b1eec248be188d4008a6215fbfe3900','Laura Gomez','408-505-2804','ACTIVE','2026-07-06 19:25:00'),(10,'ryan.patel@gmail.com','404f65f8cbd4a1386493618bf3a0c55a617f812ccbe25a1b83a718ac09d5aced','Ryan Patel','650-545-7420','SUSPENDED','2026-07-10 13:50:00'),(11,'maria@pawsitivecare.com','SchEB0VnOGuRvx9Mmwgx9Q==:UZm5+fPC1+TIltvIHl9ZtH17WewueTe29DAlo7KAMqQ=','Maria Lopez','669-595-7229','ACTIVE','2026-05-01 09:12:00');
/*!40000 ALTER TABLE `user` ENABLE KEYS */;
UNLOCK TABLES;

-- One shared arrival/departure request is accepted once by the other party.
DROP TABLE IF EXISTS `care_schedule`;
CREATE TABLE `care_schedule` (
  `ScheduleID` int NOT NULL AUTO_INCREMENT,
  `BookingID` int NOT NULL,
  `PetID` int NOT NULL,
  `DropOffTime` datetime NOT NULL,
  `PickUpTime` datetime NOT NULL,
  `ProposedBy` int NOT NULL,
  `Status` enum('PENDING','ACCEPTED','DECLINED') NOT NULL DEFAULT 'PENDING',
  `RespondedBy` int DEFAULT NULL,
  `RespondedAt` datetime DEFAULT NULL,
  PRIMARY KEY (`ScheduleID`),
  UNIQUE KEY `care_schedule_booking_pet` (`BookingID`,`PetID`),
  CONSTRAINT `care_schedule_booking_pet_fk` FOREIGN KEY (`BookingID`,`PetID`) REFERENCES `booking_pet` (`BookingID`,`PetID`),
  CONSTRAINT `care_schedule_proposer_fk` FOREIGN KEY (`ProposedBy`) REFERENCES `user` (`UserID`),
  CONSTRAINT `care_schedule_responder_fk` FOREIGN KEY (`RespondedBy`) REFERENCES `user` (`UserID`)
) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_0900_ai_ci;

INSERT INTO `care_schedule` (`BookingID`,`PetID`,`DropOffTime`,`PickUpTime`,`ProposedBy`,`Status`)
SELECT d.BookingID,d.PetID,d.EventTime,p.EventTime,b.SitterID,'ACCEPTED'
FROM care_event d JOIN care_event p ON p.BookingID=d.BookingID AND p.PetID=d.PetID AND p.EventType='PICK_UP'
JOIN booking b ON b.BookingID=d.BookingID WHERE d.EventType='DROP_OFF';

--
-- Dumping routines for database 'petcare_manager'
--
SET @@SESSION.SQL_LOG_BIN = @MYSQLDUMP_TEMP_LOG_BIN;
/*!40103 SET TIME_ZONE=@OLD_TIME_ZONE */;

/*!40101 SET SQL_MODE=@OLD_SQL_MODE */;
/*!40014 SET FOREIGN_KEY_CHECKS=@OLD_FOREIGN_KEY_CHECKS */;
/*!40014 SET UNIQUE_CHECKS=@OLD_UNIQUE_CHECKS */;
/*!40101 SET CHARACTER_SET_CLIENT=@OLD_CHARACTER_SET_CLIENT */;
/*!40101 SET CHARACTER_SET_RESULTS=@OLD_CHARACTER_SET_RESULTS */;
/*!40101 SET COLLATION_CONNECTION=@OLD_COLLATION_CONNECTION */;
/*!40111 SET SQL_NOTES=@OLD_SQL_NOTES */;

-- Dump completed on 2026-09-30 15:03:31
