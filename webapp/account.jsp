<%@ page contentType="text/html; charset=UTF-8" pageEncoding="UTF-8" %>
<%@ include file="/WEB-INF/jspf/db.jspf" %>
<%
    String role = request.getParameter("role");
    if (!"owner".equals(role) && !"sitter".equals(role)) {
        response.sendRedirect("start.jsp");
        return;
    }
    boolean login = "login".equals(request.getParameter("mode"));
    boolean sitter = "sitter".equals(role);

    String heading = login
        ? (sitter ? "Log in as a pet sitter" : "Log in as a pet owner")
        : (sitter ? "Create your pet sitter account" : "Create your pet owner account");
    String button = login ? "Log in" : "Create account";
    String message = null;
    String error = null;

    if ("POST".equalsIgnoreCase(request.getMethod())) {
        String email = request.getParameter("email");
        String password = request.getParameter("password");
        String name = text(request.getParameter("name"));
        if (email != null) email = email.trim();

        // Role-specific signup details from the design document
        String business = null, bio = null, area = null, emergencyName = null, emergencyPhone = null;
        if (!login) {
            if (name == null) error = "Please enter your full name.";
            else if (name.length() > 100) error = "The name can be at most 100 characters.";
            else if (password == null || password.length() < 8) error = "Please choose a password of at least 8 characters.";
            else if (sitter) {
                business = text(request.getParameter("business"));
                bio = text(request.getParameter("bio"));
                area = text(request.getParameter("area"));
                if (business == null) business = name + " Pet Care";
                if (business.length() > 100) error = "The business name can be at most 100 characters.";
                else if (bio != null && bio.length() > 500) error = "The bio can be at most 500 characters.";
                else if (area != null && area.length() > 100) error = "The service area can be at most 100 characters.";
            } else {
                emergencyName = text(request.getParameter("emergencyName"));
                emergencyPhone = text(request.getParameter("emergencyPhone"));
                if (emergencyName != null && emergencyName.length() > 100) error = "The emergency contact name can be at most 100 characters.";
                else if (emergencyPhone != null && emergencyPhone.length() > 20) error = "The emergency contact phone can be at most 20 characters.";
                else if ((emergencyName == null) != (emergencyPhone == null)) error = "Please give both the emergency contact's name and phone, or leave both blank.";
            }
        }
        try (Connection conn = openConnection(application)) {
            if (login) {
                try (PreparedStatement ps = conn.prepareStatement(
                        "SELECT u.UserID, u.FullName, u.PasswordHash, u.AccountStatus, " +
                        "CASE WHEN EXISTS (SELECT 1 FROM Sitter s WHERE s.UserID=u.UserID) THEN 'sitter' ELSE 'client' END role " +
                        "FROM `User` u WHERE u.Email=?")) {
                    ps.setString(1, email);
                    try (ResultSet rs = ps.executeQuery()) {
                        if (!rs.next() || !verifyPassword(password, rs.getString("PasswordHash"))) {
                            error = "The email or password is incorrect.";
                        } else if (!"ACTIVE".equals(rs.getString("AccountStatus"))) {
                            error = "This account is suspended.";
                        } else if (!role.equals("sitter".equals(rs.getString("role")) ? "sitter" : "owner")) {
                            error = "sitter".equals(rs.getString("role"))
                                ? "This is a pet sitter account. Go back and choose \"Wanna take care of pets?\" to log in."
                                : "This is a pet owner account. Go back and choose \"Own a pet?\" to log in.";
                        } else {
                            session.setMaxInactiveInterval(30 * 60);   // sessions expire after 30 minutes of inactivity
                            session.setAttribute("userId", rs.getInt("UserID"));
                            session.setAttribute("userName", rs.getString("FullName"));
                            session.setAttribute("role", rs.getString("role"));
                            response.sendRedirect("dashboard.jsp");
                            return;
                        }
                    }
                }
            } else if (error == null && sitter && sitterExists(conn)) {
                error = "This business already has its pet sitter account, so sitter sign-up is closed. The sitter can log in instead.";
            } else if (error == null) {
                conn.setAutoCommit(false);
                try (PreparedStatement ps = conn.prepareStatement(
                        "INSERT INTO `User`(FullName,Email,Phone,PasswordHash) VALUES(?,?,?,?)", Statement.RETURN_GENERATED_KEYS)) {
                    ps.setString(1, name);
                    ps.setString(2, email);
                    ps.setString(3, request.getParameter("phone"));
                    ps.setString(4, hashPassword(password));
                    ps.executeUpdate();
                    try (ResultSet keys = ps.getGeneratedKeys()) {
                        keys.next();
                        int newUserId = keys.getInt(1);
                        if (sitter) {
                            try (PreparedStatement sub = conn.prepareStatement("INSERT INTO Sitter(UserID,BusinessName,Bio,ServiceArea) VALUES(?,?,?,?)")) {
                                sub.setInt(1, newUserId); sub.setString(2, business); sub.setString(3, bio); sub.setString(4, area); sub.executeUpdate();
                            }
                        } else {
                            try (PreparedStatement sub = conn.prepareStatement("INSERT INTO Client(UserID,EmergencyContactName,EmergencyContactPhone) VALUES(?,?,?)")) {
                                sub.setInt(1, newUserId); sub.setString(2, emergencyName); sub.setString(3, emergencyPhone); sub.executeUpdate();
                            }
                        }
                    }
                    conn.commit(); conn.setAutoCommit(true);
                    message = "Your account was created. You can now log in.";
                }
            }
        } catch (SQLIntegrityConstraintViolationException e) {
            error = "That email address is already registered.";
        } catch (Exception e) {
            error = hintFor(e) + " (" + e.getMessage() + ")";
        }
    }
%>
<!DOCTYPE html>
<html lang="en">
<head>
  <%@ include file="/WEB-INF/jspf/landing-head.jspf" %>
  <title><%= heading %> | PetCare</title>
</head>
<body class="landing">
<%@ include file="/WEB-INF/jspf/sound.jspf" %>

<main class="page">
  <a class="back" href="start.jsp?mode=<%= login ? "login" : "start" %>">Back</a>

  <div class="account">
    <img class="pet pet-snake" src="assets/img/snake.jpg" alt="A pale snake with drawn-on hands, looking happy">

    <section class="panel">
      <h1 class="page-title"><%= heading %></h1>

      <% if (message != null) { %><p class="notice"><%= esc(message) %></p><% } %>
      <% if (error != null) { %><p class="notice"><%= esc(error) %></p><% } %>
      <form method="post" action="account.jsp?mode=<%= login ? "login" : "start" %>&amp;role=<%= role %>">
        <input type="hidden" name="role" value="<%= role %>">
        <% if (!login) { %>
          <label for="name">Full name</label>
          <input id="name" name="name" type="text" autocomplete="name" required>
          <label for="phone">Phone number</label>
          <input id="phone" name="phone" type="tel" autocomplete="tel">
          <% if (sitter) { %>
          <label for="business">Business name</label>
          <input id="business" name="business" type="text" maxlength="100" placeholder="Leave blank to use your name">
          <label for="area">Service area</label>
          <input id="area" name="area" type="text" maxlength="100" placeholder="For example, San Jose and Santa Clara">
          <label for="bio">Short bio</label>
          <textarea id="bio" name="bio" rows="3" maxlength="500"></textarea>
          <% } else { %>
          <label for="emergencyName">Emergency contact name</label>
          <input id="emergencyName" name="emergencyName" type="text" maxlength="100" autocomplete="off">
          <label for="emergencyPhone">Emergency contact phone</label>
          <input id="emergencyPhone" name="emergencyPhone" type="tel" maxlength="20" autocomplete="off">
          <% } %>
        <% } %>
        <label for="email">Email</label>
        <input id="email" name="email" type="email" autocomplete="email" required>

        <label for="password">Password</label>
        <input id="password" name="password" type="password"
               autocomplete="<%= login ? "current-password" : "new-password" %>" required>

        <button class="btn btn-primary btn-block" type="submit"><%= button %></button>
      </form>

      <p class="switch">
        <% if (login) { %>
          <% if (!sitter) { %>New here? <a href="account.jsp?mode=start&amp;role=<%= role %>">Create an account</a><% } %>
        <% } else { %>
          Already have an account? <a href="account.jsp?mode=login&amp;role=<%= role %>">Log in</a>
        <% } %>
      </p>
    </section>
  </div>
</main>
</body>
</html>
