<%@ page contentType="text/html; charset=UTF-8" pageEncoding="UTF-8" %>
<%@ include file="/WEB-INF/jspf/db.jspf" %>
<%!
    private static final String[] ADDRESS_TYPES = {"HOME", "OTHER"};

    // Which statuses a booking can move to next. Completed, cancelled, and declined are final.
    private String[] nextStatuses(String current) {
        if ("REQUESTED".equals(current)) return new String[]{"CONFIRMED", "DECLINED", "CANCELLED"};
        if ("CONFIRMED".equals(current)) return new String[]{"IN_PROGRESS", "COMPLETED", "CANCELLED"};
        if ("IN_PROGRESS".equals(current)) return new String[]{"COMPLETED", "CANCELLED"};
        return new String[0];
    }

    // The sentence the client sees when the sitter changes a booking
    private String updateText(String status) {
        if ("CONFIRMED".equals(status)) return "The sitter confirmed this booking.";
        if ("DECLINED".equals(status)) return "The sitter declined this booking.";
        if ("CANCELLED".equals(status)) return "The sitter cancelled this booking.";
        if ("IN_PROGRESS".equals(status)) return "Care has started.";
        if ("COMPLETED".equals(status)) return "This booking is completed.";
        return "The booking status changed.";
    }

    // "2026-11-14 09:00:00.0" becomes "2026-11-14T09:00" for a date and time box
    private String localInput(String dbDate) {
        if (dbDate == null) return "";
        String t = dbDate.trim().replace(' ', 'T');
        return t.length() >= 16 ? t.substring(0, 16) : t;
    }

    // Clients can cancel a confirmed booking until this many hours before it starts
    private static final int CANCEL_HOURS = 24;

    private String keep(jakarta.servlet.http.HttpServletRequest r, boolean on, String name) {
        return on ? esc(r.getParameter(name)) : "";
    }

    private String auditAction(String status) {
        if ("CONFIRMED".equals(status)) return "CONFIRM_BOOKING";
        if ("DECLINED".equals(status)) return "DECLINE_BOOKING";
        if ("CANCELLED".equals(status)) return "CANCEL_BOOKING";
        return "UPDATE_BOOKING";
    }
%>
<%
    if (!isLoggedIn(session)) { response.sendRedirect("index.jsp"); return; }
    int userId = (Integer) session.getAttribute("userId");
    boolean sitterUser = isSitter(session);
    String message = null, error = null;
    boolean createFailed = false;

    if ("POST".equalsIgnoreCase(request.getMethod())) {
        String action = request.getParameter("action");
        int bookingId = intParam(request.getParameter("bookingId"), 0);
        Connection conn = null;
        try {
            conn = openConnection(application);
            if ("status".equals(action) && sitterUser) {
                String status = pick(request.getParameter("status"), BOOKING_STATUSES);
                String reason = text(request.getParameter("reason"));
                if (status == null) throw new Exception("Please pick a valid status.");
                if (reason != null && reason.length() > 120) throw new Exception("The reason can be at most 120 characters.");
                if (("CANCELLED".equals(status) || "DECLINED".equals(status)) && (reason == null || reason.length() < 3))
                    throw new Exception("Please give a reason for cancelling or declining (at least 3 characters).");
                String current = null;
                try (PreparedStatement ps = conn.prepareStatement("SELECT Status FROM Booking WHERE BookingID=? AND SitterID=?")) {
                    ps.setInt(1, bookingId); ps.setInt(2, userId);
                    try (ResultSet r = ps.executeQuery()) { if (r.next()) current = r.getString(1); }
                }
                if (current == null) throw new Exception("That booking was not found.");
                if (!Arrays.asList(nextStatuses(current)).contains(status))
                    throw new Exception("A " + label(current).toLowerCase() + " booking can't be changed to " + label(status).toLowerCase() + ".");
                try (PreparedStatement ps = conn.prepareStatement("UPDATE Booking SET Status=? WHERE BookingID=? AND SitterID=? AND Status=?")) {
                    ps.setString(1, status); ps.setInt(2, bookingId); ps.setInt(3, userId); ps.setString(4, current);
                    if (ps.executeUpdate() == 0) throw new Exception("That booking was just changed. Please try again.");
                }
                audit(conn, userId, auditAction(status),
                      "Booking " + bookingId + ": " + updateText(status) + (reason == null ? "" : " Reason: " + reason));
                message = "Booking #" + bookingId + " is now " + label(status).toLowerCase() + ". The client will see this update.";
            } else if ("reschedule".equals(action) && sitterUser) {
                java.time.LocalDateTime start = parseLocal(request.getParameter("startTime"));
                java.time.LocalDateTime end = parseLocal(request.getParameter("endTime"));
                String reason = text(request.getParameter("reason"));
                if (start == null || end == null) throw new Exception("Please enter a new start and end time.");
                if (!end.isAfter(start)) throw new Exception("The end time must be after the start time.");
                if (start.isBefore(java.time.LocalDateTime.now().minusMinutes(BOOKING_START_GRACE_MINUTES)))
                    throw new Exception("The new start time is too far in the past. Start times within " + BOOKING_START_GRACE_MINUTES + " minutes of now are allowed.");
                if (reason != null && reason.length() > 120) throw new Exception("The reason can be at most 120 characters.");
                String current = null;
                try (PreparedStatement ps = conn.prepareStatement("SELECT Status FROM Booking WHERE BookingID=? AND SitterID=?")) {
                    ps.setInt(1, bookingId); ps.setInt(2, userId);
                    try (ResultSet r = ps.executeQuery()) { if (r.next()) current = r.getString(1); }
                }
                if (current == null) throw new Exception("That booking was not found.");
                if (!"REQUESTED".equals(current) && !"CONFIRMED".equals(current))
                    throw new Exception("Only requested or confirmed bookings can be rescheduled.");
                // The new time must still fit every service's capacity and every pet's other bookings
                List<Integer> svcIds = new ArrayList<>(), svcCaps = new ArrayList<>(), svcMinutes = new ArrayList<>();
                List<String> svcNames = new ArrayList<>(), svcCats = new ArrayList<>();
                try (PreparedStatement ps = conn.prepareStatement(
                 "SELECT sv.ServiceID, sv.ServiceName, sv.Capacity, sv.Category, sv.DurationMinutes FROM booking_service bs JOIN Service sv ON sv.ServiceID=bs.ServiceID WHERE bs.BookingID=?")) {
                    ps.setInt(1, bookingId);
                    try (ResultSet r = ps.executeQuery()) {
                        while (r.next()) {
                            svcIds.add(r.getInt(1)); svcNames.add(r.getString(2)); svcCaps.add(r.getInt(3));
                            svcMinutes.add(r.getInt(5)); svcCats.add(effectiveCategory(r.getString(4), r.getInt(5)));
                        }
                    }
                }
                String ruleError = checkBookingRules(svcCats, svcMinutes, start, end);
                if (ruleError != null) throw new Exception(ruleError);
                for (int i = 0; i < svcIds.size(); i++) {
                    try (PreparedStatement ps = conn.prepareStatement(
                            "SELECT COUNT(*) FROM Booking b JOIN booking_service bs ON bs.BookingID=b.BookingID " +
                            "WHERE bs.ServiceID=? AND b.BookingID<>? AND b.Status IN ('REQUESTED','CONFIRMED','IN_PROGRESS') " +
                            "AND b.StartDateTime < ? AND b.EndDateTime > ?")) {
                        ps.setInt(1, svcIds.get(i)); ps.setInt(2, bookingId); ps.setObject(3, end); ps.setObject(4, start);
                        try (ResultSet r = ps.executeQuery()) {
                            r.next();
                            if (r.getInt(1) >= svcCaps.get(i)) throw new Exception(svcNames.get(i) + " is fully booked at the new time.");
                        }
                    }
                }
                try (PreparedStatement ps = conn.prepareStatement(
                        "SELECT p.PetName FROM Booking b JOIN booking_pet bp ON bp.BookingID=b.BookingID JOIN Pet p ON p.PetID=bp.PetID " +
                        "WHERE bp.PetID IN (SELECT PetID FROM booking_pet WHERE BookingID=?) AND b.BookingID<>? " +
                        "AND b.Status IN ('REQUESTED','CONFIRMED','IN_PROGRESS') AND b.StartDateTime < ? AND b.EndDateTime > ?")) {
                    ps.setInt(1, bookingId); ps.setInt(2, bookingId); ps.setObject(3, end); ps.setObject(4, start);
                    try (ResultSet r = ps.executeQuery()) { if (r.next()) throw new Exception(r.getString(1) + " already has a booking at the new time."); }
                }
                try (PreparedStatement ps = conn.prepareStatement("UPDATE Booking SET StartDateTime=?, EndDateTime=? WHERE BookingID=? AND SitterID=?")) {
                    ps.setObject(1, start); ps.setObject(2, end); ps.setInt(3, bookingId); ps.setInt(4, userId);
                    ps.executeUpdate();
                }
                audit(conn, userId, "RESCHEDULE_BOOKING",
                      "Booking " + bookingId + ": The sitter moved this booking to " + plainTime(start) + " until " + plainTime(end) + "."
                      + (reason == null ? "" : " Reason: " + reason));
                message = "Booking #" + bookingId + " was rescheduled. The client will see this update.";
            } else if ("cancel".equals(action) && !sitterUser) {
                try (PreparedStatement ps = conn.prepareStatement(
                        "UPDATE Booking SET Status='CANCELLED' WHERE BookingID=? AND ClientID=? AND " +
                        "(Status='REQUESTED' OR (Status='CONFIRMED' AND StartDateTime > DATE_ADD(NOW(), INTERVAL " + CANCEL_HOURS + " HOUR)))")) {
                    ps.setInt(1, bookingId); ps.setInt(2, userId);
                    if (ps.executeUpdate() == 0) throw new Exception("That booking can't be cancelled anymore. Confirmed bookings can be cancelled up to " + CANCEL_HOURS + " hours before they start, so please contact the sitter.");
                }
                audit(conn, userId, "CANCEL_BOOKING", "Client cancelled booking " + bookingId);
                message = "Booking #" + bookingId + " was cancelled.";
            } else if ("care".equals(action) && !sitterUser) {
                if (!accountActive(conn, userId)) throw new Exception("This account is suspended.");
                String st = null;
                try (PreparedStatement ps = conn.prepareStatement("SELECT Status FROM Booking WHERE BookingID=? AND ClientID=?")) {
                    ps.setInt(1, bookingId); ps.setInt(2, userId);
                    try (ResultSet r = ps.executeQuery()) { if (r.next()) st = r.getString(1); }
                }
                if (st == null) throw new Exception("That booking was not found.");
                if (!"REQUESTED".equals(st) && !"CONFIRMED".equals(st) && !"IN_PROGRESS".equals(st))
                    throw new Exception("Care instructions can only be changed while the booking is open.");
                List<Integer> bookedPets = new ArrayList<>();
                try (PreparedStatement ps = conn.prepareStatement("SELECT PetID FROM booking_pet WHERE BookingID=?")) {
                    ps.setInt(1, bookingId);
                    try (ResultSet r = ps.executeQuery()) { while (r.next()) bookedPets.add(r.getInt(1)); }
                }
                for (int petId : bookedPets) {
                    String f = text(request.getParameter("feeding_" + petId)), m = text(request.getParameter("medication_" + petId));
                    String b = text(request.getParameter("behavior_" + petId)), e2 = text(request.getParameter("emergency_" + petId));
                    for (String v : new String[]{f, m, b, e2})
                        if (v != null && v.length() > 255) throw new Exception("Each care note can be at most 255 characters.");
                    if (f == null && m == null && b == null && e2 == null) {
                        try (PreparedStatement ps = conn.prepareStatement("DELETE FROM care_instruction WHERE BookingID=? AND PetID=?")) {
                            ps.setInt(1, bookingId); ps.setInt(2, petId); ps.executeUpdate();
                        }
                    } else {
                        try (PreparedStatement ps = conn.prepareStatement(
                                "INSERT INTO care_instruction(BookingID,PetID,FeedingInstructions,MedicationNeeds,BehavioralNotes,EmergencyNotes) VALUES(?,?,?,?,?,?) " +
                                "ON DUPLICATE KEY UPDATE FeedingInstructions=VALUES(FeedingInstructions), MedicationNeeds=VALUES(MedicationNeeds), " +
                                "BehavioralNotes=VALUES(BehavioralNotes), EmergencyNotes=VALUES(EmergencyNotes)")) {
                            ps.setInt(1, bookingId); ps.setInt(2, petId); ps.setString(3, f);
                            ps.setString(4, m); ps.setString(5, b); ps.setString(6, e2);
                            ps.executeUpdate();
                        }
                    }
                }
                audit(conn, userId, "UPDATE_CARE", "Client updated care instructions for booking " + bookingId);
                message = "Care instructions for booking #" + bookingId + " were saved.";
            } else if ("create".equals(action) && !sitterUser) {
                createFailed = true;
                List<Integer> petIds = new ArrayList<>();
                String[] picked = request.getParameterValues("petId");
                if (picked != null) for (String p : picked) { int id = intParam(p, 0); if (id > 0 && !petIds.contains(id)) petIds.add(id); }
                if (petIds.isEmpty()) throw new Exception("Please pick at least one pet.");
                List<Integer> serviceIds = new ArrayList<>();
                String[] chosenServices = request.getParameterValues("serviceId");
                if (chosenServices != null) for (String sv : chosenServices) { int sid = intParam(sv, 0); if (sid > 0 && !serviceIds.contains(sid)) serviceIds.add(sid); }
                if (serviceIds.isEmpty()) throw new Exception("Please pick at least one service.");
                java.time.LocalDateTime start = parseLocal(request.getParameter("startTime"));
                java.time.LocalDateTime end = parseLocal(request.getParameter("endTime"));
                if (start == null || end == null) throw new Exception("Please enter a start and end time.");
                if (!end.isAfter(start)) throw new Exception("The end time must be after the start time.");
                if (start.isBefore(java.time.LocalDateTime.now().minusMinutes(BOOKING_START_GRACE_MINUTES)))
                    throw new Exception("The start time is too far in the past. Start times within " + BOOKING_START_GRACE_MINUTES + " minutes of now are allowed.");
                if (!accountActive(conn, userId)) throw new Exception("This account is suspended, so it can't request bookings.");
                for (int petId : petIds) {
                    try (PreparedStatement ps = conn.prepareStatement("SELECT 1 FROM Pet WHERE PetID=? AND OwnerID=?")) {
                        ps.setInt(1, petId); ps.setInt(2, userId);
                        try (ResultSet r = ps.executeQuery()) { if (!r.next()) throw new Exception("Please pick only your own pets."); }
                    }
                }
                int sitterId = 0; String serviceNames = "";
                List<java.math.BigDecimal> prices = new ArrayList<>();
                List<String> cats = new ArrayList<>();
                List<Integer> mins = new ArrayList<>();
                for (int serviceId : serviceIds) {
                    int serviceSitter, capacity; java.math.BigDecimal price; String serviceName; String category; int durationMinutes;
                    try (PreparedStatement ps = conn.prepareStatement(
                            "SELECT SitterID, Price, Capacity, ServiceName, Category, DurationMinutes FROM Service WHERE ServiceID=? AND AvailabilityStatus='AVAILABLE'")) {
                        ps.setInt(1, serviceId);
                        try (ResultSet r = ps.executeQuery()) {
                            if (!r.next()) throw new Exception("One of the services is not available.");
                            serviceSitter = r.getInt("SitterID"); price = r.getBigDecimal("Price");
                            capacity = r.getInt("Capacity"); serviceName = r.getString("ServiceName"); category = r.getString("Category"); durationMinutes = r.getInt("DurationMinutes");
                        }
                    }
                    if (price.signum() <= 0) throw new Exception(serviceName + " doesn't have a price yet, so it can't be booked.");
                    if (sitterId == 0) sitterId = serviceSitter;
                    else if (sitterId != serviceSitter) throw new Exception("Please pick services from one sitter at a time.");
                    prices.add(price);
                    cats.add(effectiveCategory(category, durationMinutes)); mins.add(durationMinutes);
                    serviceNames += (serviceNames.isEmpty() ? "" : ", ") + serviceName;
                    try (PreparedStatement ps = conn.prepareStatement(
                            "SELECT COUNT(*) FROM Booking b JOIN booking_service bs ON bs.BookingID=b.BookingID " +
                            "WHERE bs.ServiceID=? AND b.Status IN ('REQUESTED','CONFIRMED','IN_PROGRESS') AND b.StartDateTime < ? AND b.EndDateTime > ?")) {
                        ps.setInt(1, serviceId); ps.setObject(2, end); ps.setObject(3, start);
                        try (ResultSet r = ps.executeQuery()) { r.next(); if (r.getInt(1) >= capacity) throw new Exception(serviceName + " is fully booked at that time. Try another time."); }
                    }
                }
                // Service combination, duration and overnight rules (checked here, so they hold without JavaScript)
                String ruleError = checkBookingRules(cats, mins, start, end);
                if (ruleError != null) throw new Exception(ruleError);
                if (isOvernight(cats.get(0))) {
                    int periods = started24HourPeriods(start, end);
                    prices.set(0, prices.get(0).multiply(java.math.BigDecimal.valueOf(periods)));
                }
                for (int petId : petIds) {
                    try (PreparedStatement ps = conn.prepareStatement(
                            "SELECT p.PetName FROM Booking b JOIN booking_pet bp ON bp.BookingID=b.BookingID JOIN Pet p ON p.PetID=bp.PetID " +
                            "WHERE bp.PetID=? AND b.Status IN ('REQUESTED','CONFIRMED','IN_PROGRESS') AND b.StartDateTime < ? AND b.EndDateTime > ?")) {
                        ps.setInt(1, petId); ps.setObject(2, end); ps.setObject(3, start);
                        try (ResultSet r = ps.executeQuery()) { if (r.next()) throw new Exception(r.getString(1) + " already has a booking at that time."); }
                    }
                }
                // Where the service happens: Boarding and Daycare use the sitter's address and ignore any address the form sent
                int addressId;
                String locationText;
                if (atSitterAddress(cats.get(0))) {
                    String[] loc = sitterLocation(conn, sitterId);
                    if (loc == null) throw new Exception("The sitter has not saved a business address yet, so " + categoryLabel(cats.get(0)) + " can't be booked right now.");
                    addressId = Integer.parseInt(loc[0]);
                    locationText = "Sitter's address: " + addressText(loc[1], loc[2], loc[3], loc[4]);
                } else {
                    conn.setAutoCommit(false);
                    String addressChoice = request.getParameter("addressId");
                    if ("new".equals(addressChoice) || addressChoice == null) {
                        String street = text(request.getParameter("street")), city = text(request.getParameter("city"));
                        String state = text(request.getParameter("state")), zip = text(request.getParameter("zip"));
                        if (street == null || city == null || state == null || zip == null)
                            throw new Exception("Please fill in the street, city, state, and zip code for the new address.");
                        if (!state.matches("[A-Za-z]{2}")) throw new Exception("State must be 2 letters, like CA.");
                        String type = pick(request.getParameter("addressType"), ADDRESS_TYPES);
                        try (PreparedStatement ps = conn.prepareStatement(
                                "INSERT INTO Address(UserID,Street,City,State,ZipCode,AddressType) VALUES(?,?,?,?,?,?)", Statement.RETURN_GENERATED_KEYS)) {
                            ps.setInt(1, userId); ps.setString(2, street); ps.setString(3, city);
                            ps.setString(4, state.toUpperCase()); ps.setString(5, zip); ps.setString(6, type == null ? "HOME" : type);
                            ps.executeUpdate();
                            try (ResultSet keys = ps.getGeneratedKeys()) { keys.next(); addressId = keys.getInt(1); }
                        }
                        locationText = "Your address: " + addressText(street, city, state.toUpperCase(), zip);
                    } else {
                        addressId = intParam(addressChoice, 0);
                        try (PreparedStatement ps = conn.prepareStatement("SELECT Street, City, State, ZipCode FROM Address WHERE AddressID=? AND UserID=?")) {
                            ps.setInt(1, addressId); ps.setInt(2, userId);
                            try (ResultSet r = ps.executeQuery()) {
                                if (!r.next()) throw new Exception("Please pick one of your own addresses.");
                                locationText = "Your address: " + addressText(r.getString(1), r.getString(2), r.getString(3), r.getString(4));
                            }
                        }
                    }
                }
                if (conn.getAutoCommit()) conn.setAutoCommit(false);
                int newId;
                try (PreparedStatement ps = conn.prepareStatement(
                        "INSERT INTO Booking(ClientID,SitterID,AddressID,StartDateTime,EndDateTime,Status) VALUES(?,?,?,?,?,'REQUESTED')",
                        Statement.RETURN_GENERATED_KEYS)) {
                    ps.setInt(1, userId); ps.setInt(2, sitterId); ps.setInt(3, addressId);
                    ps.setObject(4, start); ps.setObject(5, end);
                    ps.executeUpdate();
                    try (ResultSet keys = ps.getGeneratedKeys()) { keys.next(); newId = keys.getInt(1); }
                }
                try (PreparedStatement ps = conn.prepareStatement("INSERT INTO booking_pet(BookingID,PetID) VALUES(?,?)")) {
                    for (int petId : petIds) { ps.setInt(1, newId); ps.setInt(2, petId); ps.executeUpdate(); }
                }
                try (PreparedStatement ps = conn.prepareStatement("INSERT INTO booking_service(BookingID,ServiceID,PriceAtBooking) VALUES(?,?,?)")) {
                    for (int i = 0; i < serviceIds.size(); i++) { ps.setInt(1, newId); ps.setInt(2, serviceIds.get(i)); ps.setBigDecimal(3, prices.get(i)); ps.executeUpdate(); }
                }
                String feeding = text(request.getParameter("feeding")), medication = text(request.getParameter("medication"));
                String behavior = text(request.getParameter("behavior")), emergency = text(request.getParameter("emergency"));
                if (feeding != null || medication != null || behavior != null || emergency != null) {
                    try (PreparedStatement ps = conn.prepareStatement(
                            "INSERT INTO care_instruction(BookingID,PetID,FeedingInstructions,MedicationNeeds,BehavioralNotes,EmergencyNotes) VALUES(?,?,?,?,?,?)")) {
                        for (int petId : petIds) {
                            ps.setInt(1, newId); ps.setInt(2, petId); ps.setString(3, feeding);
                            ps.setString(4, medication); ps.setString(5, behavior); ps.setString(6, emergency);
                            ps.executeUpdate();
                        }
                    }
                }
                audit(conn, userId, "CREATE_BOOKING", "Requested booking " + newId + " for " + serviceNames);
                conn.commit();
                conn.setAutoCommit(true);
                createFailed = false;
                message = "Booking #" + newId + " was requested. The sitter will confirm it. Location: " + locationText + ".";
            }
        } catch (Exception e) {
            error = e.getMessage();
            try { if (conn != null && !conn.getAutoCommit()) conn.rollback(); } catch (Exception ignored) { }
        } finally {
            try { if (conn != null) conn.close(); } catch (Exception ignored) { }
        }
    }
    int preselectService = intParam(request.getParameter("serviceId"), 0);

    // Updates the sitter made to a booking (confirmed, declined, cancelled, rescheduled, ...), newest first
    Map<Integer, String> latestNote = new HashMap<>();
    List<String[]> updates = new ArrayList<>();
    try (Connection c = openConnection(application);
         PreparedStatement p = c.prepareStatement(
            "SELECT b.BookingID, a.Description, a.ActionTime FROM audit_log a " +
            "JOIN Booking b ON a.Description LIKE CONCAT('Booking ', b.BookingID, ': %') AND a.UserID=b.SitterID " +
            "WHERE a.Action IN ('CONFIRM_BOOKING','DECLINE_BOOKING','CANCEL_BOOKING','UPDATE_BOOKING','RESCHEDULE_BOOKING') AND " +
            (sitterUser ? "b.SitterID=?" : "b.ClientID=?") + " ORDER BY a.LogID DESC")) {
        p.setInt(1, userId);
        try (ResultSet r = p.executeQuery()) {
            while (r.next()) {
                int noteBooking = r.getInt(1);
                String desc = r.getString(2);
                String noteText = desc.substring(desc.indexOf(": ") + 2);
                if (!latestNote.containsKey(noteBooking)) latestNote.put(noteBooking, noteText);
                if (updates.size() < 6) updates.add(new String[]{ String.valueOf(noteBooking), noteText, r.getString(3) });
            }
        }
    } catch (Exception ignored) { }
%>
<!DOCTYPE html>
<html lang="en">
<head><%@ include file="/WEB-INF/jspf/head.jspf" %><title>Bookings | PetCare</title></head>
<body>
<%@ include file="/WEB-INF/jspf/sound.jspf" %>
<div class="shell">
<%@ include file="/WEB-INF/jspf/sidebar.jspf" %>
<main class="main">
  <p class="crumb"><a href="dashboard.jsp">Dashboard</a></p>
  <h1><%= sitterUser ? "Manage bookings" : "My bookings" %></h1>
  <% if (message != null) { %><p class="notice"><%= esc(message) %></p><% } %>
  <% if (error != null) { %><p class="notice notice-error"><%= esc(error) %></p><% } %>

<% if (!sitterUser && !updates.isEmpty()) { %>
  <section class="panel">
    <h2>Updates from your sitter</h2>
    <ul>
      <% for (String[] u : updates) { %>
      <li><strong>Booking #<%= esc(u[0]) %></strong> · <%= dt(u[2]) %><br><%= esc(u[1]) %></li>
      <% } %>
    </ul>
  </section>
<% } %>
<% if (!sitterUser) {
     List<String[]> myPets = new ArrayList<>(), services = new ArrayList<>(), addresses = new ArrayList<>();
     String[] sitterLoc = null;
     try (Connection c = openConnection(application)) {
         try (PreparedStatement p = c.prepareStatement("SELECT PetID, PetName, Species FROM Pet WHERE OwnerID=? ORDER BY PetName")) {
             p.setInt(1, userId);
             try (ResultSet r = p.executeQuery()) { while (r.next()) myPets.add(new String[]{r.getString(1), r.getString(2), r.getString(3)}); }
         }
         try (PreparedStatement p = c.prepareStatement(
                 "SELECT sv.ServiceID, sv.ServiceName, sv.Category, sv.DurationMinutes, sv.Description, st.BusinessName, sv.Price, sv.SitterID FROM Service sv JOIN Sitter st ON st.UserID=sv.SitterID " +
                 "WHERE sv.AvailabilityStatus='AVAILABLE' AND sv.Price>0 AND sv.SitterID=(SELECT MIN(UserID) FROM Sitter) ORDER BY sv.Category, sv.DurationMinutes");
              ResultSet r = p.executeQuery()) {
                while (r.next()) services.add(new String[]{r.getString(1), r.getString(2), r.getString(3), String.valueOf(r.getInt(4)), r.getString(5), r.getString(6), String.format("%.2f", r.getDouble(7)), effectiveCategory(r.getString(3), r.getInt(4))});
         }
         try (PreparedStatement p = c.prepareStatement("SELECT MIN(UserID) FROM Sitter"); ResultSet r = p.executeQuery()) {
             if (r.next() && r.getInt(1) > 0) sitterLoc = sitterLocation(c, r.getInt(1));
         }
         try (PreparedStatement p = c.prepareStatement("SELECT AddressID, Street, City, AddressType FROM Address WHERE UserID=? ORDER BY AddressID")) {
             p.setInt(1, userId);
             try (ResultSet r = p.executeQuery()) { while (r.next()) addresses.add(new String[]{r.getString(1), r.getString(2), r.getString(3), r.getString(4)}); }
         }
     } catch (Exception e) { %><p class="notice notice-error"><%= esc(e.getMessage()) %></p><% }
     List<String> keptServices = createFailed && request.getParameterValues("serviceId") != null
         ? Arrays.asList(request.getParameterValues("serviceId"))
         : (preselectService > 0 ? Arrays.asList(String.valueOf(preselectService)) : new ArrayList<String>());
     List<String> keptPets = createFailed && request.getParameterValues("petId") != null ? Arrays.asList(request.getParameterValues("petId")) : new ArrayList<String>();
     String keptAddress = createFailed ? request.getParameter("addressId") : null;
%>
  <section class="panel" id="request">
    <h2>Request a booking</h2>
  <% if (myPets.isEmpty()) { %>
    <p>You need to add a pet before you can book. <a href="pets.jsp">Add a pet</a></p>
  <% } else { %>
    <form method="post" action="bookings.jsp" class="form-grid">
      <input type="hidden" name="action" value="create">

      <fieldset class="wide">
        <legend>Which pets?</legend>
        <div class="checks">
        <% for (String[] p : myPets) { %>
          <label class="check"><input type="checkbox" name="petId" value="<%= p[0] %>" <%= keptPets.contains(p[0]) || myPets.size() == 1 ? "checked" : "" %>> <%= esc(p[1]) %> <span class="muted">(<%= esc(p[2]) %>)</span></label>
        <% } %>
        </div>
      </fieldset>

      <fieldset class="wide">
        <legend>Which services?</legend>
        <div class="checks">
        <% for (String[] sv : services) { %>
          <label class="check"><input type="checkbox" name="serviceId" value="<%= sv[0] %>" data-price="<%= sv[6] %>" data-minutes="<%= sv[3] %>" data-category="<%= esc(sv[7]) %>" data-sitter-address="<%= atSitterAddress(sv[7]) ? "1" : "0" %>" <%= keptServices.contains(sv[0]) ? "checked" : "" %>> <%= esc(sv[1]) %> <span class="muted">· $<%= sv[6] %> · <%= atSitterAddress(sv[7]) ? "at the sitter's address" : "at your address" %></span><br><span class="muted"><%= esc(sv[4]) %></span></label>
        <% } %>
        </div>
        <p class="hint">Dog Walk and Drop-In Visit can be combined (one of each); the 30- and 60-minute options of the same service can't. Daycare, Boarding and House Sitting are booked on their own. Overnight services are charged per started 24-hour period. <strong id="estimate">Estimated price: $0.00</strong></p>
        <p class="hint" id="timeHint"></p>
      </fieldset>
      <label>Start <input name="startTime" type="datetime-local" value="<%= keep(request, createFailed, "startTime") %>" required></label>
      <label>End <input name="endTime" type="datetime-local" value="<%= keep(request, createFailed, "endTime") %>" required></label>

      <fieldset class="wide">
        <legend>Where will the service happen?</legend>
        <div id="sitterLocation">
          <p><strong>Boarding and Daycare happen at the sitter's address:</strong>
            <%= sitterLoc == null ? "not available yet (the sitter has not saved an address)" : esc(addressText(sitterLoc[1], sitterLoc[2], sitterLoc[3], sitterLoc[4])) %></p>
          <p class="hint">You don't need to pick an address for these services.</p>
        </div>
        <div id="ownerLocation">
        <label>Your address (used for Dog Walk, Drop-In Visit and House Sitting)
          <select name="addressId">
            <% for (String[] a : addresses) { %>
              <option value="<%= a[0] %>" <%= a[0].equals(keptAddress) ? "selected" : "" %>><%= esc(a[1]) %>, <%= esc(a[2]) %> (<%= esc(label(a[3])) %>)</option>
            <% } %>
            <option value="new" <%= addresses.isEmpty() || "new".equals(keptAddress) ? "selected" : "" %>>Add a new address (fill in below)</option>
          </select>
        </label>
        <p class="hint">Only fill these in if you picked "Add a new address". They are ignored for Boarding and Daycare.</p>
        <div class="form-grid">
          <label class="wide">Street <input name="street" maxlength="150" value="<%= keep(request, createFailed, "street") %>"></label>
          <label>City <input name="city" maxlength="60" value="<%= keep(request, createFailed, "city") %>"></label>
          <label>State <input name="state" maxlength="2" placeholder="CA" value="<%= keep(request, createFailed, "state") %>"></label>
          <label>Zip code <input name="zip" maxlength="10" value="<%= keep(request, createFailed, "zip") %>"></label>
          <label>Address type <select name="addressType"><%= options(ADDRESS_TYPES, createFailed ? request.getParameter("addressType") : "HOME") %></select></label>
        </div>
        </div>
      </fieldset>

      <fieldset class="wide">
        <legend>Care instructions <span class="muted">(optional, saved for each pet you picked)</span></legend>
        <div class="form-grid">
          <label>Feeding <textarea name="feeding" maxlength="255"><%= keep(request, createFailed, "feeding") %></textarea></label>
          <label>Medication <textarea name="medication" maxlength="255"><%= keep(request, createFailed, "medication") %></textarea></label>
          <label>Behavior <textarea name="behavior" maxlength="255"><%= keep(request, createFailed, "behavior") %></textarea></label>
          <label>Emergency <textarea name="emergency" maxlength="255"><%= keep(request, createFailed, "emergency") %></textarea></label>
        </div>
      </fieldset>

      <div class="wide"><button class="btn btn-primary" type="submit">Request booking</button></div>
      <script>
        (function () {
          var boxes = Array.prototype.slice.call(document.querySelectorAll('input[name="serviceId"]'));
          var out = document.getElementById('estimate'), hint = document.getElementById('timeHint');
          var startBox = document.querySelector('input[name="startTime"]'), endBox = document.querySelector('input[name="endTime"]');
          var sitterLoc = document.getElementById('sitterLocation'), ownerLoc = document.getElementById('ownerLocation');
          function pad(n) { return String(n).padStart(2, '0'); }
          function fmt(d) { return d.getFullYear() + '-' + pad(d.getMonth() + 1) + '-' + pad(d.getDate()) + 'T' + pad(d.getHours()) + ':' + pad(d.getMinutes()); }
          function fixed(c) { return c === 'WALKING' || c === 'DROP_IN'; }
          function overnight(c) { return c === 'BOARDING' || c === 'HOUSE_SITTING'; }
          // Only one Dog Walk plus one Drop-In Visit may share a booking; every other service is booked alone.
          function compatible(a, b) { return a !== b && fixed(a) && fixed(b); }
          function update() {
            var sel = boxes.filter(function (b) { return b.checked; });
            var cats = sel.map(function (b) { return b.getAttribute('data-category'); });
            var total = 0; sel.forEach(function (b) { total += parseFloat(b.getAttribute('data-price')) || 0; });
            if (sel.length === 1 && overnight(cats[0]) && startBox.value && endBox.value) {
              var overnightStart = new Date(startBox.value), overnightEnd = new Date(endBox.value);
              var overnightMinutes = (overnightEnd - overnightStart) / 60000;
              if (overnightMinutes > 0) total *= Math.ceil(overnightMinutes / 1440);
            }
            out.textContent = 'Estimated price: $' + total.toFixed(2);
            boxes.forEach(function (b) {
              if (b.checked) { b.disabled = false; return; }
              var c = b.getAttribute('data-category');
              b.disabled = cats.some(function (o) { return !compatible(c, o); });
            });
            var atSitter = sel.some(function (b) { return b.getAttribute('data-sitter-address') === '1'; });
            if (sitterLoc && ownerLoc) {
              sitterLoc.style.display = (atSitter || !sel.length) ? '' : 'none';
              ownerLoc.style.display = atSitter ? 'none' : '';
              Array.prototype.forEach.call(ownerLoc.querySelectorAll('input,select'), function (e) { e.disabled = atSitter; });
            }
            endBox.readOnly = false; endBox.removeAttribute('min'); endBox.removeAttribute('max');
            if (!sel.length) { hint.textContent = ''; return; }
            var d = startBox.value ? new Date(startBox.value) : null, valid = d && !isNaN(d.getTime());
            if (cats.every(fixed)) {
              var mins = 0; sel.forEach(function (b) { mins += parseInt(b.getAttribute('data-minutes'), 10) || 0; });
              hint.textContent = 'The end time is set automatically: ' + mins + ' minutes after the start.';
              if (valid) { var e = new Date(d.getTime() + mins * 60000); endBox.value = fmt(e); }
              endBox.readOnly = true;
            } else if (cats[0] === 'DAYCARE') {
              hint.textContent = 'Daycare can last up to 12 hours and has to end the same day.';
              if (valid) { endBox.min = fmt(d); endBox.max = d.getFullYear() + '-' + pad(d.getMonth() + 1) + '-' + pad(d.getDate()) + 'T23:59'; }
            } else {
              hint.textContent = 'This is an overnight service: it ends on a later day than it starts and is charged per started 24-hour period.';
              if (valid) { endBox.min = fmt(d); endBox.removeAttribute('max'); }
            }
          }
          boxes.forEach(function (b) { b.addEventListener('change', update); });
          if (startBox) startBox.addEventListener('change', update);
          if (endBox) endBox.addEventListener('change', update);
          update();
        })();
      </script>
    </form>
  <% } %>
  </section>
<% } %>

  <h2 class="section-title"><%= sitterUser ? "Bookings assigned to me" : "Booking history" %></h2>
  <div class="cards">
<%
    Map<Integer, List<String[]>> care = new HashMap<>();
    Map<Integer, List<String[]>> bookedPetNotes = new HashMap<>();   // client edit form: petId, name, feeding, medication, behavior, emergency
    String careSql = "SELECT ci.BookingID, p.PetName, ci.FeedingInstructions, ci.MedicationNeeds, ci.BehavioralNotes, ci.EmergencyNotes " +
        "FROM care_instruction ci JOIN Pet p ON p.PetID=ci.PetID JOIN Booking b ON b.BookingID=ci.BookingID " +
        "WHERE " + (sitterUser ? "b.SitterID=?" : "b.ClientID=?") + " ORDER BY p.PetName";

    String listSql = "SELECT b.BookingID, b.Status, b.StartDateTime, b.EndDateTime, " +
        "cu.FullName AS ClientName, cu.Phone AS ClientPhone, st.BusinessName, " +
        "a.Street, a.City, a.State, a.ZipCode, " + AT_SITTER_SQL + " AS AtSitter, " +
        "(SELECT GROUP_CONCAT(p.PetName ORDER BY p.PetName SEPARATOR ', ') FROM booking_pet bp JOIN Pet p ON p.PetID=bp.PetID WHERE bp.BookingID=b.BookingID) AS Pets, " +
        "(SELECT GROUP_CONCAT(sv.ServiceName ORDER BY sv.ServiceName SEPARATOR ', ') FROM booking_service bs JOIN Service sv ON sv.ServiceID=bs.ServiceID WHERE bs.BookingID=b.BookingID) AS Services, " +
        "(SELECT SUM(bs.PriceAtBooking) FROM booking_service bs WHERE bs.BookingID=b.BookingID) AS Total, " +
        "(SELECT pm.PaymentStatus FROM Payment pm WHERE pm.BookingID=b.BookingID) AS PaymentStatus " +
        "FROM Booking b " +
        "JOIN `User` cu ON cu.UserID=b.ClientID " +
        "JOIN Sitter st ON st.UserID=b.SitterID " +
        "JOIN Address a ON a.AddressID=b.AddressID " +
        "WHERE " + (sitterUser ? "b.SitterID=?" : "b.ClientID=?") + " ORDER BY b.StartDateTime DESC";

    int bookingCount = 0;
    try (Connection c = openConnection(application)) {
        try (PreparedStatement p = c.prepareStatement(careSql)) {
            p.setInt(1, userId);
            try (ResultSet r = p.executeQuery()) {
                while (r.next()) care.computeIfAbsent(r.getInt(1), k -> new ArrayList<>())
                    .add(new String[]{r.getString(2), r.getString(3), r.getString(4), r.getString(5), r.getString(6)});
            }
        }
        if (!sitterUser) {
            try (PreparedStatement p = c.prepareStatement(
                    "SELECT bp.BookingID, p.PetID, p.PetName, ci.FeedingInstructions, ci.MedicationNeeds, ci.BehavioralNotes, ci.EmergencyNotes " +
                    "FROM booking_pet bp JOIN Booking b ON b.BookingID=bp.BookingID JOIN Pet p ON p.PetID=bp.PetID " +
                    "LEFT JOIN care_instruction ci ON ci.BookingID=bp.BookingID AND ci.PetID=bp.PetID " +
                    "WHERE b.ClientID=? ORDER BY p.PetName")) {
                p.setInt(1, userId);
                try (ResultSet r = p.executeQuery()) {
                    while (r.next()) bookedPetNotes.computeIfAbsent(r.getInt(1), k -> new ArrayList<>())
                        .add(new String[]{String.valueOf(r.getInt(2)), r.getString(3), r.getString(4), r.getString(5), r.getString(6), r.getString(7)});
                }
            }
        }
        try (PreparedStatement p = c.prepareStatement(listSql)) {
            p.setInt(1, userId);
            try (ResultSet r = p.executeQuery()) {
                while (r.next()) {
                    bookingCount++;
                    int id = r.getInt("BookingID");
                    String status = r.getString("Status");
                    String chip = chipClass(status);
%>
    <article class="card">
      <h3>#<%= id %> · <%= esc(r.getString("Services")) %> <span class="chip <%= chip == null ? "" : chip %>"><%= esc(label(status)) %></span></h3>
      <p class="card-meta"><%= dt(r.getString("StartDateTime")) %> to <%= dt(r.getString("EndDateTime")) %></p>
      <p>
        <% if (sitterUser) { %>Client: <strong><%= esc(r.getString("ClientName")) %></strong><% if (r.getString("ClientPhone") != null) { %> (<%= esc(r.getString("ClientPhone")) %>)<% } %><br>
        <% } else { %>Sitter: <strong><%= esc(r.getString("BusinessName")) %></strong><br><% } %>
        Pets: <%= esc(r.getString("Pets")) %><br>
        <%= locationLabel(r.getInt("AtSitter") == 1, sitterUser) %>: <%= esc(addressText(r.getString("Street"), r.getString("City"), r.getString("State"), r.getString("ZipCode"))) %><br>
        Service price: $<%= String.format("%.2f", r.getDouble("Total")) %> · Payment: <%= r.getString("PaymentStatus") == null ? "not recorded yet" : esc(label(r.getString("PaymentStatus"))) %>
      </p>
      <% if (latestNote.containsKey(id)) { %><p class="card-meta">Latest update: <%= esc(latestNote.get(id)) %></p><% } %>
      <% if (care.containsKey(id)) { %>
      <details>
        <summary>Care instructions</summary>
        <% for (String[] ci : care.get(id)) { %>
          <p class="care"><strong><%= esc(ci[0]) %></strong><br>
            <% if (ci[1] != null) { %>Feeding: <%= esc(ci[1]) %><br><% } %>
            <% if (ci[2] != null) { %>Medication: <%= esc(ci[2]) %><br><% } %>
            <% if (ci[3] != null) { %>Behavior: <%= esc(ci[3]) %><br><% } %>
            <% if (ci[4] != null) { %>Emergency: <%= esc(ci[4]) %><% } %></p>
        <% } %>
      </details>
      <% } %>

      <% if (sitterUser) { String[] nextOptions = nextStatuses(status); %>
      <% if (nextOptions.length > 0) { %>
      <form method="post" class="card-actions inline-form">
        <input type="hidden" name="action" value="status">
        <input type="hidden" name="bookingId" value="<%= id %>">
        <label class="sr-only" for="status-<%= id %>">New status</label>
        <select id="status-<%= id %>" name="status" required><option value="">Change status to...</option><%= options(nextOptions, null) %></select>
        <label class="sr-only" for="reason-<%= id %>">Reason</label>
        <input id="reason-<%= id %>" type="text" name="reason" maxlength="120" placeholder="Reason (needed to cancel or decline)">
        <button class="btn btn-primary btn-small" type="submit">Update status</button>
      </form>
      <% } else { %>
      <p class="muted">This booking is final, so its status can't change.</p>
      <% } %>
      <% if ("REQUESTED".equals(status) || "CONFIRMED".equals(status)) { %>
      <details>
        <summary>Reschedule</summary>
        <form method="post" class="form-grid">
          <input type="hidden" name="action" value="reschedule">
          <input type="hidden" name="bookingId" value="<%= id %>">
          <label>New start <input type="datetime-local" name="startTime" value="<%= localInput(r.getString("StartDateTime")) %>" required></label>
          <label>New end <input type="datetime-local" name="endTime" value="<%= localInput(r.getString("EndDateTime")) %>" required></label>
          <label class="wide">Reason (optional) <input type="text" name="reason" maxlength="120"></label>
          <p class="wide hint">Dog Walk and Drop-In Visit keep their exact length. Daycare ends the same day (up to 12 hours). Boarding and House Sitting are overnight and charged per started 24-hour period.</p>
          <div class="wide"><button class="btn btn-outline btn-small" type="submit">Save new time</button></div>
        </form>
      </details>
      <% } %>
      <% } else if ("REQUESTED".equals(status) || "CONFIRMED".equals(status) || "IN_PROGRESS".equals(status)) { %>
      <details>
        <summary>Edit care instructions</summary>
        <form method="post" class="form-grid">
          <input type="hidden" name="action" value="care">
          <input type="hidden" name="bookingId" value="<%= id %>">
          <% for (String[] pn : bookedPetNotes.getOrDefault(id, new ArrayList<String[]>())) { %>
          <p class="wide"><strong><%= esc(pn[1]) %></strong></p>
          <label>Feeding <textarea name="feeding_<%= esc(pn[0]) %>" maxlength="255"><%= esc(pn[2]) %></textarea></label>
          <label>Medication <textarea name="medication_<%= esc(pn[0]) %>" maxlength="255"><%= esc(pn[3]) %></textarea></label>
          <label>Behavior <textarea name="behavior_<%= esc(pn[0]) %>" maxlength="255"><%= esc(pn[4]) %></textarea></label>
          <label>Emergency <textarea name="emergency_<%= esc(pn[0]) %>" maxlength="255"><%= esc(pn[5]) %></textarea></label>
          <% } %>
          <div class="wide"><button class="btn btn-outline btn-small" type="submit">Save care instructions</button></div>
        </form>
      </details>
      <% if (!"IN_PROGRESS".equals(status)) { %>
      <form method="post" class="card-actions" onsubmit="return confirm('Cancel booking #<%= id %>?');">
        <input type="hidden" name="action" value="cancel">
        <input type="hidden" name="bookingId" value="<%= id %>">
        <button class="btn btn-outline btn-small" type="submit">Cancel booking</button>
        <% if ("CONFIRMED".equals(status)) { %><span class="muted"> Confirmed bookings can be cancelled up to <%= CANCEL_HOURS %> hours before they start.</span><% } %>
      </form>
      <% } %>
      <% } else if ("COMPLETED".equals(status)) { %>
      <div class="card-actions"><a class="btn btn-outline btn-small" href="reviews.jsp">Review this booking</a></div>
      <% } %>
    </article>
<%
                }
            }
        }
    } catch (Exception e) { %><p class="notice notice-error"><%= esc(e.getMessage()) %></p><% }
    if (bookingCount == 0) { %><p class="muted">No bookings yet.</p><% } %>
  </div>
</main>
</div>
</body>
</html>
