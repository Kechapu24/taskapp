<%@ page language="java"
    contentType="text/html; charset=UTF-8"
    pageEncoding="UTF-8"%>

<%@ taglib prefix="c"
    uri="http://java.sun.com/jsp/jstl/core"%>
<%@ taglib prefix="fmt"
    uri="http://java.sun.com/jsp/jstl/fmt"%>


<!-- 添付ファイル一覧 -->
<div class="task-activity-list">

    <c:if test="${empty taskAttachments}">

        <div class="task-activity-empty">
            添付ファイルはありません
        </div>

    </c:if>


    <c:forEach var="attachment"
        items="${taskAttachments}">

        <div class="task-activity-item">

            <!-- ファイルアイコン -->
            <span class="task-attachment-icon">

                <svg class="task-action-icon" aria-hidden="true">
                    <use href="${pageContext.request.contextPath}/icons/task.svg#file"/>
                </svg>

            </span>


            <!-- ファイル情報 -->
            <div class="task-activity-main">

                <div class="task-attachment-name">

                    <c:out value="${attachment.fileName}"/>

                </div>

                <div class="task-activity-meta">

                    <c:out value="${attachment.userName}"/>

                    ・

                    <fmt:formatDate
                        value="${attachment.uploadedAt}"
                        pattern="yyyy/MM/dd HH:mm"/>

                </div>

            </div>


            <!-- 操作ボタン -->
            <div class="task-attachment-actions">

                <!-- ダウンロード -->
                <a class="task-activity-button"
                    href="${pageContext.request.contextPath}/TaskAttachmentServlet?taskId=${taskData.taskId}&amp;attachmentId=${attachment.attachmentId}"
                    title="ダウンロード"
                    aria-label="ダウンロード">

                    <svg class="task-action-icon" aria-hidden="true">
                        <use href="${pageContext.request.contextPath}/icons/task.svg#download"/>
                    </svg>

                </a>


                <!-- 投稿者本人のみ削除可能 -->
                <c:if test="${attachment.uploadedBy == sessionScope.loginUser.userId}">

                    <form method="post"
                        action="${pageContext.request.contextPath}/TaskAttachmentServlet"
                        onsubmit="return confirm('添付ファイルを削除しますか？');">

                        <input type="hidden"
                            name="action"
                            value="delete">

                        <input type="hidden"
                            name="taskId"
                            value="${taskData.taskId}">

                        <input type="hidden"
                            name="attachmentId"
                            value="${attachment.attachmentId}">

                        <input type="hidden"
                            name="returnTo"
                            value="${taskFormReturnTo}">

                        <input type="hidden"
                            name="csrfToken"
                            value="${sessionScope.taskActivityCsrfToken}">

                        <button type="submit"
                            class="task-activity-button"
                            title="削除"
                            aria-label="添付ファイルを削除">

                            <svg class="task-action-icon" aria-hidden="true">
                                <use href="${pageContext.request.contextPath}/icons/task.svg#delete"/>
                            </svg>

                        </button>

                    </form>

                </c:if>

            </div>

        </div>

    </c:forEach>

</div>


<!-- ファイルアップロードフォーム -->
<form method="post"
    enctype="multipart/form-data"
    class="task-attachment-upload-form"
    action="${pageContext.request.contextPath}/TaskAttachmentServlet">

    <input type="hidden"
        name="action"
        value="upload">

    <input type="hidden"
        name="taskId"
        value="${taskData.taskId}">

    <input type="hidden"
        name="returnTo"
        value="${taskFormReturnTo}">

    <input type="hidden"
        name="csrfToken"
        value="${sessionScope.taskActivityCsrfToken}">

    <input type="file"
        class="task-attachment-input"
        name="file"
        aria-label="添付ファイルを選択"
        required>

    <div class="task-activity-form-actions">

        <span class="task-attachment-limit">
            最大20MiB
        </span>

        <button type="submit"
            class="task-activity-submit custom-theme-accent">

            <svg class="task-action-icon" aria-hidden="true">
                <use href="${pageContext.request.contextPath}/icons/task.svg#upload"/>
            </svg>

            アップロード

        </button>

    </div>

</form>