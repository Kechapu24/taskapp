
package servlet;

import java.io.IOException;

import javax.servlet.annotation.WebServlet;
import javax.servlet.http.HttpServlet;
import javax.servlet.http.HttpServletRequest;
import javax.servlet.http.HttpServletResponse;
import javax.servlet.http.HttpSession;

import dao.NotificationDAO;
import model.User;

@WebServlet("/notificationRead")
public class NotificationReadServlet extends HttpServlet {

    private final NotificationDAO notificationDAO =
        new NotificationDAO();

    @Override
    protected void doPost(
            HttpServletRequest request,
            HttpServletResponse response)
            throws IOException {

        request.setCharacterEncoding("UTF-8");

        response.setContentType("application/json; charset=UTF-8");
        response.setCharacterEncoding("UTF-8");

        // ログイン確認
        HttpSession session = request.getSession(false);

        if (session == null ||
                !(session.getAttribute("loginUser") instanceof User)) {

            response.setStatus(HttpServletResponse.SC_UNAUTHORIZED);
            response.getWriter().write(
                "{\"success\":false,\"message\":\"ログインしてください\"}"
            );
            return;
        }

        User loginUser =
            (User) session.getAttribute("loginUser");

        int userId = loginUser.getUserId();

        String action = request.getParameter("action");

        try {

            // 全通知を既読にする
            if ("allRead".equals(action)) {

                int updatedCount =
                    notificationDAO.markAllAsRead(userId);

                response.getWriter().write(
                    "{\"success\":true,\"updatedCount\":"
                    + updatedCount + "}"
                );

                return;
            }

            // 個別通知の既読・未読変更
            if ("update".equals(action)) {

                int notificationId;

                try {
                    notificationId = Integer.parseInt(
                        request.getParameter("notificationId")
                    );
                } catch (NumberFormatException e) {
                    response.setStatus(
                        HttpServletResponse.SC_BAD_REQUEST
                    );
                    response.getWriter().write(
                        "{\"success\":false,\"message\":\"通知IDが不正です\"}"
                    );
                    return;
                }

                if (notificationId <= 0) {
                    response.setStatus(
                        HttpServletResponse.SC_BAD_REQUEST
                    );
                    response.getWriter().write(
                        "{\"success\":false,\"message\":\"通知IDが不正です\"}"
                    );
                    return;
                }

                String readValue =
                    request.getParameter("isRead");

                if (!"true".equals(readValue)
                        && !"false".equals(readValue)) {

                    response.setStatus(
                        HttpServletResponse.SC_BAD_REQUEST
                    );
                    response.getWriter().write(
                        "{\"success\":false,\"message\":\"既読状態が不正です\"}"
                    );
                    return;
                }

                boolean isRead =
                    Boolean.parseBoolean(readValue);

                boolean success =
                    notificationDAO.updateReadStatus(
                        userId,
                        notificationId,
                        isRead
                    );

                if (!success) {
                    response.setStatus(
                        HttpServletResponse.SC_NOT_FOUND
                    );
                    response.getWriter().write(
                        "{\"success\":false,\"message\":\"通知が見つかりません\"}"
                    );
                    return;
                }

                response.getWriter().write(
                    "{\"success\":true}"
                );

                return;
            }

            // 不明な操作
            response.setStatus(
                HttpServletResponse.SC_BAD_REQUEST
            );

            response.getWriter().write(
                "{\"success\":false,\"message\":\"操作が不正です\"}"
            );

        } catch (RuntimeException e) {

            getServletContext().log(
                "通知の既読状態変更に失敗しました", e
            );

            if (!response.isCommitted()) {
                response.setStatus(
                    HttpServletResponse.SC_INTERNAL_SERVER_ERROR
                );

                response.getWriter().write(
                    "{\"success\":false,\"message\":\"処理に失敗しました\"}"
                );
            }
        }
    }
}
