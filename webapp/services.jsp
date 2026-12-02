<%@ page contentType="text/html; charset=UTF-8" pageEncoding="UTF-8" %>
<%@ include file="/WEB-INF/jspf/db.jspf" %>
<%
    if (!isLoggedIn(session)) { response.sendRedirect("index.jsp"); return; }
    boolean sitterUser = isSitter(session);
    int userId = (Integer) session.getAttribute("userId");
    String message = null, error = null;

    if ("POST".equalsIgnoreCase(request.getMethod()) && sitterUser) {
        String action = request.getParameter("action");
        int id = intParam(request.getParameter("id"), 0);
        double price = doubleParam(request.getParameter("price"), -1);
        int capacity = intParam(request.getParameter("capacity"), 0);
        try (Connection conn = openConnection(application)) {
            if (Double.isNaN(price) || price < 0.01 || price > 999999.99) throw new Exception("Please enter a price between $0.01 and $999,999.99.");
            if (capacity < 1 || capacity > 50) throw new Exception("Bookings at once must be between 1 and 50.");
            if ("add".equals(action)) {
                String preset = pick(request.getParameter("preset"), SERVICE_PRESETS);
                if (preset == null) throw new Exception("Please choose a service type.");
                String category = presetCategory(preset); int minutes = presetMinutes(preset);
                String name = serviceTitle(category, minutes);
                try (PreparedStatement ps = conn.prepareStatement("SELECT 1 FROM service WHERE SitterID=? AND Category=? AND DurationMinutes=?")) {
                    ps.setInt(1, userId); ps.setString(2, category); ps.setInt(3, minutes);
                    try (ResultSet dup = ps.executeQuery()) { if (dup.next()) throw new Exception("You already offer " + name + ". Use Edit on that service instead."); }
                }
                try (PreparedStatement ps = conn.prepareStatement(
                        "INSERT INTO service(SitterID,ServiceName,Category,Description,Price,DurationMinutes,Capacity) VALUES(?,?,?,?,?,?,?)")) {
                    ps.setInt(1, userId); ps.setString(2, name); ps.setString(3, category);
                    ps.setString(4, presetDescription(preset)); ps.setDouble(5, price);
                    ps.setInt(6, minutes); ps.setInt(7, capacity);
                    ps.executeUpdate();
                }
                audit(conn, userId, "ADD_SERVICE", "Added service " + name);
                message = "Service added.";
            } else if ("update".equals(action)) {
                // The service type is fixed once created, so old bookings keep pointing at the same kind of service.
                // Only price, capacity and availability change. Old bookings keep booking_service.PriceAtBooking.
                String availability = request.getParameter("active") != null ? "AVAILABLE" : "UNAVAILABLE";
                try (PreparedStatement ps = conn.prepareStatement(
                        "UPDATE service SET Price=?,Capacity=?,AvailabilityStatus=? WHERE ServiceID=? AND SitterID=?")) {
                    ps.setDouble(1, price); ps.setInt(2, capacity); ps.setString(3, availability);
                    ps.setInt(4, id); ps.setInt(5, userId);
                    if (ps.executeUpdate() == 0) throw new Exception("That service was not found.");
                }
                audit(conn, userId, "UPDATE_SERVICE", "Updated service " + id + ": price $" + String.format("%.2f", price) + ", capacity " + capacity + ", now " + availability);
                message = "Service updated. Bookings that were already made keep the price they were booked at.";
            }
        } catch (Exception e) {
            String m = String.valueOf(e.getMessage());
            error = m.contains("Data truncated") && m.contains("Category")
                ? "The database doesn't know the Drop-In Visit type yet. Run migration_services_and_locations.sql once, then try again."
                : m;
        }
    }
%>
<!DOCTYPE html>
<html lang="en">
<head><%@ include file="/WEB-INF/jspf/head.jspf" %><title>Services | PetCare</title></head>
<body>
<%@ include file="/WEB-INF/jspf/sound.jspf" %>
<div class="shell">
<%@ include file="/WEB-INF/jspf/sidebar.jspf" %>
<main class="main">
  <p class="crumb"><a href="dashboard.jsp">Dashboard</a></p>
  <h1><%= sitterUser ? "Manage my services" : "Browse services" %></h1>
  <% if (message != null) { %><p class="notice"><%= esc(message) %></p><% } %>
  <% if (error != null) { %><p class="notice notice-error"><%= esc(error) %></p><% } %>

  <% if (sitterUser) { %>
  <section class="panel">
    <h2>Add a service</h2>
    <p class="hint">Choose one of the standard service types, then set its price and capacity. Each option has its own price, so the 30-minute and 60-minute Dog Walk and Drop-In Visit are added and priced separately.</p>
    <form method="post" class="form-grid">
      <input type="hidden" name="action" value="add">
      <label class="wide">Service type <select name="preset" required><% for (String p : SERVICE_PRESETS) { %><option value="<%= p %>"><%= esc(serviceTitle(presetCategory(p), presetMinutes(p))) %></option><% } %></select></label>
      <label>Price ($) <input name="price" type="number" min="0.01" step="0.01" required></label>
      <label>Bookings at once <input name="capacity" type="number" min="1" value="1" required></label>
      <div class="wide"><button class="btn btn-primary" type="submit">Add service</button></div>
    </form>
  </section>
  <% } %>

  <h2 class="section-title"><%= sitterUser ? "My services" : "Available services" %></h2>
  <div class="cards">
<%
    String serviceSql = sitterUser
        ? "SELECT sv.*, st.BusinessName, st.ServiceArea FROM Service sv JOIN Sitter st ON st.UserID=sv.SitterID WHERE sv.SitterID=? ORDER BY sv.Category, sv.DurationMinutes"
        : "SELECT sv.*, st.BusinessName, st.ServiceArea FROM Service sv JOIN Sitter st ON st.UserID=sv.SitterID WHERE sv.AvailabilityStatus='AVAILABLE' AND sv.Price>0 AND sv.SitterID=(SELECT MIN(UserID) FROM Sitter) ORDER BY sv.Category, sv.DurationMinutes";
    int serviceCount = 0;
    try (Connection conn = openConnection(application); PreparedStatement ps = conn.prepareStatement(serviceSql)) {
        if (sitterUser) ps.setInt(1, userId);
        try (ResultSet rs = ps.executeQuery()) {
            while (rs.next()) {
                serviceCount++;
                boolean available = "AVAILABLE".equals(rs.getString("AvailabilityStatus"));
%>
    <article class="card">
      <% String cat = effectiveCategory(rs.getString("Category"), rs.getInt("DurationMinutes")); boolean priceSet = rs.getDouble("Price") > 0; %>
      <h3><%= esc(serviceTitle(cat, rs.getInt("DurationMinutes"))) %>
        <% if (sitterUser && !available) { %><span class="chip chip-cancelled">Inactive</span><% } %></h3>
      <p class="card-meta">
        Provider: <strong><%= esc(rs.getString("BusinessName")) %></strong> · <%= priceSet ? "$" + String.format("%.2f", rs.getDouble("Price")) : "Price not set" %>
        · <%= atSitterAddress(cat) ? "At the sitter's address" : "At your address" %> · up to <%= rs.getInt("Capacity") %> booking<%= rs.getInt("Capacity") == 1 ? "" : "s" %> at a time
      </p>
      <% if (sitterUser && !priceSet) { %><p class="notice notice-error">No price has been entered for this service yet. Enter its price below and tick "Available to book" to offer it.</p><% } %>
      <% if (rs.getString("Description") != null) { %><p><%= esc(rs.getString("Description")) %></p><% } %>

      <% if (sitterUser) { %>
      <details>
        <summary>Edit</summary>
        <form method="post" class="form-grid">
          <input type="hidden" name="action" value="update">
          <input type="hidden" name="id" value="<%= rs.getInt("ServiceID") %>">
          <p class="wide"><strong>Service type:</strong> <%= esc(serviceTitle(cat, rs.getInt("DurationMinutes"))) %> <span class="muted">(fixed; add a different option as its own service)</span></p>
          <label>Price ($) <input name="price" type="number" min="0.01" step="0.01" <%= priceSet ? "value=\"" + rs.getBigDecimal("Price") + "\"" : "placeholder=\"Enter price\"" %> required></label>
          <label>Capacity <input name="capacity" type="number" min="1" value="<%= rs.getInt("Capacity") %>" required></label>
          <label class="check"><input type="checkbox" name="active" <%= available ? "checked" : "" %>> Available to book</label>
          <div class="wide"><button class="btn btn-primary" type="submit">Save</button></div>
        </form>
      </details>
      <% } else { %>
      <div class="card-actions"><a class="btn btn-primary btn-small" href="bookings.jsp?serviceId=<%= rs.getInt("ServiceID") %>#request">Book this</a></div>
      <% } %>
    </article>
<%
            }
        }
    } catch (Exception e) { %><p class="notice notice-error"><%= esc(e.getMessage()) %></p><% }
    if (serviceCount == 0) { %><p class="muted"><%= sitterUser ? "You haven't added any services yet." : "No services are available right now." %></p><% } %>
  </div>
</main>
</div>
</body>
</html>
