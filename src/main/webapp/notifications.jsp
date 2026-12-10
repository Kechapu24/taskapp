
<%@ page language="java" contentType="text/html; charset=UTF-8"
    pageEncoding="UTF-8"%>
<%@ page import="java.sql.*" %>
<%@ page import="java.util.List" %>
<%@ page import="dao.NotificationDAO" %>
<%@ page import="model.Notification" %>
<%@ page import="model.User" %>
<%@ page import="util.DBConnection" %>

<jsp:include page="common/theme.jsp" />

<%!
    // HTML出力時のエスケープ
    private String escapeHtml(String value) {
        if (value == null) return "";

        return value
            .replace("&", "&amp;")
            .replace("<", "&lt;")
            .replace(">", "&gt;")
            .replace("\"", "&quot;")
            .replace("'", "&#39;");
    }

    // 通知タイプを日本語表示に変換
    private String getNotificationTitle(String type) {

        if ("TASK_CREATED".equals(type)) return "新しいタスク";
        if ("TASK_ASSIGNED".equals(type)) return "担当者になりました";
        if ("STATUS_CHANGED".equals(type)) return "タスクの状態が変更されました";
        if ("TASK_COMPLETED".equals(type)) return "タスクが完了しました";
        if ("COMMENT_ADDED".equals(type)) return "コメントが追加されました";
        if ("MENTION".equals(type)) return "メンションされました";
        if ("COMMENT_REPLY".equals(type)) return "コメントに返信がありました";
        if ("PRIORITY_CHANGED".equals(type)) return "優先度が変更されました";
        if ("PROJECT_INVITED".equals(type)) return "プロジェクトに招待されました";
        if ("PROJECT_JOINED".equals(type)) return "プロジェクトに参加しました";
        if ("PROJECT_LEFT".equals(type)) return "プロジェクトから退出しました";
        if ("PROJECT_REMOVED".equals(type)) return "プロジェクトから除外されました";
        if ("FILE_ATTACHED".equals(type)) return "ファイルが添付されました";
        if ("REVIEW_REQUESTED".equals(type)) return "レビューを依頼されました";

        return "お知らせ";
    }

    private String getNotificationIcon(String type) {

        if ("TASK_CREATED".equals(type)) return "➕";
        if ("TASK_ASSIGNED".equals(type)) return "👤";
        if ("STATUS_CHANGED".equals(type)) return "🔄";
        if ("TASK_COMPLETED".equals(type)) return "✅";
        if ("COMMENT_ADDED".equals(type)) return "💬";
        if ("MENTION".equals(type)) return "📣";
        if ("PROJECT_INVITED".equals(type)) return "📩";
        if ("PROJECT_JOINED".equals(type)) return "👥";
        if ("PROJECT_LEFT".equals(type)) return "🚪";
        if ("PROJECT_REMOVED".equals(type)) return "⚠️";

        return "🔔";
    }
%>

<%
    request.setAttribute("pageTitle", "通知センター");
    request.setAttribute("currentPage", "notifications");

    User loginUser =
        (User) session.getAttribute("loginUser");

    if (loginUser == null) {
        response.sendError(HttpServletResponse.SC_UNAUTHORIZED);
        return;
    }

    int userId = loginUser.getUserId();

    NotificationDAO notificationDAO =
        new NotificationDAO();

    List<Notification> notifications =
        notificationDAO.getNotifications(userId);

    int unreadCount = 0;

    for (Notification n : notifications) {
        if (!n.isRead()) {
            unreadCount++;
        }
    }
%>

<!DOCTYPE html>
<html lang="ja">

<head>
    <meta charset="UTF-8">
    <meta name="viewport" content="width=device-width, initial-scale=1.0">

    <title>通知センター</title>

    <link rel="stylesheet" href="css/common.css">
    <link rel="stylesheet" href="css/notifications.css">
</head>

<body class="${themeValue}-theme font-${themeFontSize}"
      style="--custom-bg-color: ${themeBgColor};
             --custom-text-color: ${themeTextColor};">

<div class="app-container">

    <%@ include file="common/sidebar.jsp" %>

    <main class="main-content">

        <%@ include file="common/header.jsp" %>

        <div class="content-body">

            <div class="notification-page-header">

                <div>
                    <h2>通知センター</h2>
                    <p>
                        未読通知：
                        <strong id="pageUnreadCount"><%= unreadCount %></strong>件
                    </p>
                </div>

                <button type="button"
                        id="markAllReadButton"
                        class="notification-action-button"
                        <%= unreadCount == 0 ? "disabled" : "" %>>
                    すべて既読にする
                </button>

            </div>

            <div id="notificationPageList">

                <%
                    if (notifications.isEmpty()) {
                %>

                    <div class="notification-empty-page">
                        現在、通知はありません。
                    </div>

                <%
                    }

                    for (Notification notification : notifications) {

                        boolean isRead = notification.isRead();

                        String type = notification.getType();

                        String taskName = notification.getTaskName();
                        String projectName = notification.getProjectName();
                        String message = notification.getMessage();

                        String title = getNotificationTitle(type);
                        String icon = getNotificationIcon(type);
                %>

                <div class="notification-item <%= isRead ? "read" : "unread" %>"
                     data-notification-id="<%= notification.getNotificationId() %>">

                    <span class="notification-icon">
                        <%= icon %>
                    </span>

                    <div class="notification-content">

                        <div class="notification-title">
                            <%= escapeHtml(title) %>
                        </div>

                        <% if (taskName != null && !taskName.isEmpty()) { %>
                            <div class="notification-task">
                                タスク：<%= escapeHtml(taskName) %>
                            </div>
                        <% } %>

                        <% if (projectName != null && !projectName.isEmpty()) { %>
                            <div class="notification-project">
                                プロジェクト：<%= escapeHtml(projectName) %>
                            </div>
                        <% } %>

                        <div class="notification-detail">
                            <%= escapeHtml(message) %>
                        </div>

                        <div class="notification-date">
                            <%= notification.getCreatedAt() == null
                                ? "" : notification.getCreatedAt() %>
                        </div>

                        <div class="notification-status">
                            <%= isRead ? "既読" : "未読" %>
                        </div>

                    </div>

                    <button type="button"
                            class="notification-toggle-button"
                            data-notification-id="<%= notification.getNotificationId() %>"
                            data-is-read="<%= isRead %>">

                        <%= isRead ? "未読に戻す" : "既読にする" %>

                    </button>

                </div>

                <%
                    }
                %>

            </div>

            <hr style="margin: 30px 0;">

            <h2>期限が近いタスク</h2>

            <%
                String deadlineSql =
                    "SELECT t.task_name, t.due_date, p.project_name " +
                    "FROM task t " +
                    "JOIN project p ON t.project_id = p.project_id " +
                    "JOIN task_assignee ta ON t.task_id = ta.task_id " +
                    "WHERE ta.user_id = ? " +
                    "AND t.due_date <= CURRENT_DATE + INTERVAL '3 days' " +
                    "ORDER BY t.due_date ASC";

                boolean deadlineExists = false;

                try (
                    Connection conn = DBConnection.getConnection();
                    PreparedStatement ps = conn.prepareStatement(deadlineSql)
                ) {

                    ps.setInt(1, userId);

                    try (ResultSet rs = ps.executeQuery()) {

                        while (rs.next()) {

                            deadlineExists = true;

                            String taskName = rs.getString("task_name");
                            String projectName = rs.getString("project_name");
                            Date dueDate = rs.getDate("due_date");

                            java.time.LocalDate today =
                                java.time.LocalDate.now();

                            java.time.LocalDate deadline =
                                dueDate.toLocalDate();

                            long days =
                                java.time.temporal.ChronoUnit.DAYS.between(
                                    today, deadline
                                );

                            String deadlineTitle;
                            String deadlineMessage;

                            if (days < 0) {
                                deadlineTitle = "期限を過ぎています";
                                deadlineMessage = "期限を過ぎてから"
                                    + Math.abs(days) + "日経過しています。";

                            } else if (days == 0) {
                                deadlineTitle = "本日が期限です";
                                deadlineMessage = "本日中に対応してください。";

                            } else {
                                deadlineTitle = "期限が近づいています";
                                deadlineMessage = "期限まであと"
                                    + days + "日です。";
                            }
            %>

                <div class="notification-item deadline-item">

                    <span class="notification-icon">⏰</span>

                    <div class="notification-content">

                        <div class="notification-title">
                            <%= deadlineTitle %>
                        </div>

                        <div class="notification-task">
                            タスク：<%= escapeHtml(taskName) %>
                        </div>

                        <div class="notification-project">
                            プロジェクト：<%= escapeHtml(projectName) %>
                        </div>

                        <div class="notification-detail">
                            <%= deadlineMessage %>
                        </div>

                        <div class="notification-date">
                            期限：<%= dueDate %>
                        </div>

                    </div>

                </div>

            <%
                        }
                    }

                } catch (Exception e) {

                    application.log(
                        "期限通知の取得に失敗しました。",
                        e
                    );
            %>

                <div class="notification-item">
                    期限通知の取得に失敗しました。
                </div>

            <%
                }

                if (!deadlineExists) {
            %>

                <p>期限が近いタスクはありません。</p>

            <%
                }
            %>

        </div>

        <%@ include file="common/footer.jsp" %>

    </main>

</div>

<script>
(function () {

    const endpoint =
        "<%= request.getContextPath() %>/notificationRead";

    const list =
        document.getElementById("notificationPageList");

    const allReadButton =
        document.getElementById("markAllReadButton");

    const unreadCount =
        document.getElementById("pageUnreadCount");


    // サーバーへ既読状態の変更を依頼
    async function updateReadStatus(
        notificationId,
        isRead
    ) {

        const params = new URLSearchParams();

        params.append("action", "update");
        params.append("notificationId", notificationId);
        params.append("isRead", isRead);

        const response = await fetch(endpoint, {
            method: "POST",
            credentials: "same-origin",
            headers: {
                "Content-Type":
                    "application/x-www-form-urlencoded; charset=UTF-8"
            },
            body: params.toString()
        });

        if (!response.ok) {
            throw new Error("通知の更新に失敗しました。");
        }

        const result = await response.json();

        if (!result.success) {
            throw new Error(result.message || "更新に失敗しました。");
        }
    }


    // 未読件数を画面上で再計算
    function refreshUnreadCount() {

        const unreadItems =
            list.querySelectorAll(".notification-item.unread");

        unreadCount.textContent = unreadItems.length;

        allReadButton.disabled =
            unreadItems.length === 0;
    }


    // 通知1件の既読・未読を切り替える
    list.addEventListener("click", async function (event) {

        const button =
            event.target.closest(".notification-toggle-button");

        if (!button) {
            return;
        }

        const notificationId =
            button.dataset.notificationId;

        const currentRead =
            button.dataset.isRead === "true";

        const nextRead = !currentRead;

        button.disabled = true;

        try {

            await updateReadStatus(
                notificationId,
                nextRead
            );

            const item = button.closest(".notification-item");

            item.classList.toggle("read", nextRead);
            item.classList.toggle("unread", !nextRead);

            button.dataset.isRead = String(nextRead);

            button.textContent =
                nextRead ? "未読に戻す" : "既読にする";

            item.querySelector(".notification-status").textContent =
                nextRead ? "既読" : "未読";

            refreshUnreadCount();

        } catch (error) {

            alert(error.message);

        } finally {

            button.disabled = false;
        }
    });


    // すべて既読にする
    allReadButton.addEventListener("click", async function () {

        if (!confirm("すべての通知を既読にしますか？")) {
            return;
        }

        allReadButton.disabled = true;

        const params = new URLSearchParams();

        params.append("action", "allRead");

        try {

            const response = await fetch(endpoint, {
                method: "POST",
                credentials: "same-origin",
                headers: {
                    "Content-Type":
                        "application/x-www-form-urlencoded; charset=UTF-8"
                },
                body: params.toString()
            });

            if (!response.ok) {
                throw new Error("一括既読に失敗しました。");
            }

            const result = await response.json();

            if (!result.success) {
                throw new Error("一括既読に失敗しました。");
            }

            const unreadItems =
                list.querySelectorAll(".notification-item.unread");

            unreadItems.forEach(function (item) {

                item.classList.remove("unread");
                item.classList.add("read");

                const button =
                    item.querySelector(".notification-toggle-button");

                button.dataset.isRead = "true";
                button.textContent = "未読に戻す";

                item.querySelector(".notification-status").textContent =
                    "既読";
            });

            refreshUnreadCount();

            alert("すべての通知を既読にしました。");

        } catch (error) {

            alert(error.message);

            allReadButton.disabled = false;
        }
    });

})();
</script>

</body>
</html>
