<%@ page language="java"
    contentType="text/html; charset=UTF-8"
    pageEncoding="UTF-8"%>

<%@ taglib prefix="c"
    uri="http://java.sun.com/jsp/jstl/core"%>
<%@ taglib prefix="fn"
    uri="http://java.sun.com/jsp/jstl/functions"%>

<div class="task-activity"
    data-task-id="${taskData.taskId}"
    data-task-name="${fn:escapeXml(taskData.taskName)}"
    data-project-name="${fn:escapeXml(taskData.projectName)}">

    <!-- タブ切り替え -->
    <div class="task-activity-tabs"
        role="tablist"
        aria-label="コメント・添付ファイル">

        <button type="button"
            role="tab"
            id="activity-comment-tab"
            data-activity-tab="comment"
            aria-controls="activity-comment-panel"
            aria-selected="true">

            <svg class="task-action-icon" aria-hidden="true">
                <use href="${pageContext.request.contextPath}/icons/task.svg#comment"/>
            </svg>

            コメント（<c:out value="${taskData.commentCount}"/>）

        </button>

        <button type="button"
            role="tab"
            id="activity-attachment-tab"
            data-activity-tab="attachment"
            aria-controls="activity-attachment-panel"
            aria-selected="false">

            <svg class="task-action-icon" aria-hidden="true">
                <use href="${pageContext.request.contextPath}/icons/task.svg#attachment"/>
            </svg>

            添付ファイル（<c:out value="${taskData.attachmentCount}"/>）

        </button>

    </div>

    <!-- コメント -->
    <div id="activity-comment-panel"
        role="tabpanel"
        aria-labelledby="activity-comment-tab"
        data-activity-panel="comment">

        <jsp:include page="/task/taskComment.jsp"/>

    </div>

    <!-- 添付ファイル -->
    <div id="activity-attachment-panel"
        role="tabpanel"
        aria-labelledby="activity-attachment-tab"
        data-activity-panel="attachment"
        hidden>

        <jsp:include page="/task/taskAttachment.jsp"/>

    </div>

</div>