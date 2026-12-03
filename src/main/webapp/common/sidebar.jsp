<%@ page pageEncoding="UTF-8"%>

<aside class="sidebar">
	<div class="sidebar-brand">

		<span class="sidebar-brand-label">タスク管理</span>

		<button type="button" id="sidebarToggle" class="sidebar-toggle"
			aria-label="サイドバーを折りたたむ" aria-expanded="true" title="サイドバーを折りたたむ">

			<svg class="sidebar-icon icon-collapse" aria-hidden="true">
            <use
					href="${pageContext.request.contextPath}/icons/sidebar.svg#panel-close" />
        </svg>

			<svg class="sidebar-icon icon-expand" aria-hidden="true">
            <use
					href="${pageContext.request.contextPath}/icons/sidebar.svg#panel-open" />
        </svg>

		</button>

	</div>

	<%
	boolean isLogin = session.getAttribute("loginUser") != null;
	%>


	<ul class="sidebar-menu">

		<%
		if (isLogin) {
		%>

		<li class="menu-item ${currentPage == 'taskboard' ? 'active' : ''}">
			<a href="taskboard.jsp" title="タスクボード" aria-label="タスクボード"> <svg
					class="sidebar-icon" aria-hidden="true">
            <use
						href="${pageContext.request.contextPath}/icons/sidebar.svg#taskboard" />
        </svg> <span class="sidebar-label">タスクボード</span>
		</a>
		</li>

		<li class="menu-item ${currentPage == 'projects' ? 'active' : ''}">
			<a href="projects.jsp" title="プロジェクト" aria-label="プロジェクト"> <svg
					class="sidebar-icon" aria-hidden="true">
            <use
						href="${pageContext.request.contextPath}/icons/sidebar.svg#projects" />
        </svg> <span class="sidebar-label">プロジェクト</span>
		</a>
		</li>

		<li class="menu-item ${currentPage == 'mytasks' ? 'active' : ''}">
			<a href="mytasks.jsp" title="マイタスク" aria-label="マイタスク"> <svg
					class="sidebar-icon" aria-hidden="true">
            <use
						href="${pageContext.request.contextPath}/icons/sidebar.svg#mytasks" />
        </svg> <span class="sidebar-label">マイタスク</span>
		</a>
		</li>

		<li class="menu-item ${currentPage == 'calendar' ? 'active' : ''}">
			<a href="calendar.jsp" title="カレンダー" aria-label="カレンダー"> <svg
					class="sidebar-icon" aria-hidden="true">
            <use
						href="${pageContext.request.contextPath}/icons/sidebar.svg#calendar" />
        </svg> <span class="sidebar-label">カレンダー</span>
		</a>
		</li>

		<li class="menu-item ${currentPage == 'chat' ? 'active' : ''}"><a
			href="chatRoom" title="チャット" aria-label="チャット"> <svg
					class="sidebar-icon" aria-hidden="true">
            <use
						href="${pageContext.request.contextPath}/icons/sidebar.svg#chat" />
        </svg> <span class="sidebar-label">チャット</span>
		</a></li>

		<li
			class="menu-item ${currentPage == 'notifications' ? 'active' : ''}">
			<a href="notifications.jsp" title="通知" aria-label="通知"> <svg
					class="sidebar-icon" aria-hidden="true">
            <use
						href="${pageContext.request.contextPath}/icons/sidebar.svg#notifications" />
        </svg> <span class="sidebar-label">通知</span>
		</a>
		</li>

		<li class="sidebar-divider" aria-hidden="true"></li>

		<li class="menu-item ${currentPage == 'settings' ? 'active' : ''}">
			<a href="settings.jsp" title="設定" aria-label="設定"> <svg
					class="sidebar-icon" aria-hidden="true">
            <use
						href="${pageContext.request.contextPath}/icons/sidebar.svg#settings" />
        </svg> <span class="sidebar-label">設定</span>
		</a>
		</li>

		<li class="menu-item ${currentPage == 'admin' ? 'active' : ''}">
			<a href="admin.jsp" title="管理" aria-label="管理"> <svg
					class="sidebar-icon" aria-hidden="true">
            <use
						href="${pageContext.request.contextPath}/icons/sidebar.svg#admin" />
        </svg> <span class="sidebar-label">管理</span>
		</a>
		</li>

		<li class="sidebar-divider" aria-hidden="true"></li>

		<!-- 開発情報メニュー -->
		<li class="sidebar-dev">
			<button type="button" id="devMenuButton" class="sidebar-dev-button"
				aria-expanded="false" aria-controls="devMenuPopup" aria-label="開発情報"
				title="開発情報">

				<svg class="sidebar-icon" aria-hidden="true">
        <use
						href="${pageContext.request.contextPath}/icons/sidebar.svg#development" />
    </svg>

				<span class="sidebar-label">開発情報</span> <span
					class="sidebar-dev-arrow" aria-hidden="true">›</span>

			</button> <!-- サイドバー右側に開くメニュー -->
			<div id="devMenuPopup" class="sidebar-dev-popup" aria-label="開発情報"
				hidden>

				<h3>開発情報</h3>

				<div class="sidebar-dev-section">
					<p class="sidebar-dev-heading">開発資料</p>

					<a href="member/Higashi/docs.jsp"> 資料・マニュアル </a> <a
						href="https://github.com/Kechapu24/taskapp" target="_blank"
						rel="noopener noreferrer"> ソースコード（GitHub） </a>
				</div>

				<div class="sidebar-dev-section">
					<p class="sidebar-dev-heading">開発メンバー</p>

					<a href="member/sakata/Sakata.jsp">坂田</a> <a
						href="member/Shimizu.jsp">清水</a> <a
						href="member/Higashi/Higashi.jsp">東</a> <a
						href="member/Miyazaki/Miyazaki.jsp">宮崎</a>
				</div>
			</div>
		</li>

		<%
		} else {
		%>

		<li class="menu-item"><a href="login.jsp">ログイン</a></li>

		<%
		}
		%>

	</ul>


	<%-- サイドバーの最下部に、常にユーザー表示を出す
         ログイン中: アイコン付きのユーザーボタン(ホバーで、右側に情報カード)
         未ログイン: これまでの「アカウント情報」ボタン --%>
	<div class="sidebar-user">
		<%
		if (session.getAttribute("loginUser") != null) {
		%>
		<jsp:include page="/common/user_badge.jsp" />

		<%
		}
		%>
	</div>
</aside>


<script>
	(function() {
		const button = document.getElementById('devMenuButton');
		const popup = document.getElementById('devMenuPopup');

		if (!button || !popup)
			return;

		function positionPopup() {
			const rect = button.getBoundingClientRect();

			const left = Math.max(12, Math.min(rect.right + 8,
					window.innerWidth - popup.offsetWidth - 12));

			const top = Math.max(12, Math.min(rect.top, window.innerHeight
					- popup.offsetHeight - 12));

			popup.style.left = left + 'px';
			popup.style.top = top + 'px';
		}

		function closePopup() {
			popup.hidden = true;
			button.setAttribute('aria-expanded', 'false');
		}

		button.addEventListener('click', function() {
			if (!popup.hidden) {
				closePopup();
				return;
			}

			popup.hidden = false;
			button.setAttribute('aria-expanded', 'true');
			positionPopup();
		});

		// メニュー外をクリックしたら閉じる
		document.addEventListener('click',
				function(event) {
					if (!popup.contains(event.target)
							&& !button.contains(event.target)) {
						closePopup();
					}
				});

		// Escapeキーで閉じる
		document.addEventListener('keydown', function(event) {
			if (event.key === 'Escape') {
				closePopup();
			}
		});

		// 画面サイズやスクロールに追従
		window.addEventListener('resize', function() {
			if (!popup.hidden)
				positionPopup();
		});

		document.addEventListener('scroll', function() {
			if (!popup.hidden)
				positionPopup();
		}, true);
	})();
</script>

<script src="${pageContext.request.contextPath}/js/sidebar.js"></script>
<script src="${pageContext.request.contextPath}/js/common.js"></script>
