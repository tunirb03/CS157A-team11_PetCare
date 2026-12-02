<%@ page contentType="text/html; charset=UTF-8" pageEncoding="UTF-8" %>
<%@ include file="/WEB-INF/jspf/db.jspf" %>
<%!
    // Reads a DATETIME that came back from MySQL as text, like "2026-08-01 09:05:00".
    // (getTimestamp can shift the time by the time-zone difference, which could move a booking to another day.)
    private java.time.LocalDateTime fromDb(String s) {
        if (s == null) return null;
        try { return java.time.LocalDateTime.parse(s.trim().replace(' ', 'T').replaceAll("\\.\\d+$", "")); }
        catch (Exception e) { return null; }
    }
%>
<%
    if (!isLoggedIn(session)) { response.sendRedirect("index.jsp"); return; }
    int userId = (Integer) session.getAttribute("userId");
    boolean sitterUser = isSitter(session);

    // Which month to show: calendar.jsp?month=2026-11 (defaults to this month)
    java.time.YearMonth shown = java.time.YearMonth.now();
    String monthParam = text(request.getParameter("month"));
    if (monthParam != null) { try { shown = java.time.YearMonth.parse(monthParam); } catch (Exception ignored) { } }
    java.time.LocalDate first = shown.atDay(1);
    java.time.LocalDate gridStart = first.minusDays(first.getDayOfWeek().getValue() % 7);   // weeks start on Sunday
    java.time.LocalDate gridEnd = gridStart.plusDays(41);

    // A booking is drawn on every day it covers: {id, status, label}
    Map<java.time.LocalDate, List<String[]>> byDay = new HashMap<>();
    String error = null;
    try (Connection c = openConnection(application);
         PreparedStatement p = c.prepareStatement(
            "SELECT b.BookingID, b.Status, b.StartDateTime, b.EndDateTime, " + (sitterUser ? "cu.FullName" : "st.BusinessName") + " AS Other, " +
            "(SELECT GROUP_CONCAT(sv.ServiceName SEPARATOR ', ') FROM booking_service bs JOIN Service sv ON sv.ServiceID=bs.ServiceID WHERE bs.BookingID=b.BookingID) AS Services, " +
            "a.Street, a.City, " + AT_SITTER_SQL + " AS AtSitter " +
            "FROM Booking b JOIN `User` cu ON cu.UserID=b.ClientID JOIN Sitter st ON st.UserID=b.SitterID JOIN Address a ON a.AddressID=b.AddressID " +
            "WHERE b." + (sitterUser ? "SitterID" : "ClientID") + "=? AND b.StartDateTime < ? AND b.EndDateTime >= ? " +
            "ORDER BY b.StartDateTime")) {
        p.setInt(1, userId);
        p.setObject(2, gridEnd.plusDays(1).atStartOfDay());
        p.setObject(3, gridStart.atStartOfDay());
        try (ResultSet r = p.executeQuery()) {
            while (r.next()) {
                java.time.LocalDateTime startAt = fromDb(r.getString("StartDateTime")), endAt = fromDb(r.getString("EndDateTime"));
                if (startAt == null || endAt == null) continue;
                java.time.LocalDate s = startAt.toLocalDate();
                java.time.LocalDate e = endAt.toLocalDate();
                String time = startAt.format(java.time.format.DateTimeFormatter.ofPattern("h:mm a", java.util.Locale.US));
                String text = "#" + r.getInt("BookingID") + " " + r.getString("Other") + " · " + r.getString("Services")
                    + " · at " + (r.getInt("AtSitter") == 1 ? "sitter's address, " : "") + r.getString("Street") + ", " + r.getString("City");
                for (java.time.LocalDate d = s.isBefore(gridStart) ? gridStart : s; !d.isAfter(e) && !d.isAfter(gridEnd); d = d.plusDays(1))
                    byDay.computeIfAbsent(d, k -> new ArrayList<>()).add(new String[]{ r.getString("Status"), (d.equals(s) ? time + " " : "") + text });
            }
        }
    } catch (Exception ex) { error = ex.getMessage(); }
    java.time.LocalDate today = java.time.LocalDate.now();
    String[] dayNames = {"Sun", "Mon", "Tue", "Wed", "Thu", "Fri", "Sat"};
%>
<!DOCTYPE html>
<html lang="en">
<head><%@ include file="/WEB-INF/jspf/head.jspf" %><title>Calendar | PetCare</title></head>
<body>
<%@ include file="/WEB-INF/jspf/sound.jspf" %>
<div class="shell">
<%@ include file="/WEB-INF/jspf/sidebar.jspf" %>
<main class="main">
  <p class="crumb"><a href="dashboard.jsp">Dashboard</a></p>
  <h1>Booking calendar</h1>
  <% if (error != null) { %><p class="notice notice-error"><%= esc(error) %></p><% } %>

  <div class="cal-nav">
    <a class="btn btn-outline btn-small" href="calendar.jsp?month=<%= shown.minusMonths(1) %>">Previous</a>
    <h2><%= shown.getMonth().getDisplayName(java.time.format.TextStyle.FULL, java.util.Locale.US) %> <%= shown.getYear() %></h2>
    <a class="btn btn-outline btn-small" href="calendar.jsp?month=<%= shown.plusMonths(1) %>">Next</a>
    <a class="btn btn-outline btn-small" href="calendar.jsp">Today</a>
  </div>
  <p>
    <span class="chip chip-requested">Requested</span> <span class="chip chip-confirmed">Confirmed</span>
    <span class="chip chip-progress">In progress</span> <span class="chip chip-completed">Completed</span>
    <span class="chip chip-cancelled">Cancelled or declined</span>
  </p>

  <div class="cal-wrap" tabindex="0" aria-label="Booking calendar">
    <table class="cal">
      <thead><tr><% for (String n : dayNames) { %><th scope="col"><%= n %></th><% } %></tr></thead>
      <tbody>
      <% for (int week = 0; week < 6; week++) {
           java.time.LocalDate weekStart = gridStart.plusDays(week * 7);
           if (week >= 4 && weekStart.isAfter(shown.atEndOfMonth())) break; %>
        <tr>
        <% for (int dow = 0; dow < 7; dow++) {
             java.time.LocalDate d = weekStart.plusDays(dow);
             boolean inMonth = YearMonthOf(d).equals(shown); %>
          <td class="<%= inMonth ? "" : "cal-out" %> <%= d.equals(today) ? "cal-today" : "" %>">
            <span class="cal-day"><%= d.getDayOfMonth() %></span>
            <% for (String[] item : byDay.getOrDefault(d, new ArrayList<String[]>())) {
                 String chip = chipClass(item[0]); %>
              <a class="cal-item chip <%= chip == null ? "" : chip %>" href="bookings.jsp" title="<%= esc(item[1]) %>"><%= esc(item[1]) %></a>
            <% } %>
          </td>
        <% } %>
        </tr>
      <% } %>
      </tbody>
    </table>
  </div>
</main>
</div>
</body>
</html>
<%!
    private java.time.YearMonth YearMonthOf(java.time.LocalDate d) { return java.time.YearMonth.from(d); }
%>
