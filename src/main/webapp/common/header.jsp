
<%@ page pageEncoding="UTF-8" %>

<header class="content-header">

    <h1 class="page-title">${pageTitle}</h1>

    <% if (session.getAttribute("loginUser") != null) { %>

    <div class="header-notification"
         id="headerNotification"
        data-endpoint="<%= request.getContextPath() %>/notificationUpdates"
		data-read-endpoint="<%= request.getContextPath() %>/notificationRead">

        <button type="button"
                id="notificationBell"
                class="notification-bell"
                aria-label="通知を開く"
                aria-expanded="false">

            <svg viewBox="0 0 24 24"
                 fill="none"
                 stroke="currentColor"
                 stroke-width="2"
                 stroke-linecap="round"
                 stroke-linejoin="round">

                <path d="M18 8a6 6 0 0 0-12 0c0 7-3 7-3 9h18c0-2-3-2-3-9"></path>
                <path d="M10 21h4"></path>

            </svg>

            <span id="notificationBadge"
                  class="notification-badge"
                  hidden>0</span>
        </button>

<div class="notification-dropdown" id="notificationDropdown" hidden>

    <div class="notification-dropdown-header">
        <strong>通知</strong>
        <span id="notificationUnreadText">未読 0件</span>
        <button type="button"
                id="headerMarkAllRead"
                class="notification-header-read-button">
            すべて既読
        </button>
    </div>

    <div class="notification-list" id="notificationList"></div>

</div>

    </div>

    <% } %>

</header>

<% if (session.getAttribute("loginUser") != null) { %>

<div id="notificationToast" class="notification-toast">
    新しい通知があります
</div>

<script>
(function () {

    const root = document.getElementById("headerNotification");

    if (!root) {
        return;
    }

    const endpoint = root.dataset.endpoint;
    const bell = document.getElementById("notificationBell");
    const badge = document.getElementById("notificationBadge");
    const dropdown = document.getElementById("notificationDropdown");
    const list = document.getElementById("notificationList");
    const unreadText = document.getElementById("notificationUnreadText");
    const toast = document.getElementById("notificationToast");
    const headerMarkAllRead =
        document.getElementById("headerMarkAllRead");
    
    let knownIds = null;
    let toastTimer = null;

    function getIcon(type) {
        const icons = {
            TASK_CREATED: "➕",
            TASK_ASSIGNED: "👤",
            STATUS_CHANGED: "🔄",
            TASK_COMPLETED: "✅",
            COMMENT_ADDED: "💬",
            MENTION: "📣",
            COMMENT_REPLY: "↩️",
            PRIORITY_CHANGED: "⚡",
            PROJECT_INVITED: "📩",
            PROJECT_JOINED: "👥",
            PROJECT_LEFT: "🚪",
            PROJECT_REMOVED: "⚠️",
            FILE_ATTACHED: "📎",
            REVIEW_REQUESTED: "📝"
        };

        return icons[type] || "🔔";
    }

    function showToast() {

        toast.classList.add("show");

        clearTimeout(toastTimer);

        toastTimer = setTimeout(function () {
            toast.classList.remove("show");
        }, 3000);
    }

    function createNotification(item) {

        const row = document.createElement("a");

        row.className = "notification-row";

        if (!item.isRead) {
            row.classList.add("unread");
        }

        // タスクIDがある通知はタスクボードの該当タスクへ移動
        if (item.taskId !== null && item.taskId !== undefined
                && Number(item.taskId) > 0) {
            row.href = "<%= request.getContextPath() %>/taskboard.jsp?taskId="
                    + encodeURIComponent(item.taskId);
        } else {
            row.href = "<%= request.getContextPath() %>/notifications.jsp";
        }

        const icon = document.createElement("span");
        icon.className = "notification-row-icon";
        icon.textContent = getIcon(item.type);

        const content = document.createElement("span");
        content.className = "notification-row-content";

        const message = document.createElement("span");
        message.className = "notification-row-message";
        message.textContent = item.message || "新しい通知があります";

        const detail = document.createElement("span");
        detail.className = "notification-row-detail";

        const details = [];

        if (item.taskName) {
            details.push("タスク：" + item.taskName);
        }

        if (item.projectName) {
            details.push("プロジェクト：" + item.projectName);
        }

        detail.textContent = details.join(" / ");

        const date = document.createElement("span");
        date.className = "notification-row-date";
        date.textContent = item.createdAt || "";

        content.appendChild(message);
        content.appendChild(detail);
        content.appendChild(date);

        row.appendChild(icon);
        row.appendChild(content);

        if (!item.isRead) {
            const dot = document.createElement("span");
            dot.className = "notification-row-dot";
            row.appendChild(dot);
        }
        row.dataset.notificationId = item.id;

        row.addEventListener("click", async function(event) {

            event.preventDefault();

            // すでに既読ならそのまま移動
            if (item.isRead) {
                window.location.href = row.href;
                return;
            }

            const params = new URLSearchParams();

            params.append("action", "update");
            params.append("notificationId", item.id);
            params.append("isRead", "true");

            try {

                const response = await fetch(
                    root.dataset.readEndpoint,
                    {
                        method: "POST",
                        credentials: "same-origin",
                        headers: {
                            "Content-Type":
                                "application/x-www-form-urlencoded; charset=UTF-8"
                        },
                        body: params.toString()
                    }
                );

                if (!response.ok) {
                    throw new Error("既読処理に失敗しました。");
                }

                const result = await response.json();

                if (!result.success) {
                    throw new Error("既読処理に失敗しました。");
                }

            } catch (error) {

                console.error(error);

            }

            // taskIdがある場合は該当タスク、ない場合は通知センターへ移動
            window.location.href = row.href;
		});
        return row;
    }

    function updateDisplay(data) {

        const count = Number(data.unreadCount) || 0;

        badge.textContent = count > 99 ? "99+" : count;
        badge.hidden = count === 0;

        unreadText.textContent = "未読 " + count + "件";

        list.replaceChildren();

        if (!data.notifications || data.notifications.length === 0) {

            const empty = document.createElement("div");
            empty.className = "notification-empty";
            empty.textContent = "現在、通知はありません。";

            list.appendChild(empty);

            return;
        }

        data.notifications.forEach(function (item) {
            list.appendChild(createNotification(item));
        });
    }

    async function refreshNotifications() {

        try {

            const response = await fetch(endpoint, {
                method: "GET",
                credentials: "same-origin",
                cache: "no-store"
            });

            if (!response.ok) {
                return;
            }

            const data = await response.json();

            const currentIds = new Set(
                (data.notifications || []).map(function (item) {
                    return item.id;
                })
            );

            // 初回取得ではトーストを出さない
            if (knownIds !== null) {

                let hasNewNotification = false;

                currentIds.forEach(function (id) {
                    if (!knownIds.has(id)) {
                        hasNewNotification = true;
                    }
                });

                if (hasNewNotification) {
                    showToast();
                }
            }

            knownIds = currentIds;

            updateDisplay(data);

        } catch (error) {
            console.error("通知の取得に失敗しました。", error);
        }
    }

    bell.addEventListener("click", function () {

        const isOpen = !dropdown.hidden;

        dropdown.hidden = isOpen;
        bell.setAttribute("aria-expanded", String(!isOpen));

        if (!isOpen) {
            refreshNotifications();
        }
    });

    document.addEventListener("click", function (event) {

        if (!root.contains(event.target)) {
            dropdown.hidden = true;
            bell.setAttribute("aria-expanded", "false");
        }
    });

    document.addEventListener("keydown", function (event) {

        if (event.key === "Escape") {
            dropdown.hidden = true;
            bell.setAttribute("aria-expanded", "false");
        }
    });

    // 初回取得後、15秒ごとに更新
    refreshNotifications();
    setInterval(refreshNotifications, 15000);

})();
headerMarkAllRead.addEventListener("click", async function(event) {

    event.stopPropagation();

    const params = new URLSearchParams();

    params.append("action", "allRead");

    try {

        const response = await fetch(
            root.dataset.readEndpoint,
            {
                method: "POST",
                credentials: "same-origin",
                headers: {
                    "Content-Type":
                        "application/x-www-form-urlencoded; charset=UTF-8"
                },
                body: params.toString()
            }
        );

        if (!response.ok) {
            throw new Error("一括既読に失敗しました。");
        }

        const result = await response.json();

        if (!result.success) {
            throw new Error("一括既読に失敗しました。");
        }

        await refreshNotifications();

    } catch (error) {

        console.error(error);
        alert("通知を既読にできませんでした。");

    }

});
</script>

<% } %>
