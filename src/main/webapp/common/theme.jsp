<%@ page pageEncoding="UTF-8"
    import="java.sql.*,model.User,util.DBConnection"
    trimDirectiveWhitespaces="true" %>
<%

// ログインユーザー情報を取得
User loginUser = (User) session.getAttribute("loginUser");

// セッションから設定を取得
String theme = (String) session.getAttribute("currentTheme");
String bgColor = (String) session.getAttribute("currentBgColor");
String textColor = (String) session.getAttribute("currentTextColor");
String fontSize = (String) session.getAttribute("currentFontSize");

Integer themeUserId = (Integer) session.getAttribute("themeUserId");

// 未ログインの場合は初期設定を使用
if (loginUser == null) {

    theme = "light";
    bgColor = "#ffffff";
    textColor = "#333333";
    fontSize = "medium";

} else {

    int currentUserId = loginUser.getUserId();

    // セッションに設定がない場合、
    // または別のユーザーの設定が残っている場合
    if (theme == null
            || themeUserId == null
            || themeUserId != currentUserId) {

        // 初期設定
        theme = "light";
        bgColor = "#ffffff";
        textColor = "#333333";
        fontSize = "medium";

        // ログインユーザーの設定をDBから取得
        try (
            Connection conn = DBConnection.getConnection();
            PreparedStatement pstmt = conn.prepareStatement(
                "SELECT theme, bg_color, text_color, font_size "
                + "FROM user_settings WHERE user_id = ?"
            )
        ) {

            pstmt.setInt(1, currentUserId);

            try (ResultSet rs = pstmt.executeQuery()) {

                if (rs.next()) {

                    theme = rs.getString("theme");
                    bgColor = rs.getString("bg_color");
                    textColor = rs.getString("text_color");
                    fontSize = rs.getString("font_size");

                }
            }

            // 取得した設定をセッションに保存
            session.setAttribute("currentTheme", theme);
            session.setAttribute("currentBgColor", bgColor);
            session.setAttribute("currentTextColor", textColor);
            session.setAttribute("currentFontSize", fontSize);
            session.setAttribute("themeUserId", currentUserId);

        } catch (Exception e) {
            e.printStackTrace();
        }
    }
}

// 各ページへ設定値を渡す
request.setAttribute("themeValue", theme);
request.setAttribute("themeBgColor", bgColor);
request.setAttribute("themeTextColor", textColor);
request.setAttribute("themeFontSize", fontSize);

%>