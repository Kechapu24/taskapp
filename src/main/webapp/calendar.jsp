<%@ page language="java" contentType="text/html; charset=UTF-8"
	pageEncoding="UTF-8"%>
<%@ page import="java.sql.*"%>
<%@ page import="java.util.*"%>

<%@ include file="common/mode.jsp"%>

<%
request.setCharacterEncoding("UTF-8");
request.setAttribute("currentPage", "calendar");
request.setAttribute("pageTitle", "カレンダー");

// 個人モード・団体モードで共通の絞り込み条件
String scopeCondition;
if (personalMode) {
	scopeCondition = "p.user_id = ? ";
} else {
	scopeCondition = "p.org_id = ? ";
}

String url = "jdbc:postgresql://172.16.1.119:5432/taskapp";
String dbUser = "taskuser";
String dbPassword = "taskpass";

List<Map<String, String>> projList = new ArrayList<>();
List<Map<String, String>> userList = new ArrayList<>();
List<Map<String, String>> taskList = new ArrayList<>();

Connection conn = null;
try {
	Class.forName("org.postgresql.Driver");
	conn = DriverManager.getConnection(url, dbUser, dbPassword);

	// 1. 現在のモードに属するプロジェクトだけ取得
	String projectSql = "SELECT p.project_id, p.project_name " + "FROM project p " + "WHERE " + scopeCondition
	+ "ORDER BY p.project_id ASC";

	String[] colors = {"#1b6ef3", "#20c997", "#fd7e14", "#6f42c1", "#e83e8c"};
	int cIdx = 0;

	try (PreparedStatement pStmt = conn.prepareStatement(projectSql)) {
		pStmt.setInt(1, scopeId);
		try (ResultSet pRs = pStmt.executeQuery()) {
	while (pRs.next()) {
		int id = pRs.getInt("project_id");
		String name = pRs.getString("project_name");
		if (name == null)
			name = "プロジェクト " + id;

		Map<String, String> m = new HashMap<>();
		m.put("id", "proj-" + id);
		m.put("rawId", String.valueOf(id));
		m.put("name", name.replace("\"", "\\\"").replace("'", "\\'"));
		m.put("color", colors[cIdx % colors.length]);
		projList.add(m);
		cIdx++;
	}
		}
	}

	// 2. 担当者一覧を取得
	// 個人モードでは本人、団体モードでは選択中の団体メンバー
	String userSql;
	if (personalMode) {
		userSql = "SELECT u.user_id, u.user_name FROM users u WHERE u.user_id = ? ORDER BY u.user_name";
	} else {
		userSql = "SELECT u.user_id, u.user_name " + "FROM org_member om " + "JOIN users u ON om.user_id = u.user_id "
		+ "WHERE om.org_id = ? " + "ORDER BY CASE WHEN u.user_id = ? THEN 0 ELSE 1 END, u.user_name";
	}

	try (PreparedStatement uStmt = conn.prepareStatement(userSql)) {
		uStmt.setInt(1, scopeId);
		// 団体モードではログイン中のユーザーを担当者一覧の先頭にする
		if (!personalMode) {
	uStmt.setInt(2, loginUserId);
		}
		try (ResultSet uRs = uStmt.executeQuery()) {
	while (uRs.next()) {
		int id = uRs.getInt("user_id");
		String name = uRs.getString("user_name");
		if (name == null)
			name = "ユーザー " + id;

		Map<String, String> m = new HashMap<>();
		m.put("id", String.valueOf(id));
		m.put("name", name.replace("\"", "\\\"").replace("'", "\\'"));
		userList.add(m);
	}
		}
	}

	// 3. 現在のモードに属するプロジェクトのタスクだけ取得
	String taskSql = "SELECT t.*, u.user_name AS u_name, ta.user_id AS u_id " + "FROM task t "
	+ "JOIN project p ON t.project_id = p.project_id " + "LEFT JOIN task_assignee ta ON t.task_id = ta.task_id "
	+ "LEFT JOIN users u ON ta.user_id = u.user_id " + "WHERE " + scopeCondition + "ORDER BY t.task_id ASC";

	Map<Integer, Map<String, Object>> tMapGroup = new LinkedHashMap<>();

	try (PreparedStatement tStmt = conn.prepareStatement(taskSql)) {
		tStmt.setInt(1, scopeId);
		try (ResultSet tRs = tStmt.executeQuery()) {
	while (tRs.next()) {
		int tid = tRs.getInt("task_id");
		int pid = tRs.getInt("project_id");
		String tName = tRs.getString("task_name");
		if (tName == null)
			tName = "タスク " + tid;

		String status = tRs.getString("status");
		String description = tRs.getString("description");
		if (description == null)
			description = "";

		String priority = tRs.getString("priority");
		if (priority == null || priority.isEmpty())
			priority = "中";

		java.sql.Date sDate = tRs.getDate("start_date");
		java.sql.Date dDate = tRs.getDate("due_date");
		String uName = tRs.getString("u_name");
		int uId = tRs.getInt("u_id");

		if (!tMapGroup.containsKey(tid)) {
			Map<String, Object> tm = new HashMap<>();
			tm.put("id", tid);
			tm.put("rawProjectId", pid);
			tm.put("projectId", "proj-" + pid);
			tm.put("name", tName.replace("\"", "\\\"").replace("'", "\\'"));
			tm.put("description", description.replace("\"", "\\\"").replace("'", "\\'").replace("\r", "")
					.replace("\n", "\\n"));
			tm.put("priority", priority);
			tm.put("status", status != null ? status : "");
			tm.put("startDate", sDate != null ? sDate.toString() : "");
			tm.put("dueDate", dDate != null ? dDate.toString() : "");

			List<String> assignees = new ArrayList<>();
			List<Integer> assigneeIds = new ArrayList<>();
			if (uName != null && !uName.isEmpty()) {
				assignees.add(uName);
				assigneeIds.add(uId);
			}
			tm.put("assignees", assignees);
			tm.put("assigneeIds", assigneeIds);
			tMapGroup.put(tid, tm);
		} else if (uName != null && !uName.isEmpty()) {
			@SuppressWarnings("unchecked")
			List<String> assignees = (List<String>) tMapGroup.get(tid).get("assignees");
			@SuppressWarnings("unchecked")
			List<Integer> assigneeIds = (List<Integer>) tMapGroup.get(tid).get("assigneeIds");
			if (!assignees.contains(uName)) {
				assignees.add(uName);
				assigneeIds.add(uId);
			}
		}
	}
		}
	}

	// 4. JavaScriptで扱いやすい形式に変換
	for (Map<String, Object> tm : tMapGroup.values()) {
		@SuppressWarnings("unchecked")
		List<String> assignees = (List<String>) tm.get("assignees");
		@SuppressWarnings("unchecked")
		List<Integer> assigneeIds = (List<Integer>) tm.get("assigneeIds");

		String assigneeStr = assignees.isEmpty() ? "未設定" : String.join(", ", assignees);

		Map<String, String> fm = new HashMap<>();
		fm.put("id", String.valueOf(tm.get("id")));
		fm.put("rawProjectId", String.valueOf(tm.get("rawProjectId")));
		fm.put("projectId", (String) tm.get("projectId"));
		fm.put("name", (String) tm.get("name"));
		fm.put("description", (String) tm.get("description"));
		fm.put("priority", (String) tm.get("priority"));
		fm.put("status", (String) tm.get("status"));
		fm.put("startDate", (String) tm.get("startDate"));
		fm.put("dueDate", (String) tm.get("dueDate"));
		fm.put("assignee", assigneeStr.replace("\"", "\\\"").replace("'", "\\'"));

		StringBuilder idsSb = new StringBuilder();
		for (int i = 0; i < assigneeIds.size(); i++) {
	if (i > 0)
		idsSb.append(",");
	idsSb.append(assigneeIds.get(i));
		}
		fm.put("assigneeIds", idsSb.toString());
		taskList.add(fm);
	}

} catch (Exception e) {
	e.printStackTrace();
} finally {
	if (conn != null) {
		try {
	conn.close();
		} catch (SQLException ex) {
	ex.printStackTrace();
		}
	}
}
%>
<jsp:include page="common/theme.jsp" />
<!DOCTYPE html>
<html lang="ja">
<head>
<meta charset="UTF-8">
<meta name="viewport" content="width=device-width, initial-scale=1.0">
<title>カレンダー</title>
<link rel="stylesheet" href="css/common.css">
<link rel="stylesheet" href="css/calendar.css">
</head>
<body class="${themeValue}-theme font-${themeFontSize}"
	style="--custom-bg-color: ${themeBgColor};
             --custom-text-color: ${themeTextColor};">

	<div class="app-container">
		<%@ include file="common/sidebar.jsp"%>
		<main class="main-content">
			<%@ include file="common/header.jsp"%>
			<div class="content-body" style="padding: 0;">
				<div class="calendar-container">
					<div class="calendar-header">
						<div class="filter-section">
							<div class="filter-group-row2" style="margin-bottom: 5px;">
								<div class="filter-group" style="flex: 1;">
									<span class="filter-label">案件:</span>
									<div id="projectLegends"
										style="display: flex; flex-wrap: wrap; gap: 8px;"></div>
								</div>
								<button type="button"
									class="btn-create-task custom-theme-accent"
									onclick="openCreateModal()">+ 新規タスク作成</button>
							</div>
							<div class="filter-group-row2">
								<div class="filter-group">
									<span class="filter-label">担当者:</span>
									<div id="assigneeLegends"
										style="display: flex; flex-wrap: wrap; gap: 8px;"></div>
								</div>
								<div class="view-switch">
									<button id="btn-today" type="button"
										onclick="changeView('today')">今日</button>
									<button id="btn-week" type="button"
										onclick="changeView('week')">週</button>
									<button id="btn-month" type="button" class="active"
										onclick="changeView('month')">月</button>
								</div>
							</div>
						</div>
						<div class="date-nav-wrapper">
							<button type="button" onclick="changeDate(-1)">&lt;</button>
							<div class="month-nav" id="displayDateText">2026年10月</div>
							<button type="button" onclick="changeDate(1)">&gt;</button>
						</div>
					</div>

					<div id="view-month" class="view-wrapper active">
						<div id="calendarBody" class="grid-body-scroll">
							<div class="grid-header">
								<div class="day-name">月</div>
								<div class="day-name">火</div>
								<div class="day-name">水</div>
								<div class="day-name">木</div>
								<div class="day-name">金</div>
								<div class="day-name saturday">土</div>
								<div class="day-name sunday">日</div>
							</div>
						</div>
					</div>
					<div id="view-week" class="view-wrapper">
						<div class="week-container">
							<div class="week-grid-body">
								<div id="weekHeaderGrid" class="week-grid-header"></div>
								<div class="week-bg-grid-wrapper">
									<div id="weekBgGrid" class="week-bg-grid">
										<div class="week-bg-col"></div>
										<div class="week-bg-col"></div>
										<div class="week-bg-col"></div>
										<div class="week-bg-col"></div>
										<div class="week-bg-col"></div>
										<div class="week-bg-col"></div>
										<div class="week-bg-col"></div>
									</div>
									<div id="weekTaskContainer" class="week-task-container"></div>
								</div>
							</div>
						</div>
					</div>
					<div id="view-today" class="view-wrapper">
						<div id="todayBody" class="today-grid"></div>
					</div>
				</div>
			</div>
			<%@ include file="common/footer.jsp"%>
		</main>
	</div>

	<!-- タスク詳細・編集モーダル -->
	<div id="taskModal" class="modal-overlay" style="display: none;"
		onclick="closeModalOnBackdrop(event)">
		<div class="modal-content">
			<div class="modal-header">
				<div class="modal-tabs">
					<button type="button" id="tabBtnDetail"
						class="modal-tab-btn active" onclick="switchModalTab('detail')">詳細</button>
					<button type="button" id="tabBtnEdit" class="modal-tab-btn"
						onclick="switchModalTab('edit')">編集</button>
				</div>
				<button type="button" class="modal-close" onclick="closeModal()">×</button>
			</div>
			<div class="modal-body">
				<div id="tabPaneDetail" class="tab-pane active">
					<div class="modal-row">
						<strong>タスク名：</strong><span id="modalTaskName"></span>
					</div>
					<div class="modal-row">
						<strong>プロジェクト：</strong><span id="modalProjName"></span>
					</div>
					<div class="modal-row">
						<strong>説明：</strong><span id="modalDesc"></span>
					</div>
					<div class="modal-row">
						<strong>担当者：</strong><span id="modalAssignee"></span>
					</div>
					<div class="modal-row">
						<strong>状態：</strong><span id="modalStatus"></span>
					</div>
					<div class="modal-row">
						<strong>優先度：</strong><span id="modalPriority"></span>
					</div>
					<div class="modal-row">
						<strong>開始日：</strong><span id="modalStartDate"></span>
					</div>
					<div class="modal-row">
						<strong>期限：</strong><span id="modalDueDate"></span>
					</div>
				</div>
				<div id="tabPaneEdit" class="tab-pane">
					<form id="editTaskForm" action="TaskUpdateServlet" method="post">
						<input type="hidden" id="editTaskId" name="taskId">
						<div class="form-group">
							<label>タスク名</label> <input type="text" id="editTaskName"
								name="taskName" class="form-control" required>
						</div>
						<div class="form-group" style="margin-top: 10px;">
							<label>プロジェクト</label> <select id="editProjectId" name="projectId"
								class="form-control">
								<%
								for (Map<String, String> p : projList) {
								%>
								<option value="<%=p.get("rawId")%>"><%=p.get("name")%></option>
								<%
								}
								%>
							</select>
						</div>
						<div class="form-group" style="margin-top: 10px;">
							<label>説明</label>
							<textarea id="editDescription" name="description"
								class="form-control" rows="3"></textarea>
						</div>
						<div class="form-row-2" style="margin-top: 10px;">
							<div class="form-group">
								<label>状態</label> <select id="editStatus" name="status"
									class="form-control">
									<option value="未着手">未着手</option>
									<option value="進行中">進行中</option>
									<option value="完了">完了</option>
								</select>
							</div>
							<div class="form-group">
								<label>優先度</label> <select id="editPriority" name="priority"
									class="form-control">
									<option value="高">高</option>
									<option value="中">中</option>
									<option value="低">低</option>
								</select>
							</div>
						</div>
						<div class="form-row-2" style="margin-top: 10px;">
							<div class="form-group">
								<label>開始日</label> <input type="date" id="editStartDate"
									name="startDate" class="form-control">
							</div>
							<div class="form-group">
								<label>期限</label> <input type="date" id="editDueDate"
									name="dueDate" class="form-control">
							</div>
						</div>
					</form>
				</div>
			</div>
			<div id="modalFooter" class="modal-footer" style="display: none;">
				<button type="button" class="btn-save" onclick="saveTask()">保存する</button>
			</div>
		</div>
	</div>

	<!-- 新規タスク作成モーダル -->
	<div id="createTaskModal" class="modal-overlay" style="display: none;"
		onclick="closeCreateModalOnBackdrop(event)">
		<div class="modal-content">
			<div class="modal-header">
				<h3
					style="margin: 0; font-size: 1.2rem; font-weight: bold; color: var(--ui-text);">タスクの追加</h3>
				<button type="button" class="modal-close"
					onclick="closeCreateModal()">×</button>
			</div>
			<div class="modal-body">
				<form id="createTaskForm" action="TaskCreateServlet" method="post">
					<div class="form-group">
						<label>タスク名 <span style="color: #ef4444;">*</span></label> <input
							type="text" name="taskName" class="form-control"
							placeholder="例：要件定義書の作成" required>
					</div>
					<div class="form-row-2" style="margin-top: 14px;">
						<div class="form-group">
							<label>状態</label> <select name="status" class="form-control">
								<option value="未着手" selected>未着手</option>
								<option value="進行中">進行中</option>
								<option value="完了">完了</option>
							</select>
						</div>
						<div class="form-group">
							<label>優先度</label> <select name="priority" class="form-control">
								<option value="高">高</option>
								<option value="中" selected>中</option>
								<option value="低">低</option>
							</select>
						</div>
					</div>
					<div class="form-row-2" style="margin-top: 14px;">
						<div class="form-group">
							<label>開始日</label> <input type="date" name="startDate"
								class="form-control">
						</div>
						<div class="form-group">
							<label>期限</label> <input type="date" name="dueDate"
								class="form-control">
						</div>
					</div>
					<div class="form-group" style="margin-top: 14px;">
						<label>担当者</label> <select name="userId" class="form-control">
							<option value="">未設定</option>
							<%
							for (Map<String, String> u : userList) {
							%>
							<option value="<%=u.get("id")%>"><%=u.get("name")%></option>
							<%
							}
							%>
						</select>
					</div>
					<div class="form-group" style="margin-top: 14px;">
						<label>プロジェクト</label> <select name="projectId"
							class="form-control" required>
							<%
							for (Map<String, String> p : projList) {
							%>
							<option value="<%=p.get("rawId")%>"><%=p.get("name")%></option>
							<%
							}
							%>
						</select>
					</div>
					<div class="form-group" style="margin-top: 14px;">
						<label>説明</label>
						<textarea name="description" class="form-control" rows="3"
							placeholder="タスクの詳細や備考を入力..."></textarea>
					</div>
				</form>
			</div>
			<div class="modal-footer">
				<button type="button" class="btn-save" onclick="saveNewTask()">作成する</button>
			</div>
		</div>
	</div>

	<!-- 週ごとの隠れタスク一覧ポップアップモーダル -->
	<div id="moreTasksModal" class="modal-overlay" style="display: none;"
		onclick="closeMoreModalOnBackdrop(event)">
		<div class="modal-content" style="width: 420px;">
			<div class="modal-header">
				<h3 style="margin: 0; font-size: 1.05rem; color: var(--ui-text);">該当週のタスク一覧</h3>
				<button type="button" class="modal-close" onclick="closeMoreModal()">×</button>
			</div>
			<div class="modal-body" id="moreTasksBody"
				style="display: flex; flex-direction: column; gap: 8px;">
				<!-- JSで動的生成 -->
			</div>
		</div>
	</div>

	<script>
    const projects = [
        <%for (int i = 0; i < projList.size(); i++) {
	Map<String, String> p = projList.get(i);%>
            { id: "<%=p.get("id")%>", rawId: "<%=p.get("rawId")%>", name: "<%=p.get("name")%>", color: "<%=p.get("color")%>" }<%=(i < projList.size() - 1) ? "," : ""%>
        <%}%>
    ];

    const users = [
        <%for (int i = 0; i < userList.size(); i++) {
		Map<String, String> u = userList.get(i);%>
            { id: "<%=u.get("id")%>", name: "<%=u.get("name")%>" }<%=(i < userList.size() - 1) ? "," : ""%>
        <%}%>
    ];

    const tasks = [
        <%for (int i = 0; i < taskList.size(); i++) {
		Map<String, String> t = taskList.get(i);%>
            {
                id: "<%=t.get("id")%>",
                rawProjectId: "<%=t.get("rawProjectId")%>",
                projectId: "<%=t.get("projectId")%>",
                name: "<%=t.get("name")%>",
                description: "<%=t.get("description")%>",
                priority: "<%=t.get("priority")%>",
                status: "<%=t.get("status")%>",
                assignee: "<%=t.get("assignee")%>",
                startDate: "<%=t.get("startDate")%>",
                dueDate: "<%=t.get("dueDate")%>",
                isCompleted: <%="完了".equals(t.get("status"))%>
            }<%=(i < taskList.size() - 1) ? "," : ""%>
        <%}%>
    ];

    const actualToday = new Date();
    let baseDate = new Date(actualToday);
    let currentView = 'month';
    let activeProjectId = null;
    let activeAssignee = null;

    // 新規作成モーダル制御
    function openCreateModal() {
        document.getElementById('createTaskModal').style.display = 'flex';
    }
    function closeCreateModal() {
        document.getElementById('createTaskModal').style.display = 'none';
    }
    function closeCreateModalOnBackdrop(event) {
        if (event.target.id === 'createTaskModal') closeCreateModal();
    }
    function saveNewTask() {
        const form = document.getElementById('createTaskForm');
        if (form.checkValidity()) form.submit();
        else form.reportValidity();
    }

    function getDateDiffInDays(dateA, dateB) {
        const a = new Date(dateA.getFullYear(), dateA.getMonth(), dateA.getDate());
        const b = new Date(dateB.getFullYear(), dateB.getMonth(), dateB.getDate());
        return Math.round((a - b) / (1000 * 60 * 60 * 24));
    }

    function changeView(view) {
        currentView = view;
        if (view === 'today') baseDate = new Date(actualToday);
        document.querySelectorAll('.view-switch button').forEach(b => b.classList.remove('active'));
        const btn = document.getElementById('btn-' + view);
        if (btn) btn.classList.add('active');
        document.querySelectorAll('.view-wrapper').forEach(el => el.classList.remove('active'));
        const viewEl = document.getElementById('view-' + view);
        if (viewEl) viewEl.classList.add('active');
        renderAll();
    }

    function changeDate(offset) {
        if (currentView === 'month') baseDate.setMonth(baseDate.getMonth() + offset);
        else if (currentView === 'week') baseDate.setDate(baseDate.getDate() + (offset * 7));
        else if (currentView === 'today') baseDate.setDate(baseDate.getDate() + offset);
        renderAll();
    }

    function toggleProjectFilter(projectId) {
        activeProjectId = activeProjectId === projectId ? null : projectId;
        renderAll();
    }

    // 担当者名をクリックすると、その担当者だけに絞り込む。
    // 同じ担当者をもう一度クリックすると解除する。
    function toggleAssigneeFilter(assigneeName) {
        activeAssignee = activeAssignee === assigneeName ? null : assigneeName;
        renderAll();
    }

    function renderAll() {
        try {
            renderFilters();
            updateHeaderDateText();
            if (currentView === 'month') renderMonthView();
            if (currentView === 'week') renderWeekView();
            if (currentView === 'today') renderTodayView();
        } catch (e) {
            console.error("renderAll Error:", e);
        }
    }

    function renderFilters() {
        const projContainer = document.getElementById('projectLegends');
        if (projContainer) {
            projContainer.innerHTML = projects.map(p => {
                const stateClass = activeProjectId ? (activeProjectId === p.id ? 'active' : 'inactive') : '';
                return '<div class="legend-item ' + stateClass + '" onclick="toggleProjectFilter(\'' + p.id + '\')">'
                    + '<span style="color: ' + p.color + '; font-size: 1.1rem; line-height: 1;">■</span>'
                    + '<span>' + p.name + '</span></div>';
            }).join('');
        }

        const assigneeContainer = document.getElementById('assigneeLegends');
        if (assigneeContainer) {
            assigneeContainer.innerHTML = users.map(u => {
                const stateClass = activeAssignee ? (activeAssignee === u.name ? 'active' : 'inactive') : '';
                return '<div class="assignee-item ' + stateClass + '" onclick="toggleAssigneeFilter(\'' + u.name + '\')">'
                    + '<span>' + u.name + '</span></div>';
            }).join('');
        }
    }

    function updateHeaderDateText() {
        const textEl = document.getElementById('displayDateText');
        if (!textEl) return;
        const y = baseDate.getFullYear(), m = baseDate.getMonth() + 1, d = baseDate.getDate();
        if (currentView === 'month') {
            textEl.innerText = y + "年 " + m + "月";
        } else if (currentView === 'week') {
            const wStart = getWeekStart(baseDate);
            const wEnd = new Date(wStart);
            wEnd.setDate(wStart.getDate() + 6);
            textEl.innerText = (wStart.getMonth() + 1) + "月" + wStart.getDate() + "日 〜 " + (wEnd.getMonth() + 1) + "月" + wEnd.getDate() + "日";
        } else if (currentView === 'today') {
            textEl.innerText = y + "年 " + m + "月 " + d + "日";
        }
    }

    function getFilteredTasks() {
        return tasks.filter(task => {
            const matchProj = activeProjectId ? task.projectId === activeProjectId : true;
            const matchAssignee = activeAssignee ? task.assignee.includes(activeAssignee) : true;
            return matchProj && matchAssignee;
        });
    }

    function getTasksForDate(targetDate) {
        const filtered = getFilteredTasks();
        const targetTime = new Date(targetDate).setHours(0, 0, 0, 0);
        return filtered.filter(task => {
            if (!task.startDate || !task.dueDate) return false;
            const st = new Date(task.startDate).setHours(0, 0, 0, 0);
            const en = new Date(task.dueDate).setHours(0, 0, 0, 0);
            return targetTime >= st && targetTime <= en;
        });
    }

    function getTaskStatusClass(task) {
        if (task.isCompleted) return "status-completed";
        if (task.dueDate) {
            const dueDateObj = new Date(task.dueDate);
            dueDateObj.setHours(0, 0, 0, 0);
            const todayObj = new Date(actualToday);
            todayObj.setHours(0, 0, 0, 0);
            if (dueDateObj < todayObj) return "status-overdue";
        }
        return "status-normal";
    }

    function getWeekStart(date) {
        const d = new Date(date);
        let dayOfWeek = d.getDay() - 1;
        if (dayOfWeek < 0) dayOfWeek = 6;
        d.setDate(d.getDate() - dayOfWeek);
        d.setHours(0, 0, 0, 0);
        return d;
    }

    function switchModalTab(tabName) {
        document.querySelectorAll('.modal-tab-btn').forEach(b => b.classList.remove('active'));
        document.querySelectorAll('.tab-pane').forEach(p => p.classList.remove('active'));
        if (tabName === 'detail') {
            document.getElementById('tabBtnDetail').classList.add('active');
            document.getElementById('tabPaneDetail').classList.add('active');
            document.getElementById('modalFooter').style.display = 'none';
        } else {
            document.getElementById('tabBtnEdit').classList.add('active');
            document.getElementById('tabPaneEdit').classList.add('active');
            document.getElementById('modalFooter').style.display = 'flex';
        }
    }

    function openTaskModal(taskId, event) {
        if (event) event.stopPropagation();
        const task = tasks.find(t => t.id === String(taskId));
        if (!task) return;
        const project = projects.find(p => p.id === task.projectId);

        document.getElementById('modalTaskName').innerText = task.name || '（未設定）';
        document.getElementById('modalProjName').innerText = project ? project.name : 'その他';
        document.getElementById('modalDesc').innerText = task.description || '（なし）';
        document.getElementById('modalAssignee').innerText = task.assignee || '未設定';
        document.getElementById('modalStatus').innerText = task.status || '未着手';
        document.getElementById('modalPriority').innerText = task.priority || '中';
        document.getElementById('modalStartDate').innerText = task.startDate || '未設定';
        document.getElementById('modalDueDate').innerText = task.dueDate || '未設定';

        document.getElementById('editTaskId').value = task.id;
        document.getElementById('editTaskName').value = task.name || '';
        document.getElementById('editProjectId').value = task.rawProjectId || '';
        document.getElementById('editDescription').value = task.description || '';
        document.getElementById('editStatus').value = task.status || '未着手';
        document.getElementById('editPriority').value = task.priority || '中';
        document.getElementById('editStartDate').value = task.startDate || '';
        document.getElementById('editDueDate').value = task.dueDate || '';

        switchModalTab('detail');
        document.getElementById('taskModal').style.display = 'flex';
    }

    function closeModal() {
        document.getElementById('taskModal').style.display = 'none';
    }
    function closeModalOnBackdrop(event) {
        if (event.target.id === 'taskModal') closeModal();
    }

    const weekHiddenTasksMap = {};

    function openMoreTasksModal(weekIndex) {
        const list = weekHiddenTasksMap[weekIndex] || [];
        const bodyEl = document.getElementById('moreTasksBody');
        bodyEl.innerHTML = list.map(t => {
            const project = projects.find(p => p.id === t.projectId);
            const projColor = project ? project.color : '#ccc';
            return '<div style="padding: 8px 10px; border: 1px solid var(--ui-border); border-radius: 4px; background: var(--ui-column); cursor: pointer; display: flex; flex-direction: column; gap: 4px;" onclick="closeMoreModal(); openTaskModal(\'' + t.id + '\', event)">'
                + '<div style="font-size:0.75rem; font-weight:bold; color:var(--ui-muted);"><span style="color:' + projColor + ';">■</span> ' + (project ? project.name : 'その他') + '</div>'
                + '<div style="font-size:0.9rem; font-weight:bold; color:var(--ui-text);">' + t.name + '</div>'
                + '<div style="font-size:0.75rem; color:var(--ui-muted);">[期間] ' + t.startDate + ' 〜 ' + t.dueDate + '</div></div>';
        }).join('');
        document.getElementById('moreTasksModal').style.display = 'flex';
    }
    function closeMoreModal() {
        document.getElementById('moreTasksModal').style.display = 'none';
    }
    function closeMoreModalOnBackdrop(event) {
        if (event.target.id === 'moreTasksModal') closeMoreModal();
    }
    function saveTask() {
        const form = document.getElementById('editTaskForm');
        if (form.checkValidity()) form.submit();
        else form.reportValidity();
    }

    function renderMonthView() {
        const gridBody = document.getElementById('calendarBody');
        if (!gridBody) return;
        const headerEl = gridBody.querySelector('.grid-header');
        gridBody.innerHTML = '';
        if (headerEl) gridBody.appendChild(headerEl);

        const filteredTasks = getFilteredTasks();
        let startDate = new Date(baseDate.getFullYear(), baseDate.getMonth(), 1);
        let dayOfWeek = startDate.getDay() - 1;
        if (dayOfWeek < 0) dayOfWeek = 6;
        startDate.setDate(startDate.getDate() - dayOfWeek);
        const MAX_SLOTS = 3;

        for (let w = 0; w < 6; w++) {
            const weekStart = new Date(startDate);
            weekStart.setDate(startDate.getDate() + (w * 7));
            const weekEnd = new Date(weekStart);
            weekEnd.setDate(weekStart.getDate() + 6);
            weekHiddenTasksMap[w] = [];

            let weekHtml = '<div class="week-row">';
            for (let d = 0; d < 7; d++) {
                const cellDate = new Date(weekStart);
                cellDate.setDate(weekStart.getDate() + d);
                const isToday = cellDate.toDateString() === actualToday.toDateString();
                const isCurrentMonth = cellDate.getMonth() === baseDate.getMonth();
                const cellClass = isCurrentMonth ? 'day-cell' : 'day-cell other-month';
                weekHtml += '<div class="' + cellClass + '"><span class="date-number ' + (isToday ? 'today-mark' : '') + '">' + cellDate.getDate() + '</span></div>';
            }

            weekHtml += '<div class="task-bar-container">';
            const slots = Array(7).fill(0);
            filteredTasks.forEach(task => {
                if (!task.startDate || !task.dueDate) return;
                const tStart = new Date(task.startDate);
                const tEnd = new Date(task.dueDate);
                if (tEnd >= weekStart && tStart <= weekEnd) {
                    const drawStartIdx = Math.max(0, getDateDiffInDays(tStart, weekStart));
                    const drawEndIdx = Math.min(6, getDateDiffInDays(tEnd, weekStart));
                    const spanDays = drawEndIdx - drawStartIdx + 1;
                    let slotIndex = 0;
                    while (true) {
                        let fit = true;
                        for (let i = drawStartIdx; i <= drawEndIdx; i++) {
                            if ((slots[i] & (1 << slotIndex)) !== 0) { fit = false; break; }
                        }
                        if (fit) {
                            for (let i = drawStartIdx; i <= drawEndIdx; i++) slots[i] |= (1 << slotIndex);
                            break;
                        }
                        slotIndex++;
                    }
                    if (slotIndex >= MAX_SLOTS) {
                        if (!weekHiddenTasksMap[w].some(t => t.id === task.id)) weekHiddenTasksMap[w].push(task);
                        return;
                    }
                    const project = projects.find(p => p.id === task.projectId);
                    const statClass = getTaskStatusClass(task);
                    weekHtml += '<div class="task-bar ' + statClass + '" '
                        + 'style="left: calc(' + ((drawStartIdx / 7) * 100) + '% + 2px); width: calc(' + ((spanDays / 7) * 100) + '% - 4px); --slot: ' + slotIndex + ';" '
                        + 'onclick="openTaskModal(\'' + task.id + '\', event)">'
                        + '<div class="task-header">'
                        + '<span class="project-square" style="color: ' + (project ? project.color : '#ccc') + ';">■</span>'
                        + '<span class="task-name">' + task.name + '</span></div></div>';
                }
            });
            if (weekHiddenTasksMap[w].length > 0) {
                const hiddenCount = weekHiddenTasksMap[w].length;
                weekHtml += '<div class="more-badge" style="left: 6px; top: ' + (MAX_SLOTS * 24 + 2) + 'px;" onclick="openMoreTasksModal(' + w + ')">+ ' + hiddenCount + ' 件</div>';
            }
            weekHtml += '</div></div>';
            gridBody.innerHTML += weekHtml;
        }
    }

    function renderWeekView() {
        const weekHeaderGrid = document.getElementById('weekHeaderGrid');
        const weekTaskContainer = document.getElementById('weekTaskContainer');
        if (!weekHeaderGrid || !weekTaskContainer) return;
        weekHeaderGrid.innerHTML = '';
        weekTaskContainer.innerHTML = '';

        const weekStart = getWeekStart(baseDate);
        const weekEnd = new Date(weekStart);
        weekEnd.setDate(weekStart.getDate() + 6);
        weekEnd.setHours(23, 59, 59, 999);
        const daysStr = ["月", "火", "水", "木", "金", "土", "日"];

        for (let i = 0; i < 7; i++) {
            const currentDay = new Date(weekStart);
            currentDay.setDate(weekStart.getDate() + i);
            const isToday = currentDay.toDateString() === actualToday.toDateString();
            const isSat = i === 5;
            const isSun = i === 6;
            let colorStyle = isToday ? 'color:var(--calendar-selected-text); font-weight:bold;' : '';
            if (isSat) colorStyle = 'color: var(--saturday-text);';
            if (isSun) colorStyle = 'color: var(--sunday-text);';
            weekHeaderGrid.innerHTML += '<div class="day-name ' + (isSat ? 'saturday' : '') + ' ' + (isSun ? 'sunday' : '') + '" style="' + colorStyle + '">'
                + (currentDay.getMonth() + 1) + '/' + currentDay.getDate() + ' (' + daysStr[i] + ')</div>';
        }

        const filteredTasks = getFilteredTasks();
        const visibleTasks = filteredTasks.filter(task => {
            if (!task.startDate || !task.dueDate) return false;
            const tStart = new Date(task.startDate).setHours(0, 0, 0, 0);
            const tEnd = new Date(task.dueDate).setHours(0, 0, 0, 0);
            return tEnd >= weekStart.getTime() && tStart <= weekEnd.getTime();
        });
        const slots = Array(7).fill(0);
        visibleTasks.forEach(task => {
            const tStart = new Date(task.startDate);
            const tEnd = new Date(task.dueDate);
            const drawStartIdx = Math.max(0, getDateDiffInDays(tStart, weekStart));
            const drawEndIdx = Math.min(6, getDateDiffInDays(tEnd, weekStart));
            const spanDays = drawEndIdx - drawStartIdx + 1;
            let slotIndex = 0;
            while (true) {
                let fit = true;
                for (let i = drawStartIdx; i <= drawEndIdx; i++) {
                    if ((slots[i] & (1 << slotIndex)) !== 0) { fit = false; break; }
                }
                if (fit) {
                    for (let i = drawStartIdx; i <= drawEndIdx; i++) slots[i] |= (1 << slotIndex);
                    break;
                }
                slotIndex++;
            }
            const project = projects.find(p => p.id === task.projectId);
            const statClass = getTaskStatusClass(task);
            const topPos = (slotIndex * 50) + 8;
            weekTaskContainer.innerHTML += '<div class="week-task-bar ' + statClass + '" '
                + 'style="left: calc(' + ((drawStartIdx / 7) * 100) + '% + 2px); width: calc(' + ((spanDays / 7) * 100) + '% - 4px); top: ' + topPos + 'px;" '
                + 'onclick="openTaskModal(\'' + task.id + '\', event)">'
                + '<div class="week-task-title"><span style="color: ' + (project ? project.color : '#ccc') + ';">■</span> ' + task.name + '</div>'
                + '<div class="week-task-info">' + task.assignee + ' | [期間] ' + task.startDate.slice(5).replace('-', '/') + '〜' + task.dueDate.slice(5).replace('-', '/') + '</div></div>';
        });
    }

    function renderTodayView() {
        const todayBody = document.getElementById('todayBody');
        if (!todayBody) return;
        const dayTasks = getTasksForDate(baseDate);
        if (dayTasks.length === 0) {
            todayBody.innerHTML = '<div class="no-task-msg">条件に一致する進行中のタスクはありません</div>';
            return;
        }
        todayBody.innerHTML = dayTasks.map(task => {
            const project = projects.find(p => p.id === task.projectId);
            const projColor = project ? project.color : '#ccc';
            return '<div class="today-card" style="border-left-color: ' + projColor + '; cursor: pointer;" onclick="openTaskModal(\'' + task.id + '\', event)">'
                + '<div class="proj-label"><span style="color: ' + projColor + ';">■</span> ' + (project ? project.name : 'その他') + '</div>'
                + '<h4 class="card-title">' + task.name + '</h4>'
                + '<div class="card-meta"><span>[担当] <b>' + task.assignee + '</b></span>'
                + '<span>[期間] ' + task.startDate.slice(5).replace('-', '/') + ' ～ ' + task.dueDate.slice(5).replace('-', '/') + '</span></div></div>';
        }).join('');
    }

    document.addEventListener('DOMContentLoaded', () => {
        renderAll();
    });
    renderAll();
</script>
</body>
</html>
