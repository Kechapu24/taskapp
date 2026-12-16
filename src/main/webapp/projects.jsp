<%@ page language="java" contentType="text/html; charset=UTF-8"
	pageEncoding="UTF-8"%>
<%@ page import="java.sql.*"%>
<%@ include file="common/mode.jsp"%>
<jsp:include page="common/theme.jsp" />

<%
// 文字化け防止
request.setCharacterEncoding("UTF-8");

// データベース接続情報
String url = "jdbc:postgresql://172.16.1.119:5432/taskapp";
String dbUser = "taskuser";
String dbPassword = "taskpass";

// ==========================================
// 【新機能】タスク・プロジェクトの裏側処理 (JavaScriptから非同期で呼ばれるAPI)
// ==========================================
String action = request.getParameter("action");
if (action != null) {
	try {
		Class.forName("org.postgresql.Driver");
		Connection conn = DriverManager.getConnection(url, dbUser, dbPassword);

		// ① タスク一覧の取得（横並び表示用にカード形式で出力）
		if ("getTasks".equals(action)) {

	String pId = request.getParameter("projectId");

	String sql = "SELECT t.task_id, " + "t.task_name, " + "t.status, "
			+ "TO_CHAR(t.due_date, 'YYYY-MM-DD') AS fmt_due_date, "

			+ "(SELECT COUNT(*) FROM comment c " + "WHERE c.task_id = t.task_id) AS comment_count, "

			+ "(SELECT COUNT(*) FROM attachment a " + "WHERE a.task_id = t.task_id) AS attachment_count "

			+ "FROM task t " + "JOIN project p ON p.project_id = t.project_id " + "WHERE t.project_id = ? "
			+ (activeOrgId == null
					? "AND p.user_id = ? AND p.org_id IS NULL "
					: "AND p.org_id = ? AND p.user_id IS NULL ")
			+ "ORDER BY t.task_id ASC";

	PreparedStatement pstmt = conn.prepareStatement(sql);
	pstmt.setInt(1, Integer.parseInt(pId));
	pstmt.setInt(2, activeOrgId == null ? loginUserId : activeOrgId);
	ResultSet rs = pstmt.executeQuery();

	boolean hasTask = false;
	while (rs.next()) {
		hasTask = true;
		int taskId = rs.getInt("task_id");
		String taskName = rs.getString("task_name");
		String status = rs.getString("status");
		String dueDate = rs.getString("fmt_due_date");

		long commentCount = rs.getLong("comment_count");
		long attachmentCount = rs.getLong("attachment_count");

		if (dueDate == null)
			dueDate = "";
		if (status == null)
			status = "未着手";

		String dateStr = dueDate;
		if (!dateStr.isEmpty()) {
			dateStr = dateStr.replace("-", "/");
		}

		boolean isChecked = "完了".equals(status);

		out.print("<div class='horizontal-task-card'>");
		out.print("<div class='htc-left'>");
		out.print("<input type='checkbox' class='task-check' onchange='toggleTask(" + taskId
				+ ", this.checked, \"" + pId + "\")' " + (isChecked ? "checked" : "") + ">");
		out.print("<span class='htc-name " + (isChecked ? "completed-task" : "") + "'>" + taskName + "</span>");
		out.print("</div>");

		out.print("<div class='htc-right'>");
		
		// コメント・添付ファイルボタン
		out.print("<div class='htc-activity-actions'>");

		// コメント
		out.print(
		        "<button type='button' "
		        + "class='task-activity-button' "
		        + "title='コメント' "
		        + "aria-label='コメント " + commentCount + "件' "
		        + "data-open-task-activity='comment' "
		        + "data-task-id='" + taskId + "'>"

		        + "<svg class='task-action-icon' aria-hidden='true'>"
		        + "<use href='" + request.getContextPath()
		        + "/icons/task.svg#comment'></use>"
		        + "</svg>"

		        + "<span>" + commentCount + "</span>"
		        + "</button>"
		);

		// 添付ファイル
		out.print(
		        "<button type='button' "
		        + "class='task-activity-button' "
		        + "title='添付ファイル' "
		        + "aria-label='添付ファイル " + attachmentCount + "件' "
		        + "data-open-task-activity='attachment' "
		        + "data-task-id='" + taskId + "'>"

		        + "<svg class='task-action-icon' aria-hidden='true'>"
		        + "<use href='" + request.getContextPath()
		        + "/icons/task.svg#attachment'></use>"
		        + "</svg>"

		        + "<span>" + attachmentCount + "</span>"
		        + "</button>"
		);

		out.print("</div>");
		
		if (!dateStr.isEmpty()) {
			out.print("<span class='htc-info'>📅 " + dateStr + "</span>");
		}
		out.print("<button class='task-menu-trigger' onclick='toggleTaskMenu(this)'>⋮</button>");
		out.print("<div class='task-dropdown-menu'>");
		out.print("<button class='dropdown-detail-item' " + "onclick='TaskModal.open({" + "mode:\"detail\","
				+ "taskId:" + taskId + "})'>詳細</button>");
		out.print("<button class='dropdown-edit-item' " + "onclick='TaskModal.open({" + "mode:\"edit\","
				+ "taskId:" + taskId + "," + "returnTo:\"projects\"" + "})'>編集</button>");
		out.print("<button class='dropdown-delete-item' onclick='openDeleteModal(" + taskId + ", \""
				+ taskName.replace("\"", "&quot;") + "\")'>削除</button>");
		out.print("</div>");
		out.print("</div>");

		out.print("</div>");
	}
	if (!hasTask) {
		out.print(
				"<div style='padding: 20px; color: var(--ui-muted); text-align: center; width: 100%;'>タスクはまだ登録されていません。</div>");
	}
	rs.close();
	pstmt.close();
		}
		// ③ タスクのチェック状態更新
		else if ("toggleTask".equals(action)) {
	String tId = request.getParameter("taskId");
	boolean isChecked = Boolean.parseBoolean(request.getParameter("isChecked"));
	String newStatus = isChecked ? "完了" : "未着手";

	String sql = "UPDATE task SET status = ? WHERE task_id = ?";
	PreparedStatement pstmt = conn.prepareStatement(sql);
	pstmt.setString(1, newStatus);
	pstmt.setInt(2, Integer.parseInt(tId));
	pstmt.executeUpdate();
	pstmt.close();
		}
		// ④ タスクの削除
		else if ("deleteTask".equals(action)) {
	String tId = request.getParameter("taskId");
	int taskIdInt = Integer.parseInt(tId);

	PreparedStatement delAssignee = conn.prepareStatement("DELETE FROM task_assignee WHERE task_id = ?");
	delAssignee.setInt(1, taskIdInt);
	delAssignee.executeUpdate();
	delAssignee.close();

	String sql = "DELETE FROM task WHERE task_id = ?";
	PreparedStatement pstmt = conn.prepareStatement(sql);
	pstmt.setInt(1, taskIdInt);
	pstmt.executeUpdate();
	pstmt.close();
		}
		// ⑤ プロジェクトの削除
		else if ("deleteProject".equals(action)) {
	String pId = request.getParameter("projectId");
	int projectId = Integer.parseInt(pId);

	PreparedStatement pstmtAssignee = conn.prepareStatement(
			"DELETE FROM task_assignee WHERE task_id IN (SELECT task_id FROM task WHERE project_id = ?)");
	pstmtAssignee.setInt(1, projectId);
	pstmtAssignee.executeUpdate();
	pstmtAssignee.close();

	PreparedStatement pstmtTask = conn.prepareStatement("DELETE FROM task WHERE project_id = ?");
	pstmtTask.setInt(1, projectId);
	pstmtTask.executeUpdate();
	pstmtTask.close();

	PreparedStatement pstmtProj = conn.prepareStatement("DELETE FROM project WHERE project_id = ?");
	pstmtProj.setInt(1, projectId);
	pstmtProj.executeUpdate();
	pstmtProj.close();
		}
		conn.close();
	} catch (Exception e) {
		e.printStackTrace();
	}
	return;
}

// ==========================================
// プロジェクトの追加（DBへのINSERT）処理
// ==========================================
if ("POST".equalsIgnoreCase(request.getMethod()) && request.getParameter("newProjectName") != null) {
	String newProjectName = request.getParameter("newProjectName");
	if (!newProjectName.trim().isEmpty()) {
		try {
	Class.forName("org.postgresql.Driver");
	Connection conn = DriverManager.getConnection(url, dbUser, dbPassword);

	String sql = "INSERT INTO project " + "(project_name, description, user_id, org_id) "
			+ "VALUES (?, ?, ?, ?)";

	PreparedStatement pstmt = conn.prepareStatement(sql);

	pstmt.setString(1, newProjectName);
	pstmt.setString(2, "");

	if (activeOrgId == null) {

		// 個人モード
		pstmt.setInt(3, loginUserId);
		pstmt.setNull(4, Types.INTEGER);

	} else {

		// 団体モード
		pstmt.setNull(3, Types.INTEGER);
		pstmt.setInt(4, activeOrgId);
	}

	pstmt.executeUpdate();
	pstmt.close();
	conn.close();
		} catch (Exception e) {
	e.printStackTrace();
		}

		response.sendRedirect("projects.jsp");
		return;
	}
}
%>

<!DOCTYPE html>
<html lang="ja">
<head>
<meta charset="UTF-8">
<meta name="viewport" content="width=device-width, initial-scale=1.0">
<title>タスク管理アプリ - プロジェクト一覧</title>
<link rel="stylesheet" href="css/common.css">
<link rel="stylesheet" href="css/project.css">
<link rel="stylesheet" href="css/assignee-editor.css">
<link rel="stylesheet" href="css/task-modal.css">

<script src="js/assignee-editor.js" defer></script>
<script src="js/tag-editor.js" defer></script>
<script src="js/task-modal.js" defer></script>

</head>
<body class="${themeValue}-theme font-${themeFontSize}"
	style="--custom-bg-color: ${themeBgColor};
             --custom-text-color: ${themeTextColor};">

	<%
	request.setAttribute("pageTitle", "プロジェクト一覧");
	request.setAttribute("currentPage", "projects");
	%>

	<div class="app-container">

		<%@ include file="common/sidebar.jsp"%>

		<main class="main-content">

			<%@ include file="common/header.jsp"%>

			<!-- 画面上下分割コンテナ -->
			<div class="split-container" id="splitContainer">
				<!-- 上半分：プロジェクトの進捗一覧 -->
				<div class="top-project-section" id="topSection">
					<div class="top-section-header">
						<h2 class="top-section-title">プロジェクトの進捗一覧</h2>
						<div class="sort-container">
							<span>並び替え：</span> <select class="sort-select" id="sortSelect"
								onchange="sortProjects()">
								<option value="newest">更新日 (新しい順)</option>
								<option value="name">プロジェクト名</option>
								<option value="progressDesc">進捗率の高い順</option>
							</select>
						</div>
					</div>

					<div class="project-list-vertical" id="projectList">
						<%
						boolean isFirst = true;

						try {
							Class.forName("org.postgresql.Driver");
							Connection connSelect = DriverManager.getConnection(url, dbUser, dbPassword);

							String sqlSelect = "SELECT p.project_id, p.project_name, " + "COUNT(t.task_id) AS total_tasks, "
							+ "SUM(CASE WHEN t.status = '完了' " + "THEN 1 ELSE 0 END) AS checked_tasks " + "FROM project p "
							+ "LEFT JOIN task t " + "ON p.project_id = t.project_id "
							+ (activeOrgId == null
									? "WHERE p.user_id = ? AND p.org_id IS NULL "
									: "WHERE p.org_id = ? AND p.user_id IS NULL ")
							+ "GROUP BY p.project_id, p.project_name " + "ORDER BY p.project_id DESC";

							PreparedStatement stmtSelect = connSelect.prepareStatement(sqlSelect);

							stmtSelect.setInt(1, activeOrgId == null ? loginUserId : activeOrgId);

							ResultSet rs = stmtSelect.executeQuery();

							while (rs.next()) {
								int dbProjectId = rs.getInt("project_id");
								String projectName = rs.getString("project_name");
								int totalTasks = rs.getInt("total_tasks");
								int checkedTasks = rs.getInt("checked_tasks");

								int percent = (totalTasks > 0) ? (int) Math.round(((double) checkedTasks / totalTasks) * 100.0) : 0;

								String statusText = "未着手";
								String statusClass = "not-started";
								if (percent == 100) {
							statusText = "完了";
							statusClass = "completed";
								} else if (percent > 0) {
							statusText = "進行中";
							statusClass = "in-progress";
								}

								String domId = "db_proj_" + dbProjectId;
								boolean activeClass = isFirst;
								if (isFirst) {
							isFirst = false;
								}
						%>
						<div
							class="project-card <%=activeClass ? "active-project" : ""%> <%=(percent == 100) ? "completed-project" : ""%>"
							id="card_<%=dbProjectId%>" data-id="<%=domId%>"
							data-raw-id="<%=dbProjectId%>" data-name="<%=projectName%>"
							data-progress="<%=percent%>"
							onclick="selectProject('<%=dbProjectId%>', '<%=projectName.replace("'", "\\'")%>', this)">
							<div class="project-info-block">
								<div class="project-left-group">
									<span class="project-folder-icon">📁</span> <span
										class="project-title"><%=projectName%></span>
								</div>
								<div class="progress-container">
									<div class="progress-bar-bg">
										<div class="progress-bar-fill" id="fill_<%=domId%>"
											style="width: <%=percent%>%;"></div>
									</div>
								</div>
								<div class="project-right-group">
									<span class="project-percent-badge" id="badge_<%=domId%>"><%=percent%>%</span>
									<span class="status-badge <%=statusClass%>"
										id="badge_status_<%=domId%>"><%=statusText%></span>
									<button class="project-menu-trigger"
										onclick="event.stopPropagation(); toggleProjectMenu(this);">⋮</button>
									<div class="project-dropdown-menu">
										<button class="dropdown-delete-item"
											onclick="event.stopPropagation(); openProjectDeleteModal('<%=dbProjectId%>', '<%=projectName.replace("'", "\\'")%>')">削除</button>
									</div>
								</div>
							</div>
						</div>
						<%
						}
						rs.close();
						stmtSelect.close();
						connSelect.close();
						} catch (Exception e) {
						out.println("<p style='color:red; font-weight:bold;'>DBエラー：" + e.getMessage() + "</p>");
						}
						%>
					</div>
				</div>

				<!-- 上下リサイズ用のバー -->
				<div class="splitter" id="splitter"></div>

				<!-- 下半分：選択されたプロジェクトのタスク一覧表示エリア -->
				<div class="bottom-task-section">
					<div class="bottom-task-header">
						<h2 id="bottomProjectTitle">タスク一覧</h2>
						<div class="bottom-header-actions">
							<button class="btn-primary-custom custom-theme-accent"
								onclick="addNewTask()">+ タスクを追加</button>
							<button class="btn-secondary-custom"
								onclick="alert('マイタスクに追加機能')">+ マイタスクに追加</button>
						</div>
					</div>
					<div class="bottom-task-body" id="taskContainer">
						<!-- 非同期で横2列のタスクカードが読み込まれます -->
					</div>
				</div>
			</div>

			<!-- プロジェクト追加用モーダル -->
			<div id="projectModal" class="modal-overlay">
				<div class="modal-content" style="width: 450px;">
					<h3>プロジェクトの追加</h3>

					<div class="modal-form-group">
						<label>プロジェクト名 <span style="color: red;">*</span></label> <input
							type="text" id="modalProjectName" placeholder="例：新システム開発プロジェクト">
					</div>

					<div class="modal-actions">
						<button class="btn-cancel" onclick="closeProjectModal()">キャンセル</button>
						<button class="btn-save custom-theme-accent"
							onclick="submitNewProject()">保存</button>
					</div>
				</div>
			</div>

			<!-- タスク削除確認用モーダル -->
			<div id="deleteModal" class="modal-overlay">
				<div class="modal-content delete-modal-content">
					<h3>タスクの削除</h3>
					<p id="deleteMessage" style="margin: 15px 0 25px 0;"></p>
					<div class="modal-actions"
						style="text-align: center; border-top: none; padding-top: 0; margin-top: 0;">
						<button class="btn-cancel" onclick="closeDeleteModal()">キャンセル</button>
						<button class="btn-delete-confirm" onclick="executeDeleteTask()">削除する</button>
					</div>
				</div>
			</div>

			<!-- プロジェクト削除確認用モーダル -->
			<div id="projectDeleteModal" class="modal-overlay">
				<div class="modal-content delete-modal-content">
					<h3>プロジェクトの削除</h3>
					<p id="projectDeleteMessage" style="margin: 15px 0 25px 0;"></p>
					<div class="modal-actions"
						style="text-align: center; border-top: none; padding-top: 0; margin-top: 0;">
						<button class="btn-cancel" onclick="closeProjectDeleteModal()">キャンセル</button>
						<button class="btn-delete-confirm"
							onclick="executeDeleteProject()">削除する</button>
					</div>
				</div>
			</div>

			<script>
				let currentProjectCard = null;
				let currentRawProjectId = null;
				let targetTaskIdForDelete = null;
				let targetProjectIdForDelete = null;

				// 上下リサイズ機能
				const splitter = document.getElementById('splitter');
				const topSection = document.getElementById('topSection');
				const splitContainer = document.getElementById('splitContainer');
				let isDragging = false;

				splitter.addEventListener('mousedown', (e) => {
					isDragging = true;
					splitter.classList.add('dragging');
					document.body.style.cursor = 'row-resize';
					e.preventDefault();
				});

				window.addEventListener('mousemove', (e) => {
					if (!isDragging) return;
					const containerRect = splitContainer.getBoundingClientRect();
					const newHeight = e.clientY - containerRect.top;
					const totalHeight = containerRect.height;
					
					if (newHeight > 100 && newHeight < totalHeight - 100) {
						const percentage = (newHeight / totalHeight) * 100;
						topSection.style.height = percentage + '%';
					}
				});

				window.addEventListener('mouseup', () => {
					if (isDragging) {
						isDragging = false;
						splitter.classList.remove('dragging');
						document.body.style.cursor = 'default';
					}
				});

				window.addEventListener('DOMContentLoaded', () => {
					const firstCard = document.querySelector('.project-card');
					if (firstCard) {
						const rawId = firstCard.getAttribute('data-raw-id');
						const title = firstCard.getAttribute('data-name');
						selectProject(rawId, title, firstCard);
					}
					
					document.querySelectorAll('.project-card').forEach(card => {
						if (card.getAttribute("data-progress") === "100") {
							card.classList.add("completed-project");
							const listContainer = document.getElementById("projectList");
							if (!card.hasAttribute("data-original-index")) {
								const cards = Array.from(listContainer.children);
								card.setAttribute("data-original-index", cards.indexOf(card));
							}
							listContainer.appendChild(card);
						}
					});
				});

				function openProjectModal() {
					document.getElementById("modalProjectName").value = "";
					document.getElementById("projectModal").style.display = "flex";
				}

				function closeProjectModal() {
					document.getElementById("projectModal").style.display = "none";
				}

				function submitNewProject() {
					const projectName = document.getElementById("modalProjectName").value;
					if (projectName && projectName.trim() !== "") {
						const form = document.createElement("form");
						form.method = "POST";
						form.action = "projects.jsp";
						const input = document.createElement("input");
						input.type = "hidden";
						input.name = "newProjectName";
						input.value = projectName;
						form.appendChild(input);
						document.body.appendChild(form);
						form.submit();
					} else {
						alert("プロジェクト名を入力してください。");
					}
				}

				function sortProjects() {
					const sortType = document.getElementById("sortSelect").value;
					const listContainer = document.getElementById("projectList");
					const cards = Array.from(listContainer.getElementsByClassName("project-card"));

					const activeCards = cards.filter(c => c.getAttribute("data-progress") !== "100");
					const completedCards = cards.filter(c => c.getAttribute("data-progress") === "100");

					activeCards.sort((a, b) => {
						if (sortType === "newest") {
							return parseInt(b.getAttribute("data-raw-id")) - parseInt(a.getAttribute("data-raw-id"));
						} else if (sortType === "name") {
							const nameA = a.getAttribute("data-name");
							const nameB = b.getAttribute("data-name");
							return nameA.localeCompare(nameB, 'ja');
						} else if (sortType === "progressDesc") {
							return parseInt(b.getAttribute("data-progress")) - parseInt(a.getAttribute("data-progress"));
						}
						return 0;
					});

					activeCards.forEach(card => listContainer.appendChild(card));
					completedCards.forEach(card => listContainer.appendChild(card));
				}

				function selectProject(rawProjectId, projectName, cardElement) {
					document.querySelectorAll('.project-card').forEach(c => c.classList.remove('active-project'));
					if (cardElement) {
						cardElement.classList.add('active-project');
						currentProjectCard = cardElement;
					}
					
					currentRawProjectId = rawProjectId;
					document.getElementById("bottomProjectTitle").innerText = projectName + "のタスク";
					document.getElementById("taskContainer").innerHTML = '<div style="padding: 20px; color: var(--ui-muted); text-align: center; width: 100%;">読み込み中...</div>';
					
					loadTasksFromDB();
				}

				function loadTasksFromDB() {
					if (!currentRawProjectId) return;
					
					fetch('projects.jsp?action=getTasks&projectId=' + currentRawProjectId)
						.then(response => response.text())
						.then(html => {
							document.getElementById("taskContainer").innerHTML = html;
							calculateProgressLocal();
						});
				}


				function addNewTask() {

				    if (!currentRawProjectId) {
				        alert("プロジェクトが選択されていません。");
				        return;
				    }

				    TaskModal.open({
				        mode: "add",
				        projectId: currentRawProjectId,
				        status: "未着手",
				        returnTo: "projects"
				    });
				}
				
				function openDeleteModal(taskId, taskName) {
					targetTaskIdForDelete = taskId;
					document.getElementById("deleteMessage").innerText = "「" + taskName + "」を本当に削除しますか？";
					document.getElementById("deleteModal").style.display = "flex";
				}

				function closeDeleteModal() {
					targetTaskIdForDelete = null;
					document.getElementById("deleteModal").style.display = "none";
				}

				function executeDeleteTask() {
					if (!targetTaskIdForDelete) return;
					
					const params = new URLSearchParams();
					params.append('action', 'deleteTask');
					params.append('taskId', targetTaskIdForDelete);
					
					fetch('projects.jsp', {
						method: 'POST',
						body: params
					}).then(() => {
						closeDeleteModal();
						loadTasksFromDB();
					});
				}

				function openProjectDeleteModal(projectId, projectName) {
					targetProjectIdForDelete = projectId;
					document.getElementById("projectDeleteMessage").innerText = "プロジェクト「" + projectName + "」および含まれるすべてのタスクを本当に削除しますか？";
					document.getElementById("projectDeleteModal").style.display = "flex";
				}

				function closeProjectDeleteModal() {
					targetProjectIdForDelete = null;
					document.getElementById("projectDeleteModal").style.display = "none";
				}

				function executeDeleteProject() {
					if (!targetProjectIdForDelete) return;

					const params = new URLSearchParams();
					params.append('action', 'deleteProject');
					params.append('projectId', targetProjectIdForDelete);

					fetch('projects.jsp', {
						method: 'POST',
						body: params
					}).then(() => {
						location.reload();
					});
				}
				
				function toggleTask(taskId, isChecked, projectId) {
					const params = new URLSearchParams();
					params.append('action', 'toggleTask');
					params.append('taskId', taskId);
					params.append('isChecked', isChecked);
					
					fetch('projects.jsp', {
						method: 'POST',
						body: params
					}).then(() => {
						loadTasksFromDB();
					});
				}

				function toggleTaskMenu(buttonElement) {
					const menu = buttonElement.nextElementSibling;
					document.querySelectorAll('.task-dropdown-menu, .project-dropdown-menu').forEach(m => {
						if (m !== menu) m.classList.remove('open');
					});
					menu.classList.toggle('open');
					setTimeout(() => {
						window.addEventListener('click', function closeMenu(e) {
							if (!menu.contains(e.target) && e.target !== buttonElement) {
								menu.classList.remove('open');
								window.removeEventListener('click', closeMenu);
							}
						});
					}, 0);
				}

				function toggleProjectMenu(buttonElement) {
					const menu = buttonElement.nextElementSibling;
					document.querySelectorAll('.task-dropdown-menu, .project-dropdown-menu').forEach(m => {
						if (m !== menu) m.classList.remove('open');
					});
					menu.classList.toggle('open');
					setTimeout(() => {
						window.addEventListener('click', function closeMenu(e) {
							if (!menu.contains(e.target) && e.target !== buttonElement) {
								menu.classList.remove('open');
								window.removeEventListener('click', closeMenu);
							}
						});
					}, 0);
				}

				function calculateProgressLocal() {
					if(!currentProjectCard) return;
					
					const domId = currentProjectCard.getAttribute("data-id");
					const taskContainer = document.getElementById("taskContainer");
					const checkboxes = taskContainer.querySelectorAll(".task-check");
					const totalTasks = checkboxes.length;
					
					let checkedTasks = 0;
					checkboxes.forEach(box => {
						if (box.checked) checkedTasks++;
					});
					
					const percent = totalTasks > 0 ? Math.round((checkedTasks / totalTasks) * 100) : 0;
					const barFill = document.getElementById('fill_' + domId);
					const badgeText = document.getElementById('badge_' + domId);
					const statusBadge = document.getElementById('badge_status_' + domId);
					
					if (barFill) {
						barFill.style.width = percent + '%'; 
						if (badgeText) {
							badgeText.innerText = percent + '%';
						}
						currentProjectCard.setAttribute("data-progress", percent);

						if (statusBadge) {
							statusBadge.className = "status-badge";
							if (percent === 100) {
								statusBadge.innerText = "完了";
								statusBadge.classList.add("completed");
							} else if (percent > 0) {
								statusBadge.innerText = "進行中";
								statusBadge.classList.add("in-progress");
							} else {
								statusBadge.innerText = "未着手";
								statusBadge.classList.add("not-started");
							}
						}

						const listContainer = document.getElementById("projectList");
						if (percent === 100) {
							currentProjectCard.classList.add("completed-project");
							if (!currentProjectCard.hasAttribute("data-original-index")) {
								const cards = Array.from(listContainer.children);
								currentProjectCard.setAttribute("data-original-index", cards.indexOf(currentProjectCard));
							}
							listContainer.appendChild(currentProjectCard);
						} else {
							currentProjectCard.classList.remove("completed-project");
							if (currentProjectCard.hasAttribute("data-original-index")) {
								const originalIndex = parseInt(currentProjectCard.getAttribute("data-original-index"));
								const cards = Array.from(listContainer.children);
								let targetNode = dataOriginalIndexSearch(cards, originalIndex);
								if (targetNode) {
									listContainer.insertBefore(currentProjectCard, targetNode);
								} else {
									listContainer.appendChild(currentProjectCard);
								}
							}
						}
					}
				}

				function dataOriginalIndexSearch(cards, originalIndex) {
					for (let i = 0; i < cards.length; i++) {
						let idx = parseInt(cards[i].getAttribute("data-original-index"));
						if (!isNaN(idx) && idx > originalIndex) {
							return cards[i];
						}
					}
					return null;
				}
			</script>

			<%@ include file="common/footer.jsp"%>

		</main>
	</div>

	<jsp:include page="/task/taskModal.jsp" />

</body>
</html>