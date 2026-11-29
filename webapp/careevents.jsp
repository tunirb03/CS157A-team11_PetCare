<%@ page contentType="text/html; charset=UTF-8" pageEncoding="UTF-8" %>
<%@ include file="/WEB-INF/jspf/db.jspf" %>
<%!
    private java.time.LocalDateTime fromDb(String s) { if (s == null) return null; try { return java.time.LocalDateTime.parse(s.trim().replace(' ', 'T').replaceAll("\\.\\d+$", "")); } catch (Exception e) { return null; } }
    private String duration(long minutes) { if (minutes < 0) return ""; long d=minutes/1440,h=(minutes%1440)/60,m=minutes%60; StringBuilder b=new StringBuilder(); if(d>0)b.append(d).append(d==1?" day ":" days "); if(h>0||d>0)b.append(h).append(" h "); b.append(m).append(" min"); return b.toString().trim(); }
%>
<%
    if (!isLoggedIn(session)) {
        response.sendRedirect("index.jsp");
        return;
    }
    int userId = (Integer) session.getAttribute("userId");
    boolean sitterUser = isSitter(session);
    String message = null, error = null;

    if ("POST".equalsIgnoreCase(request.getMethod())) {
        try (Connection c = openConnection(application)) {
            String action = request.getParameter("action");
            if ("respond".equals(action)) {
                int id = intParam(request.getParameter("scheduleId"), 0);
                String responseValue = pick(request.getParameter("response"), new String[]{"ACCEPTED", "DECLINED"});
                if (id == 0 || responseValue == null) {
                    throw new Exception("Please choose a valid response.");
                }
                try (PreparedStatement p = c.prepareStatement(
                        "UPDATE care_schedule cs JOIN booking b ON b.BookingID=cs.BookingID " +
                        "SET cs.Status=?,cs.RespondedBy=?,cs.RespondedAt=NOW() " +
                        "WHERE cs.ScheduleID=? AND cs.Status='PENDING' " +
                        "AND ((b.SitterID=? AND cs.ProposedBy=b.ClientID) OR " +
                        "(b.ClientID=? AND cs.ProposedBy=b.SitterID))")) {
                    p.setString(1, responseValue);
                    p.setInt(2, userId);
                    p.setInt(3, id);
                    p.setInt(4, userId);
                    p.setInt(5, userId);
                    if (p.executeUpdate() == 0) {
                        throw new Exception("This request is no longer pending or is not yours to answer.");
                    }
                }
                message = "The shared care schedule was " + responseValue.toLowerCase() + ". Both sides now see the same result.";
            } else if ("propose".equals(action)) {
                String[] selected = String.valueOf(request.getParameter("stay")).split("_");
                int bookingId = selected.length == 2 ? intParam(selected[0], 0) : 0;
                int petId = selected.length == 2 ? intParam(selected[1], 0) : 0;
                java.time.LocalDateTime drop = parseLocal(request.getParameter("dropOff"));
                java.time.LocalDateTime pickUp = parseLocal(request.getParameter("pickUp"));
                if (bookingId == 0 || petId == 0 || drop == null || pickUp == null || !pickUp.isAfter(drop)) {
                    throw new Exception("Enter a drop-off and a later pick-up time.");
                }
                try (PreparedStatement p = c.prepareStatement(
                        "SELECT 1 FROM booking b JOIN booking_pet bp ON bp.BookingID=b.BookingID " +
                        "WHERE b.BookingID=? AND bp.PetID=? AND (b.SitterID=? OR b.ClientID=?) " +
                        "AND b.Status IN ('CONFIRMED','IN_PROGRESS')")) {
                    p.setInt(1, bookingId);
                    p.setInt(2, petId);
                    p.setInt(3, userId);
                    p.setInt(4, userId);
                    try (ResultSet r = p.executeQuery()) {
                        if (!r.next()) {
                            throw new Exception("That booking is not open for a shared schedule request.");
                        }
                    }
                }
                try (PreparedStatement p = c.prepareStatement(
                        "INSERT INTO care_schedule(BookingID,PetID,DropOffTime,PickUpTime,ProposedBy,Status,RespondedBy,RespondedAt) " +
                        "VALUES(?,?,?,?,?,'PENDING',NULL,NULL) ON DUPLICATE KEY UPDATE " +
                        "DropOffTime=VALUES(DropOffTime),PickUpTime=VALUES(PickUpTime),ProposedBy=VALUES(ProposedBy)," +
                        "Status='PENDING',RespondedBy=NULL,RespondedAt=NULL")) {
                    p.setInt(1, bookingId);
                    p.setInt(2, petId);
                    p.setObject(3, drop);
                    p.setObject(4, pickUp);
                    p.setInt(5, userId);
                    p.executeUpdate();
                }
                message = "The shared drop-off and pick-up request was sent. The other person can accept it once, and both accounts will update together.";
            }
        } catch (Exception e) {
            error = e.getMessage();
        }
    }
    List<String[]> stays = new ArrayList<>(), rows = new ArrayList<>();
    try (Connection c = openConnection(application);
         PreparedStatement p = c.prepareStatement(
             "SELECT b.BookingID,p.PetID,p.PetName,b.StartDateTime,b.EndDateTime, " +
             "(SELECT GROUP_CONCAT(sv.ServiceName SEPARATOR ', ') FROM booking_service bs " +
             "JOIN service sv ON sv.ServiceID=bs.ServiceID WHERE bs.BookingID=b.BookingID) AS Services " +
             "FROM booking b JOIN booking_pet bp ON bp.BookingID=b.BookingID " +
             "JOIN pet p ON p.PetID=bp.PetID WHERE b." + (sitterUser ? "SitterID" : "ClientID") + "=? " +
             "AND b.Status IN ('CONFIRMED','IN_PROGRESS') ORDER BY b.StartDateTime DESC,p.PetName")) {
        p.setInt(1, userId);
        try (ResultSet r = p.executeQuery()) {
            while (r.next()) {
                stays.add(new String[]{
                    String.valueOf(r.getInt(1)), String.valueOf(r.getInt(2)), r.getString(3),
                    r.getString(4), r.getString(5), r.getString(6)
                });
            }
        }
    } catch (Exception e) {
        if (error == null) error = e.getMessage();
    }
    try (Connection c = openConnection(application);
         PreparedStatement p = c.prepareStatement(
             "SELECT cs.ScheduleID,b.BookingID,p.PetID,p.PetName,b.Status,b.StartDateTime,b.EndDateTime," +
             (sitterUser ? "cu.FullName" : "st.BusinessName") + " AS Other,cs.DropOffTime,cs.PickUpTime," +
             "cs.Status AS ScheduleStatus,cs.ProposedBy,b.ClientID,b.SitterID," +
             "(SELECT GROUP_CONCAT(sv.ServiceName SEPARATOR ', ') FROM booking_service bs " +
             "JOIN service sv ON sv.ServiceID=bs.ServiceID WHERE bs.BookingID=b.BookingID) AS Services " +
             "FROM care_schedule cs JOIN booking b ON b.BookingID=cs.BookingID JOIN pet p ON p.PetID=cs.PetID " +
             "JOIN `user` cu ON cu.UserID=b.ClientID JOIN sitter st ON st.UserID=b.SitterID " +
             "WHERE b." + (sitterUser ? "SitterID" : "ClientID") + "=? ORDER BY cs.DropOffTime DESC")) {
        p.setInt(1, userId);
        try (ResultSet r = p.executeQuery()) {
            while (r.next()) {
                rows.add(new String[]{
                    String.valueOf(r.getInt(1)), String.valueOf(r.getInt(2)), String.valueOf(r.getInt(3)),
                    r.getString(4), r.getString(5), r.getString(6), r.getString(7), r.getString(8),
                    r.getString(9), r.getString(10), r.getString(11), String.valueOf(r.getInt(12)),
                    String.valueOf(r.getInt(13)), String.valueOf(r.getInt(14)), r.getString(15)
                });
            }
        }
    } catch (Exception e) {
        if (error == null) error = e.getMessage();
    }
    String nowLocal = java.time.LocalDateTime.now().withSecond(0).withNano(0).toString();
%>
<!DOCTYPE html><html lang="en"><head><%@ include file="/WEB-INF/jspf/head.jspf" %><title>Shared care schedule | PetCare</title></head><body><%@ include file="/WEB-INF/jspf/sound.jspf" %><div class="shell"><%@ include file="/WEB-INF/jspf/sidebar.jspf" %><main class="main">
<p class="crumb"><a href="dashboard.jsp">Dashboard</a></p><h1>Shared care schedule</h1><p class="lede">Create one drop-off and pick-up request. The other person accepts it once, and both accounts see the same times.</p>
<%if(message!=null){%><p class="notice"><%=esc(message)%></p><%}%><%if(error!=null){%><p class="notice notice-error"><%=esc(error)%></p><%}%>
<section class="panel"><h2>Request or update a schedule</h2><p class="hint">Use this for confirmed or in-progress bookings. Updating a schedule sends it back for the other person to accept.</p><form method="post" class="form-grid"><input type="hidden" name="action" value="propose"><label class="wide">Booking and pet <select name="stay" required><option value="">Choose a pet</option><%for(String[] s:stays){%><option value="<%=esc(s[0])%>_<%=esc(s[1])%>">#<%=esc(s[0])%> · <%=esc(s[2])%> · <%=esc(s[5])%></option><%}%></select></label><label>Drop-off <input name="dropOff" type="datetime-local" value="<%=esc(nowLocal)%>" required></label><label>Pick-up <input name="pickUp" type="datetime-local" required></label><div class="wide"><button class="btn btn-primary" type="submit">Send shared schedule request</button></div></form></section>
<h2 class="section-title">Schedules</h2>
<div class="cards">
<% for (String[] r : rows) {
    boolean mine = Integer.toString(userId).equals(r[11]);
    boolean pending = "PENDING".equals(r[10]);
%>
  <article class="card">
    <h3>Booking #<%= esc(r[1]) %> · <%= esc(r[3]) %> <span class="chip chip-requested"><%= esc(label(r[10])) %></span></h3>
    <p class="card-meta"><%= esc(r[14]) %> · <%= sitterUser ? "Client: " : "Sitter: " %><%= esc(r[7]) %></p>
    <p>Drop-off: <strong><%= esc(dt(r[8])) %></strong><br>
       Pick-up: <strong><%= esc(dt(r[9])) %></strong><br>
       Planned care time: <strong><%= esc(duration(java.time.Duration.between(fromDb(r[8]), fromDb(r[9])).toMinutes())) %></strong></p>
<% if (pending && !mine) { %>
    <form method="post" class="card-actions inline-form">
      <input type="hidden" name="action" value="respond">
      <input type="hidden" name="scheduleId" value="<%= esc(r[0]) %>">
      <button class="btn btn-primary btn-small" name="response" value="ACCEPTED">Accept times</button>
      <button class="btn btn-outline btn-small" name="response" value="DECLINED">Decline</button>
    </form>
<% } else if (pending) { %>
    <p class="muted">Waiting for <%= esc(r[7]) %> to accept these times.</p>
<% } else { %>
    <p class="muted">This schedule is visible to both accounts.</p>
<% } %>
  </article>
<% }
if (rows.isEmpty()) { %>
  <p class="muted">No shared schedules yet. Confirm a booking first, then send one request here.</p>
<% } %>
</div></main></div></body></html>
