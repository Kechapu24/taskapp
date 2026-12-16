<%@ page language="java"
    contentType="text/html; charset=UTF-8"
    pageEncoding="UTF-8"%>

<%@ taglib prefix="c"
    uri="http://java.sun.com/jsp/jstl/core"%>
<%@ taglib prefix="fn"
    uri="http://java.sun.com/jsp/jstl/functions"%>
<%@ taglib prefix="fmt"
    uri="http://java.sun.com/jsp/jstl/fmt"%>


<!-- コメント一覧 -->
<div class="task-activity-list">

    <c:if test="${empty taskComments}">

        <div class="task-activity-empty">
            コメントはありません
        </div>

    </c:if>


    <c:forEach var="comment" items="${taskComments}">

        <div class="task-activity-item">

            <!-- 投稿者アイコン -->
            <span class="avatar task-comment-avatar"
                style="--h: ${(comment.userId * 67) % 360};">

                <c:choose>

                    <c:when test="${comment.iconSet}">

                        <img
                            src="${pageContext.request.contextPath}/icon?userId=${comment.userId}"
                            alt="">

                    </c:when>

                    <c:otherwise>

                        <c:out value="${fn:substring(comment.userName, 0, 1)}"/>

                    </c:otherwise>

                </c:choose>

            </span>


            <div class="task-activity-main">

                <!-- 投稿者名・投稿日時 -->
                <div class="task-comment-header">

                    <strong>
                        <c:out value="${comment.userName}"/>
                    </strong>

                    <span class="task-activity-meta">

                        <fmt:formatDate
                            value="${comment.createdAt}"
                            pattern="yyyy/MM/dd HH:mm"/>

                    </span>


                    <!-- 本人のみ操作可能 -->
                    <c:if test="${comment.userId == sessionScope.loginUser.userId}">

                        <div class="task-comment-actions">

                            <!-- 編集 -->
                            <button type="button"
                                class="task-activity-button"
                                title="編集"
                                aria-label="コメントを編集"
                                onclick="
                                    const item = this.closest('.task-activity-item');
                                    const editForm = item.querySelector('.task-comment-edit-form');
                                    editForm.hidden = !editForm.hidden;
                                ">

                                <svg class="task-action-icon" aria-hidden="true">
                                    <use href="${pageContext.request.contextPath}/icons/task.svg#edit"/>
                                </svg>

                            </button>


                            <!-- 削除 -->
                            <form method="post"
                                action="${pageContext.request.contextPath}/TaskCommentServlet"
                                onsubmit="return confirm('コメントを削除しますか？');">

                                <input type="hidden" name="action"
                                    value="delete">

                                <input type="hidden" name="taskId"
                                    value="${taskData.taskId}">

                                <input type="hidden" name="commentId"
                                    value="${comment.commentId}">

                                <input type="hidden" name="returnTo"
                                    value="${taskFormReturnTo}">

                                <input type="hidden" name="csrfToken"
                                    value="${sessionScope.taskActivityCsrfToken}">

                                <button type="submit"
                                    class="task-activity-button"
                                    title="削除"
                                    aria-label="コメントを削除">

                                    <svg class="task-action-icon" aria-hidden="true">
                                        <use href="${pageContext.request.contextPath}/icons/task.svg#delete"/>
                                    </svg>

                                </button>

                            </form>

                        </div>

                    </c:if>

                </div>


                <!-- コメント本文 -->
                <div class="task-comment-text"><c:out value="${comment.commentText}"/></div>


                <!-- 編集フォーム -->
                <c:if test="${comment.userId == sessionScope.loginUser.userId}">

                    <form method="post"
                        class="task-comment-edit-form"
                        action="${pageContext.request.contextPath}/TaskCommentServlet"
                        hidden>

                        <input type="hidden" name="action"
                            value="update">

                        <input type="hidden" name="taskId"
                            value="${taskData.taskId}">

                        <input type="hidden" name="commentId"
                            value="${comment.commentId}">

                        <input type="hidden" name="returnTo"
                            value="${taskFormReturnTo}">

                        <input type="hidden" name="csrfToken"
                            value="${sessionScope.taskActivityCsrfToken}">

                        <textarea name="commentText"
                            required
                            maxlength="2000"
                            aria-label="コメントを編集"><c:out value="${comment.commentText}"/></textarea>

                        <div class="task-activity-form-actions">

                            <button type="button"
                                class="task-activity-cancel"
                                onclick="this.closest('form').hidden = true;">

                                キャンセル

                            </button>

                            <button type="submit"
                                class="task-activity-submit custom-theme-accent">

                                保存

                            </button>

                        </div>

                    </form>

                </c:if>

            </div>

        </div>

    </c:forEach>

</div>


<!-- コメント投稿フォーム -->
<form method="post"
    class="task-comment-create-form"
    action="${pageContext.request.contextPath}/TaskCommentServlet">

    <input type="hidden" name="action"
        value="create">

    <input type="hidden" name="taskId"
        value="${taskData.taskId}">

    <input type="hidden" name="returnTo"
        value="${taskFormReturnTo}">

    <input type="hidden" name="csrfToken"
        value="${sessionScope.taskActivityCsrfToken}">

    <textarea name="commentText"
        required
        maxlength="2000"
        aria-label="コメント"
        placeholder="コメントを入力してください..."></textarea>

    <div class="task-activity-form-actions">

        <button type="submit"
            class="task-activity-submit custom-theme-accent">

            <svg class="task-action-icon" aria-hidden="true">
                <use href="${pageContext.request.contextPath}/icons/task.svg#send"/>
            </svg>

            投稿する

        </button>

    </div>

</form>