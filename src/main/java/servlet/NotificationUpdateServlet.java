
package servlet;

import java.io.IOException;
import java.util.List;

import javax.servlet.annotation.WebServlet;
import javax.servlet.http.HttpServlet;
import javax.servlet.http.HttpServletRequest;
import javax.servlet.http.HttpServletResponse;
import javax.servlet.http.HttpSession;

import dao.NotificationDAO;
import model.Notification;
import model.User;

@WebServlet("/notificationUpdates")
public class NotificationUpdateServlet extends HttpServlet {

    private final NotificationDAO notificationDAO =
            new NotificationDAO();

    @Override
    protected void doGet(
            HttpServletRequest request,
            HttpServletResponse response)
            throws IOException {

        HttpSession session = request.getSession(false);

        if (session == null ||
                !(session.getAttribute("loginUser") instanceof User)) {
            response.sendError(HttpServletResponse.SC_UNAUTHORIZED);
            return;
        }

        User loginUser =
                (User) session.getAttribute("loginUser");

        response.setContentType("application/json; charset=UTF-8");
        response.setCharacterEncoding("UTF-8");
        response.setHeader(
                "Cache-Control",
                "no-cache, no-store, must-revalidate");

        try {
            List<Notification> notifications =
                    notificationDAO.getNotifications(
                            loginUser.getUserId());

            int unreadCount = 0;
            int displayed = 0;

            StringBuilder items = new StringBuilder();

            for (Notification n : notifications) {

                if (!n.isRead()) {
                    unreadCount++;
                }

                // ベルの一覧には最新5件を表示
                if (displayed >= 5) {
                    continue;
                }

                if (displayed > 0) {
                    items.append(",");
                }

                items.append("{")
                    .append("\"id\":").append(n.getNotificationId()).append(",")
                    .append("\"type\":\"").append(escape(n.getType())).append("\",")
                    .append("\"message\":\"").append(escape(n.getMessage())).append("\",")
                    .append("\"taskName\":\"").append(escape(n.getTaskName())).append("\",")
                    .append("\"projectName\":\"").append(escape(n.getProjectName())).append("\",")
                    .append("\"taskId\":").append(n.getTaskId() == null ? "null" : n.getTaskId()).append(",")
                    .append("\"createdAt\":\"")
                    .append(escape(n.getCreatedAt() == null
                            ? "" : n.getCreatedAt().toString()))
                    .append("\",")
                    .append("\"isRead\":").append(n.isRead())
                    .append("}");

                displayed++;
            }

            response.getWriter().write(
                "{\"unreadCount\":" + unreadCount
                + ",\"notifications\":[" + items + "]}"
            );

        } catch (RuntimeException e) {

            getServletContext().log(
                    "通知の自動取得に失敗しました。", e);

            if (!response.isCommitted()) {
                response.sendError(
                        HttpServletResponse.SC_INTERNAL_SERVER_ERROR);
            }
        }
    }

    // JSONに含める文字列をエスケープ
    private String escape(String value) {

        if (value == null) {
            return "";
        }

        StringBuilder result = new StringBuilder();

        for (int i = 0; i < value.length(); i++) {

            char c = value.charAt(i);

            switch (c) {
                case '\\':
                    result.append("\\\\");
                    break;
                case '"':
                    result.append("\\\"");
                    break;
                case '\n':
                    result.append("\\n");
                    break;
                case '\r':
                    result.append("\\r");
                    break;
                case '\t':
                    result.append("\\t");
                    break;
                default:
                    if (c < 0x20) {
                        result.append(String.format("\\u%04x", (int) c));
                    } else {
                        result.append(c);
                    }
            }
        }

        return result.toString();
    }
}
