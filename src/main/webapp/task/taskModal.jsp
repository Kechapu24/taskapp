
<%@ page language="java" contentType="text/html; charset=UTF-8"
	pageEncoding="UTF-8"%>

<div class="task-shared-modal" id="sharedTaskModal"
	data-content-url="${pageContext.request.contextPath}/task/taskModalContent.jsp"
	hidden>

	<div class="task-shared-modal__dialog" role="dialog" aria-modal="true"
		aria-labelledby="sharedTaskModalTitle" tabindex="-1">

		<div class="task-shared-modal__header">

			<h2 id="sharedTaskModalTitle">タスク</h2>

			<button type="button" class="task-shared-modal__close"
				data-task-modal-close aria-label="閉じる">×</button>

		</div>

		<div class="task-shared-modal__body" id="sharedTaskModalBody"></div>

	</div>

</div>


<dialog id="sharedTagEditDialog"
        class="shared-tag-edit-dialog"
        aria-labelledby="sharedTagEditTitle">

    <form class="tag-edit-form"
          method="post"
          action="${pageContext.request.contextPath}/task/tagColorUpdate.jsp">

        <h2 id="sharedTagEditTitle">タグ編集</h2>

        <input type="hidden" name="tag_id">
        <input type="hidden" name="return_to">

        <div class="tag-edit-preview-row">
            <span>プレビュー</span>
            <span class="tag-edit-preview"></span>
        </div>

        <label for="sharedTagName">タグ名</label>
        <input id="sharedTagName"
               type="text"
               name="tag_name"
               maxlength="50"
               required>

        <label for="sharedTagColor">カラー</label>
        <input id="sharedTagColor"
               type="color"
               name="color"
               class="tag-color-picker">

        <div class="tag-edit-actions">
            <button type="button"
                    class="tag-edit-cancel"
                    onclick="closeTagEditModal()">
                キャンセル
            </button>

            <button type="submit"
                    class="tag-edit-save custom-theme-accent">
                保存
            </button>
        </div>

    </form>

</dialog>

