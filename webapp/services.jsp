<%@ page contentType="text/html; charset=UTF-8" pageEncoding="UTF-8" %>
<%@ include file="/WEB-INF/jspf/db.jspf" %>
<%!
    private static final String[] SERVICE_PRESETS = {"WALKING_30", "WALKING_60", "BOARDING_NIGHT", "HOUSE_SITTING_NIGHT", "DAYCARE_DAY"};
    private String presetName(String preset) {
        if ("WALKING_60".equals(preset)) return "Dog Walk (60 minutes)";
        if ("BOARDING_NIGHT".equals(preset)) return "Dog Boarding (overnight)";
        if ("HOUSE_SITTING_NIGHT".equals(preset)) return "House Sitting (overnight)";
        if ("DAYCARE_DAY".equals(preset)) return "Dog Daycare (full day)";
        return "Dog Walk (30 minutes)";
    }
    private String presetCategory(String preset) {
        if ("BOARDING_NIGHT".equals(preset)) return "BOARDING";
        if ("HOUSE_SITTING_NIGHT".equals(preset)) return "HOUSE_SITTING";
        if ("DAYCARE_DAY".equals(preset)) return "DAYCARE";
        return "WALKING";
    }
    private int presetMinutes(String preset) {
        if ("WALKING_60".equals(preset)) return 60;
        if ("BOARDING_NIGHT".equals(preset) || "HOUSE_SITTING_NIGHT".equals(preset)) return 1440;
        if ("DAYCARE_DAY".equals(preset)) return 540;
        return 30;
    }
    private String presetDescription(String preset) {
        if ("WALKING_60".equals(preset)) return "A one-hour neighborhood walk for dogs that need extra exercise.";
        if ("BOARDING_NIGHT".equals(preset)) return "Your pet stays overnight in the sitter's home, up to 24 hours.";
        if ("HOUSE_SITTING_NIGHT".equals(preset)) return "The sitter stays overnight in your home with your pet, up to 24 hours.";
        if ("DAYCARE_DAY".equals(preset)) return "Daytime care at the sitter's home, typically 8am to 5pm.";
        return "A 30-minute neighborhood walk with your dog.";
    }
    private String presetLabel(String preset) {
        if ("WALKING_60".equals(preset)) return "Dog walking — 60 minutes";
        if ("BOARDING_NIGHT".equals(preset)) return "Boarding — overnight (up to 24 hours)";
        if ("HOUSE_SITTING_NIGHT".equals(preset)) return "House sitting — overnight (up to 24 hours)";
        if ("DAYCARE_DAY".equals(preset)) return "Daycare — full day (about 8am–5pm)";
        return "Dog walking — 30 minutes";
    }
    private String durationText(String category, int minutes) {
        if ("BOARDING".equals(category) || "HOUSE_SITTING".equals(category)) return "overnight (up to 24 hours)";
        if ("DAYCARE".equals(category)) return "full day (about 8am–5pm)";
        return minutes + " minutes";
    }
%>
<%
    if (!isLoggedIn(session)) { response.sendRedirect("index.jsp"); return; }
    boolean sitterUser = isSitter(session);
    int userId = (Integer) session.getAttribute("userId");
    String message = null, error = null;

    if ("POST".equalsIgnoreCase(request.getMethod()) && sitterUser) {
        String action = request.getParameter("action");
        int id = intParam(request.getParameter("id"), 0);
        String preset = pick(request.getParameter("preset"), SERVICE_PRESETS);
        String name = preset == null ? null : presetName(preset);
        String category = preset == null ? null : presetCategory(preset);
        double price = doubleParam(request.getParameter("price"), -1);
        int minutes = preset == null ? 0 : presetMinutes(preset);
        int capacity = intParam(request.getParameter("capacity"), 0);
        try (Connection conn = openConnection(application)) {
            if (name == null) throw new Exception("Please choose a service type.");
            if (Double.isNaN(price) || price < 0.01 || price > 999999.99) throw new Exception("Please enter a price between $0.01 and $999,999.99.");
            if (capacity < 1 || capacity > 50) throw new Exception("Bookings at once must be between 1 and 50.");
            if ("add".equals(action)) {
                try (PreparedStatement ps = conn.prepareStatement("SELECT 1 FROM Service WHERE SitterID=? AND Category=? AND DurationMinutes=?")) {
                    ps.setInt(1, userId); ps.setString(2, category); ps.setInt(3, minutes);
                    try (ResultSet dup = ps.executeQuery()) { if (dup.next()) throw new Exception("You already offer " + name + ". Use Edit on that service instead."); }
                }
                try (PreparedStatement ps = conn.prepareStatement(
                        "INSERT INTO Service(SitterID,ServiceName,Category,Description,Price,DurationMinutes,Capacity) VALUES(?,?,?,?,?,?,?)")) {
                    ps.setInt(1, userId); ps.setString(2, name); ps.setString(3, category);
                    ps.setString(4, presetDescription(preset)); ps.setDouble(5, price);
                    ps.setInt(6, minutes); ps.setInt(7, capacity);
                    ps.executeUpdate();
                }
                audit(conn, userId, "ADD_SERVICE", "Added service " + name);
                message = "Service added.";
            } else if ("update".equals(action)) {
                String editPreset = pick(request.getParameter("preset"), SERVICE_PRESETS);
                if (editPreset == null) throw new Exception("Please choose a standard service type.");
                name = presetName(editPreset); category = presetCategory(editPreset); minutes = presetMinutes(editPreset);
                // Only when the service type is being changed: it must not become a copy of another service
                String curCategory = null; int curMinutes = 0;
                try (PreparedStatement ps = conn.prepareStatement("SELECT Category, DurationMinutes FROM Service WHERE ServiceID=? AND SitterID=?")) {
                    ps.setInt(1, id); ps.setInt(2, userId);
                    try (ResultSet cur = ps.executeQuery()) { if (cur.next()) { curCategory = cur.getString(1); curMinutes = cur.getInt(2); } }
                }
                if (curCategory != null && (!curCategory.equals(category) || curMinutes != minutes)) {
                    try (PreparedStatement ps = conn.prepareStatement("SELECT 1 FROM Service WHERE SitterID=? AND Category=? AND DurationMinutes=? AND ServiceID<>?")) {
                        ps.setInt(1, userId); ps.setString(2, category); ps.setInt(3, minutes); ps.setInt(4, id);
                        try (ResultSet dup = ps.executeQuery()) { if (dup.next()) throw new Exception("You already offer " + name + " as another service."); }
                    }
                }
                String availability = request.getParameter("active") != null ? "AVAILABLE" : "UNAVAILABLE";
                try (PreparedStatement ps = conn.prepareStatement(
                        "UPDATE Service SET ServiceName=?,Category=?,Description=?,Price=?,DurationMinutes=?,Capacity=?,AvailabilityStatus=? " +
                        "WHERE ServiceID=? AND SitterID=?")) {
                    ps.setString(1, name); ps.setString(2, category); ps.setString(3, presetDescription(editPreset));
                    ps.setDouble(4, price); ps.setInt(5, minutes); ps.setInt(6, capacity); ps.setString(7, availability);
                    ps.setInt(8, id); ps.setInt(9, userId);
                    if (ps.executeUpdate() == 0) throw new Exception("That service was not found.");
                }
                audit(conn, userId, "UPDATE_SERVICE", "Updated service " + id + " (" + name + "), now " + availability);
                message = "Service updated.";
            }
        } catch (Exception e) { error = e.getMessage(); }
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
    <p class="hint">Choose one of the standard service types. You only need to set your price and capacity; the duration and description are standardized for clear booking requests.</p>
    <form method="post" class="form-grid">
      <input type="hidden" name="action" value="add">
      <label class="wide">Service type <select name="preset" required><% for (String p : SERVICE_PRESETS) { %><option value="<%= p %>"><%= esc(presetLabel(p)) %></option><% } %></select></label>
      <label>Price ($) <input name="price" type="number" min="0" step="0.01" required></label>
      <label>Bookings at once <input name="capacity" type="number" min="1" value="1" required></label>
      <div class="wide"><button class="btn btn-primary" type="submit">Add service</button></div>
    </form>
  </section>
  <% } %>

  <h2 class="section-title"><%= sitterUser ? "My services" : "Available services" %></h2>
  <div class="cards">
<%
    String serviceSql = sitterUser
        ? "SELECT sv.*, st.BusinessName, st.ServiceArea FROM Service sv JOIN Sitter st ON st.UserID=sv.SitterID WHERE sv.SitterID=? ORDER BY sv.ServiceName"
        : "SELECT sv.*, st.BusinessName, st.ServiceArea FROM Service sv JOIN Sitter st ON st.UserID=sv.SitterID WHERE sv.AvailabilityStatus='AVAILABLE' AND sv.SitterID=(SELECT MIN(UserID) FROM Sitter) ORDER BY sv.ServiceName";
    int serviceCount = 0;
    try (Connection conn = openConnection(application); PreparedStatement ps = conn.prepareStatement(serviceSql)) {
        if (sitterUser) ps.setInt(1, userId);
        try (ResultSet rs = ps.executeQuery()) {
            while (rs.next()) {
                serviceCount++;
                boolean available = "AVAILABLE".equals(rs.getString("AvailabilityStatus"));
%>
    <article class="card">
      <h3><%= esc(rs.getString("ServiceName")) %>
        <% if (sitterUser && !available) { %><span class="chip chip-cancelled">Inactive</span><% } %></h3>
      <p class="card-meta">
        Provider: <strong><%= esc(rs.getString("BusinessName")) %></strong> · <%= esc(label(rs.getString("Category"))) %> · $<%= String.format("%.2f", rs.getDouble("Price")) %>
        · <%= esc(durationText(rs.getString("Category"), rs.getInt("DurationMinutes"))) %> · up to <%= rs.getInt("Capacity") %> booking<%= rs.getInt("Capacity") == 1 ? "" : "s" %> at a time
      </p>
      <% if (rs.getString("Description") != null) { %><p><%= esc(rs.getString("Description")) %></p><% } %>

      <% if (sitterUser) { %>
      <details>
        <summary>Edit</summary>
        <form method="post" class="form-grid">
          <input type="hidden" name="action" value="update">
          <input type="hidden" name="id" value="<%= rs.getInt("ServiceID") %>">
          <label class="wide">Service type <select name="preset" required>
            <% for (String p : SERVICE_PRESETS) { %><option value="<%= p %>" <%= presetCategory(p).equals(rs.getString("Category")) && presetMinutes(p) == rs.getInt("DurationMinutes") ? "selected" : "" %>><%= esc(presetLabel(p)) %></option><% } %>
          </select></label>
          <label>Price ($) <input name="price" type="number" min="0" step="0.01" value="<%= rs.getBigDecimal("Price") %>" required></label>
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
