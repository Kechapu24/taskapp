package servlet;

import java.io.IOException;
import java.sql.SQLException;

import javax.servlet.ServletException;
import javax.servlet.annotation.WebServlet;
import javax.servlet.http.HttpServlet;
import javax.servlet.http.HttpServletRequest;
import javax.servlet.http.HttpServletResponse;
import javax.servlet.http.HttpSession;

import dao.CommentDAO;
import dao.OrgDAO;
import dao.TaskDAO;
import model.TaskFilter;
import model.User;


@WebServlet("/TaskCommentServlet")
public class TaskCommentServlet extends HttpServlet {

    private static final long serialVersionUID = 1L;

    private static final int MAX_COMMENT_LENGTH = 2000;


    @Override
    protected void doPost(
            HttpServletRequest request,
            HttpServletResponse response)
            throws ServletException, IOException {

        request.setCharacterEncoding("UTF-8");


        // ====================================
        // 1. ログイン確認
        // ====================================

        HttpSession session = request.getSession(false);

        if (session == null
                || session.getAttribute("loginUser") == null) {

            response.sendError(401);
            return;
        }

        User loginUser =
                (User) session.getAttribute("loginUser");

        int loginUserId = loginUser.getUserId();

        Integer activeOrgId =
                (Integer) session.getAttribute("activeOrgId");


        // ====================================
        // 2. CSRF確認
        // ====================================

        String sessionToken =
                (String) session.getAttribute(
                        "taskActivityCsrfToken");

        String requestToken =
                request.getParameter("csrfToken");

        if (sessionToken == null
                || !sessionToken.equals(requestToken)) {

            response.sendError(403);
            return;
        }


        // ====================================
        // 3. 操作内容・ID取得
        // ====================================

        String action =
                request.getParameter("action");

        if (!"create".equals(action)
                && !"update".equals(action)
                && !"delete".equals(action)) {

            response.sendError(400);
            return;
        }

        int taskId;
        int commentId = 0;

        try {

            taskId = Integer.parseInt(
                    request.getParameter("taskId"));

            if (taskId <= 0) {
                throw new NumberFormatException();
            }

            if (!"create".equals(action)) {

                commentId = Integer.parseInt(
                        request.getParameter("commentId"));

                if (commentId <= 0) {
                    throw new NumberFormatException();
                }

            }

        } catch (NumberFormatException e) {

            response.sendError(400);
            return;
        }


        // ====================================
        // 4. コメント本文の確認
        // ====================================

        String text =
                request.getParameter("commentText");

        if (!"delete".equals(action)) {

            if (text == null
                    || text.isBlank()
                    || text.length() > MAX_COMMENT_LENGTH) {

                response.sendError(
                        400,
                        "コメントの入力内容が不正です。");

                return;
            }

            text = text.strip();
        }


        try {

            // ====================================
            // 5. 団体への所属確認
            // ====================================

            if (activeOrgId != null
                    && !new OrgDAO().isUserMemberOfOrg(
                            loginUserId,
                            activeOrgId)) {

                response.sendError(403);
                return;
            }


            // ====================================
            // 6. 対象タスクのアクセス範囲確認
            // ====================================

            TaskFilter filter = new TaskFilter();

            filter.setTaskId(taskId);

            TaskDAO taskDAO = new TaskDAO();

            if (taskDAO.getTasksForBoard(
                    loginUserId,
                    activeOrgId,
                    filter).isEmpty()) {

                response.sendError(404);
                return;
            }


            // ====================================
            // 7. コメント操作
            // ====================================

            CommentDAO commentDAO =
                    new CommentDAO();

            int affectedRows;

            switch (action) {

                case "create":

                    affectedRows = commentDAO.insert(
                            taskId,
                            loginUserId,
                            text);

                    break;


                case "update":

                    affectedRows = commentDAO.update(
                            commentId,
                            taskId,
                            loginUserId,
                            text);

                    break;


                case "delete":

                    affectedRows = commentDAO.delete(
                            commentId,
                            taskId,
                            loginUserId);

                    break;


                default:

                    response.sendError(400);
                    return;

            }

            if (affectedRows == 0) {

                response.sendError(404);
                return;
            }

        } catch (SQLException | RuntimeException e) {

            getServletContext().log(
                    "コメント操作エラー", e);

            response.sendError(500);
            return;
        }


        // ====================================
        // 8. 元のページへ戻る
        // ====================================

        String returnTo =
                request.getParameter("returnTo");

        String returnPath;

        if ("mytasks".equals(returnTo)) {

            returnPath = "/mytasks.jsp";

        } else if ("projects".equals(returnTo)) {

            returnPath = "/projects.jsp";

        } else {

            returnPath = "/taskboard.jsp";

        }

        response.sendRedirect(
                request.getContextPath() + returnPath);

    }

}