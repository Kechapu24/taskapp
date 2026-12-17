package servlet;

import java.io.IOException;
import java.sql.SQLException;

import javax.servlet.ServletException;
import javax.servlet.annotation.WebServlet;
import javax.servlet.http.HttpServlet;
import javax.servlet.http.HttpServletRequest;
import javax.servlet.http.HttpServletResponse;
import javax.servlet.http.HttpSession;

import dao.OrgDAO;
import dao.TaskDAO;
import model.User;

@WebServlet("/TaskMoveServlet")
public class TaskMoveServlet extends HttpServlet {

	private static final long serialVersionUID = 1L;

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

		User loginUser = (User) session.getAttribute("loginUser");

		int loginUserId = loginUser.getUserId();

		Integer activeOrgId = (Integer) session.getAttribute("activeOrgId");

		// ====================================
		// 2. CSRF確認
		// ====================================

		String sessionToken = (String) session.getAttribute(
				"taskMoveCsrfToken");

		String requestToken = request.getParameter("csrfToken");

		if (sessionToken == null
				|| !sessionToken.equals(requestToken)) {

			response.sendError(403);

			return;
		}

		// ====================================
		// 3. 操作画面のユーザー・団体確認
		// ====================================

		String currentScope = activeOrgId == null
				? "personal"
				: "org:" + activeOrgId;

		if (!String.valueOf(loginUserId).equals(
				request.getParameter("userId"))
				|| !currentScope.equals(
						request.getParameter("scope"))) {

			response.sendError(409);

			return;
		}

		// ====================================
		// 4. タスクIDの取得
		// ====================================

		int taskId;

		try {

			taskId = Integer.parseInt(
					request.getParameter("taskId"));

			if (taskId <= 0) {

				throw new NumberFormatException();
			}

		} catch (NumberFormatException e) {

			response.sendError(400);

			return;
		}

		// ====================================
		// 5. ステータスの確認
		// ====================================

		String fromStatus = request.getParameter("fromStatus");

		String toStatus = request.getParameter("toStatus");

		if (!isValidStatus(fromStatus)
				|| !isValidStatus(toStatus)
				|| fromStatus.equals(toStatus)) {

			response.sendError(400);

			return;
		}

		try {

			// ================================
			// 6. 団体への所属確認
			// ================================

			if (activeOrgId != null
					&& !new OrgDAO().isUserMemberOfOrg(
							loginUserId,
							activeOrgId)) {

				response.sendError(403);

				return;
			}

			// ================================
			// 7. ステータス更新
			// ================================

			TaskDAO taskDAO = new TaskDAO();

			boolean updated = taskDAO.updateTaskStatusForBoard(
					taskId,
					fromStatus,
					toStatus,
					loginUserId,
					activeOrgId);

			if (!updated) {

				response.sendError(409);

				return;
			}

			// ================================
			// 8. 正常終了
			// ================================

			response.setStatus(
					HttpServletResponse.SC_NO_CONTENT);

		} catch (SQLException | RuntimeException e) {

			log("タスクのステータス更新に失敗", e);

			response.sendError(500);
		}
	}

	/**
	 * 有効なステータスか確認する
	 */
	private boolean isValidStatus(String status) {

		return "未着手".equals(status)
				|| "進行中".equals(status)
				|| "完了".equals(status);
	}
}